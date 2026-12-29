import * as THREE from "three";

/** What turns one recording into a way of moving. */
export type Style = {
  id: string; name: string; about: string; colour: string;
  /** How far each pose is pushed away from the middle one. */
  push: number;
  /** Wind up before a move and swing past its end. */
  swing: number;
  /** How late each joint follows the one before it. */
  drag: number;
  /** Rush between poses and rest in them. */
  snap: number;
  /** Squash and stretch of the whole body. */
  squash: number;
  face: number;
  /** Pictures per second when it should look moved by hand, 0 for smooth. */
  step: number;
};

export const STYLES: Style[] = [
  { id: "real", name: "Real", about: "The recording of a real person, untouched.", colour: "#ffc94d", push: 1, swing: 0, drag: 0, snap: 0, squash: 0, face: 1, step: 0 },
  { id: "film", name: "Animated film", about: "Bigger poses, a wind-up before each move, arms and head follow a beat later.", colour: "#ff8f6b", push: 1.65, swing: 1.1, drag: 0.8, snap: 0.4, squash: 0.045, face: 2.1, step: 0 },
  { id: "toon", name: "Bouncy cartoon", about: "Very big, very quick, holds each pose. The body squashes and stretches.", colour: "#4cc3b5", push: 2.25, swing: 2.4, drag: 1.3, snap: 0.95, squash: 0.12, face: 2.9, step: 0 },
  { id: "hand", name: "Puppet", about: "12 pictures a second, like a puppet moved by hand.", colour: "#8fb6ff", push: 1.4, swing: 0.3, drag: 0.2, snap: 0.35, squash: 0, face: 1.6, step: 12 },
];

const LAG: [RegExp, number][] = [[/braid/, 0.2], [/index|middle|ring|pinky|thumb/, 0.17], [/hand/, 0.14], [/lowerarm/, 0.1], [/upperarm/, 0.065], [/clavicle/, 0.05], [/head/, -0.05], [/neck/, 0], [/spine_03/, 0.04], [/spine/, 0.02]];
const LEG = /thigh|calf|foot|ball|hips|root|skirt/;
const lagOf = (b: string) => (LAG.find(([r]) => r.test(b))?.[1] ?? 0);
const shareOf = (b: string) => (/thigh|calf|foot|ball|skirt/.test(b) ? 0.12 : /hips|root/.test(b) ? 0.35 : /index|middle|ring|pinky|thumb|twist/.test(b) ? 0.3 : /lowerarm|hand/.test(b) ? 0.6 : /clavicle/.test(b) ? 0.7 : 1);

const wrap = (x: number, n: number) => ((x % n) + n) % n;

/** Average with the neighbours, round the loop. */
function soft(v: Float32Array, n: number, r: number) {
  if (r < 1) return v;
  let a = v;
  for (let pass = 0; pass < 2; pass++) {
    const out = new Float32Array(a.length);
    for (let c = 0; c < 3; c++) for (let i = 0; i < n; i++) { let s = 0; for (let k = -r; k <= r; k++) s += a[wrap(i + k, n) * 3 + c]; out[i * 3 + c] = s / (2 * r + 1); }
    a = out;
  }
  return a;
}

export type Styled = { clip: THREE.AnimationClip; squash: Float32Array };
const FPS = 40;

/** Works the style into a looping clip. `body` is a spare copy of the person, used to find the floor. */
export function restyle(clip: THREE.AnimationClip, s: Style, body: THREE.Object3D, hipScale: number, still: boolean): Styled {
  const n = Math.max(8, Math.round(clip.duration * FPS)), T = clip.duration;
  const turns = clip.tracks.filter((t) => t.name.endsWith(".quaternion")), hips = clip.tracks.find((t) => t.name === "hips.position");
  const read = turns.map((t) => (t as THREE.QuaternionKeyframeTrack).InterpolantFactoryMethodLinear(new Float32Array(4)));
  const q = new THREE.Quaternion(), mean: THREE.Quaternion[] = [], vecs: Float32Array[] = [];
  turns.forEach((_, b) => {
    const first = new THREE.Quaternion().fromArray(read[b].evaluate(0) as never), sum = new THREE.Vector4();
    const all: THREE.Quaternion[] = [];
    for (let i = 0; i < n; i++) { q.fromArray(read[b].evaluate((i / n) * T) as never); if (q.dot(first) < 0) q.set(-q.x, -q.y, -q.z, -q.w); all.push(q.clone()); sum.add(new THREE.Vector4(q.x, q.y, q.z, q.w)); }
    const m = new THREE.Quaternion(sum.x, sum.y, sum.z, sum.w).normalize(), inv = m.clone().invert(), v = new Float32Array(n * 3);
    all.forEach((a, i) => { q.multiplyQuaternions(inv, a); if (q.w < 0) q.set(-q.x, -q.y, -q.z, -q.w); const l = Math.hypot(q.x, q.y, q.z), k = l < 1e-6 ? 2 : (2 * Math.atan2(l, q.w)) / l; v.set([q.x * k, q.y * k, q.z * k], i * 3); });
    mean.push(m); vecs.push(v);
  });

  // Slow parts take longer and quick parts less, in the same total time. Steps on the ground keep their time.
  const pace = new Float32Array(n);
  turns.forEach((t, b) => { if (!/spine|head|upperarm|lowerarm/.test(t.name)) return; const v = vecs[b]; for (let i = 0; i < n; i++) { const j = wrap(i + 1, n) * 3; pace[i] += Math.hypot(v[j] - v[i * 3], v[j + 1] - v[i * 3 + 1], v[j + 2] - v[i * 3 + 2]); } });
  let calm = new Float32Array(n * 3); for (let i = 0; i < n; i++) calm[i * 3] = pace[i]; calm = soft(calm, n, 5) as Float32Array<ArrayBuffer>;
  let avg = 0; for (let i = 0; i < n; i++) avg += calm[i * 3] / n;
  const until = [0]; for (let i = 0; i < n; i++) until.push(until[i] + (still ? Math.pow(calm[i * 3] / avg + 0.25, -s.snap) : 1));
  const from = new Float32Array(n); for (let i = 0, k = 0; i < n; i++) { const want = (i / n) * until[n]; while (until[k + 1] < want) k++; from[i] = k + (want - until[k]) / (until[k + 1] - until[k]); }

  const tracks: THREE.KeyframeTrack[] = [], times = Float32Array.from({ length: n + 1 }, (_, i) => (i / n) * T);
  turns.forEach((t, b) => {
    const bone = t.name.split(".")[0], v = vecs[b], share = shareOf(bone), push = 1 + (s.push - 1) * share, swing = s.swing * (LEG.test(bone) ? 0 : share), late = lagOf(bone) * s.drag * FPS;
    const a = swing ? soft(v, n, 2) : v, z = swing ? soft(v, n, 7) : v, out = new Float32Array((n + 1) * 4);
    for (let i = 0; i <= n; i++) {
      const at = wrap(from[i % n] - late, n), k = Math.floor(at), f = at - k, i0 = k * 3, i1 = wrap(k + 1, n) * 3, e = [0, 0, 0];
      for (let c = 0; c < 3; c++) { const x = v[i0 + c] * (1 - f) + v[i1 + c] * f, hi = a[i0 + c] - z[i0 + c]; e[c] = x * push + hi * swing; }
      const l = Math.hypot(e[0], e[1], e[2]), h = l < 1e-6 ? 0.5 : Math.sin(l / 2) / l;
      q.set(e[0] * h, e[1] * h, e[2] * h, Math.cos(l / 2)).premultiply(mean[b]).normalize().toArray(out, i * 4);
    }
    tracks.push(new THREE.QuaternionKeyframeTrack(t.name, times as never, out as never));
  });

  // Put the lower foot back at the height it had in the recording.
  const bone = (k: string) => body.getObjectByName(k)!, feet = ["ball_l", "ball_r", "foot_l", "foot_r"].map(bone), P = new THREE.Vector3(), hp = bone("hips");
  const place = hips ? (hips as THREE.VectorKeyframeTrack).InterpolantFactoryMethodLinear(new Float32Array(3)) : null, path = new Float32Array((n + 1) * 3), high = new Float32Array(n);
  const low = () => { body.updateMatrixWorld(true); return Math.min(...feet.map((f) => f.getWorldPosition(P).y)); };
  const nodes = turns.map((t) => bone(t.name.split(".")[0])), up = new THREE.Vector3();
  for (let i = 0; i < n; i++) {
    const src = wrap(from[i], n) / n * T;
    if (place) { const p = place.evaluate(src); hp.position.set(p[0], p[1], p[2]).multiplyScalar(hipScale); }
    nodes.forEach((o, b) => o?.quaternion.fromArray(read[b].evaluate(src) as never)); const was = low();
    nodes.forEach((o, b) => o?.quaternion.fromArray(tracks[b].values as never, i * 4)); const now = low();
    hp.parent!.getWorldQuaternion(q).invert(); up.set(0, was - now, 0).applyQuaternion(q); hp.position.add(up);
    hp.position.clone().divideScalar(hipScale).toArray(path, i * 3);
    high[i] = bone("head").getWorldPosition(P).y;
  }
  path.set(path.slice(0, 3), n * 3);
  tracks.push(new THREE.VectorKeyframeTrack("hips.position", times as never, path as never));
  let mid = 0, most = 0; high.forEach((h) => (mid += h / n)); high.forEach((h) => (most = Math.max(most, Math.abs(h - mid))));
  const squash = high.map((h) => 1 + (s.squash * (h - mid)) / Math.max(most, 0.03));
  return { clip: new THREE.AnimationClip(clip.name, T, tracks), squash };
}

/** The legs of one clip under the rest of another. */
export function join(legs: THREE.AnimationClip, top: THREE.AnimationClip, name: string) {
  const T = top.duration, n = Math.round(T * 30), times = Array.from({ length: n + 1 }, (_, i) => (i / n) * T);
  const lower = legs.tracks.filter((t) => LEG.test(t.name) && !t.name.endsWith("scale") || /skirt/.test(t.name)).map((t) => {
    const size = t.getValueSize(), first = Array.from(t.values.slice(0, size)), C = size === 4 ? THREE.QuaternionKeyframeTrack : THREE.VectorKeyframeTrack;
    return new C(t.name, times, times.flatMap(() => first));
  });
  return new THREE.AnimationClip(name, T, [...lower, ...top.tracks.filter((t) => !LEG.test(t.name) && !/skirt/.test(t.name))]);
}
