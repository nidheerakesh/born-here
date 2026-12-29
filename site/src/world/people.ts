import * as THREE from "three";
import type { GLTF } from "three/examples/jsm/loaders/GLTFLoader.js";

export type Look = { skin: string; hair: string; eyes: string; grey?: number; wear: Record<string, [string, string?, ("plain" | "stripe" | "dots" | "check")?]>; height?: number };

/** Everyone in the town, from everywhere. */
export const LOOKS: Record<string, Look> = {
  you: { skin: "#b9784f", hair: "#20130d", eyes: "#4a2c17", wear: { tshirt: ["#ffcb3d"], jeans: ["#2f5d95"], trainer: ["#ffffff"] } },
  rosa: { skin: "#a96a45", hair: "#4a4340", eyes: "#4a2c17", grey: 0.75, wear: { dress: ["#2f9c95", "#fff3cf", "dots"], sandal: ["#7a4a2c"] } },
  omar: { skin: "#8a5735", hair: "#120c0a", eyes: "#2e1a10", wear: { shirt: ["#ffffff", "#7fb2dc", "stripe"], trousers: ["#4d5566"], apron: ["#e8542f"], shoe: ["#3a2a22"] } },
  kofi: { skin: "#4f3020", hair: "#0c0908", eyes: "#22130b", wear: { tshirt: ["#e8542f"], shorts: ["#3f6b4a"], jeans: ["#3f6b4a"], boot: ["#6b4328"] } },
  yuki: { skin: "#e2b48f", hair: "#6a6664", eyes: "#2a1a12", grey: 0.95, wear: { cardigan: ["#c86bb0"], trousers: ["#39465f"], trainer: ["#f4f4f4"] } },
  lena: { skin: "#edc3a4", hair: "#8d4a20", eyes: "#4c7a78", wear: { dress: ["#4d6fd0", "#ffffff", "dots"], sandal: ["#8b5a37"] } },
  sam: { skin: "#d9a27c", hair: "#777", eyes: "#4a6a86", grey: 0.9, wear: { jumper: ["#f08a24", "#ffd9a0", "stripe"], trousers: ["#5d4b3e"], shoe: ["#3a2a22"] } },
  mia: { skin: "#c98d62", hair: "#2a1710", eyes: "#3d2414", wear: { dress: ["#ff6f8f", "#fff3cf", "dots"], trainer: ["#ffffff"] } },
  leo: { skin: "#7a4a2e", hair: "#120c0a", eyes: "#2a180e", wear: { tshirt: ["#4d9de0", "#ffffff", "stripe"], shorts: ["#3b3f4a"], jeans: ["#3b3f4a"], trainer: ["#e8542f"] } },
};

export type Tex = { detail: THREE.Texture; brows: THREE.Texture; hair: THREE.Texture; eyes: THREE.Texture };

function skinMat(l: Look, t: Tex) {
  const m = new THREE.MeshStandardMaterial({ color: "#fff", roughness: 0.62, vertexColors: true });
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, { detail: { value: t.detail }, brows: { value: t.brows }, tone: { value: new THREE.Color(l.skin) }, hairCol: { value: new THREE.Color(l.hair) } });
    s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nvarying vec2 vSkin;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvSkin = uv;");
    s.fragmentShader = s.fragmentShader.replace("#include <common>", "#include <common>\nvarying vec2 vSkin; uniform sampler2D detail, brows; uniform vec3 tone, hairCol;")
      .replace("#include <color_fragment>", `vec3 d = texture2D(detail, vSkin).rgb; vec3 h = texture2D(brows, vSkin).rgb;
        vec3 sk = tone * (.42 + 1.18 * d.r); sk = mix(sk, sk * vec3(1.1,.76,.76) + vec3(.035,0.,.002), d.g); sk = mix(sk, mix(sk, vec3(.62,.42,.33), .55), d.b * .8);
        float grown = clamp(h.r * 1.7 + h.b * 1.4, 0., 1.);
        diffuseColor.rgb = mix(sk, hairCol, grown * .94) * mix(.5, 1., vColor.r);`);
  };
  return m;
}

/** Cloth as the game draws it. UV is in metres; vertex colour: r open to light, g which part, a where it creases. */
const LAYER: Record<string, number> = { apron: 0.04, cardigan: 0.028, jumper: 0.026, tshirt: 0.024, shirt: 0.024, dress: 0.01, jeans: -0.012, trousers: -0.012, shorts: -0.012 };
const PATTERN = { plain: "0.", stripe: "band(vCl.y / .055, .36)", check: "(band(vCl.x / .05, .34) + band(vCl.y / .05, .34)) * .5", dots: "dots(vCl / .05)" };

function clothMat(name: string, [a, b, kind]: [string, string?, (keyof typeof PATTERN)?]) {
  const m = new THREE.MeshStandardMaterial({ color: "#fff", roughness: 0.9, vertexColors: true, side: THREE.DoubleSide });
  const pattern = PATTERN[kind ?? "plain"], shoe = /shoe|trainer|boot|sandal/.test(name), over = LAYER[name] ?? 0;
  m.customProgramCacheKey = () => `cloth${pattern}${shoe}${over}`;
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, { ca: { value: new THREE.Color(a) }, cb: { value: new THREE.Color(b ?? (shoe ? "#e9e2d6" : a)) } });
    s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nvarying vec2 vCl;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvCl = uv;")
      .replace("#include <project_vertex>", `#include <project_vertex>
        gl_Position = projectionMatrix * vec4(mvPosition.xyz * (1. - ${over < 0 ? `mix(${over.toFixed(4)}, .02, smoothstep(.16, .4, uv.y))` : over.toFixed(4)} / max(length(mvPosition.xyz), .2)), 1.);`);
    s.fragmentShader = s.fragmentShader.replace("#include <common>", `#include <common>
      varying vec2 vCl; uniform vec3 ca, cb;
      float ch(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
      float cn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(ch(i),ch(i+vec2(1,0)),f.x), mix(ch(i+vec2(0,1)),ch(i+vec2(1,1)),f.x), f.y); }
      float band(float x, float w){ float f = fwidth(x) + 1e-5; return smoothstep(1.-w-f, 1.-w+f, abs(fract(x)-.5)*2.); }
      float dots(vec2 q){ float f = fwidth(q.y); q.x += .5 * mod(floor(q.y), 2.); return 1. - smoothstep(.2-f, .2+f, length(fract(q)-.5)); }`)
      .replace("#include <color_fragment>", `float fold = 1. - abs(2. * cn(vec2(vCl.x*7., vCl.y*30.) + 1.6*cn(vCl*10.)) - 1.);
        vec3 cl = ${shoe ? "mix(ca, cb, step(.75, vColor.g) * (1. - step(.85, vColor.g)))" : `mix(ca, cb, ${pattern})`};
        diffuseColor.rgb = cl * mix(.42, 1., vColor.r) * (.92 + .14 * cn(vCl * 40.)) * (1. - ${shoe ? "0." : ".3 * vColor.a * (1. - fold)"});
        if (!gl_FrontFacing) diffuseColor.rgb *= .6;`);
  };
  return m;
}

const UPPER = /spine|neck|head|clavicle|arm|hand|index|middle|ring|pinky|thumb/;
const DOWN = new THREE.Vector3(), A = new THREE.Vector3(), B = new THREE.Vector3(), C = new THREE.Vector3(), Q = new THREE.Quaternion();

export type Hold = { prop: THREE.Object3D; how: "cup" | "between" | "tool" | "shaft" };

/** One person: a body, the clips they can play, and what they hold. */
export class Actor {
  group = new THREE.Group();
  mixer: THREE.AnimationMixer;
  bones: Record<string, THREE.Object3D> = {};
  now = "";
  holds: Hold[] = [];
  private acts: Record<string, THREE.AnimationAction> = {};
  private over: THREE.AnimationAction | null = null;
  private overUntil = 0;
  private overLoop = false;
  private overIn = 0;
  private faces: THREE.Mesh[] = [];
  private t = Math.random() * 3;
  smile = 0.15;
  /** How strongly the face shows what it feels. */
  faceGain = 1;
  talking = false;
  /** Turn the head towards this point. */
  look: THREE.Vector3 | null = null;
  private lookAmount = 0;

  constructor(public id: string, gltf: GLTF, public clips: Map<string, THREE.AnimationClip>, tex: Tex, clipHips: number, seed: number) {
    const l = LOOKS[id], root = gltf.scene;
    this.t = seed * 1.37;
    const skin = skinMat(l, tex);
    const hair = new THREE.MeshStandardMaterial({ color: new THREE.Color(l.hair).lerp(new THREE.Color("#c9c6c2"), l.grey ?? 0).multiplyScalar(1.7), map: tex.hair, alphaTest: 0.36, side: THREE.DoubleSide, roughness: 0.55 });
    const eyes = new THREE.MeshStandardMaterial({ map: tex.eyes, alphaTest: 0.35, roughness: 0.15, side: THREE.DoubleSide });
    eyes.onBeforeCompile = (s) => { s.uniforms.iris = { value: new THREE.Color(l.eyes) }; s.fragmentShader = s.fragmentShader.replace("#include <common>", "#include <common>\nuniform vec3 iris;").replace("#include <map_fragment>", "#include <map_fragment>\n float ins = 1. - smoothstep(.037, .041, distance(vMapUv, vec2(.25))); diffuseColor.rgb = mix(diffuseColor.rgb, iris * clamp(diffuseColor.r / .055, 0., 2.4), ins);"); };
    root.traverse((o) => {
      if (o.name) this.bones[o.name] = o;
      const m = o as THREE.SkinnedMesh;
      if (!m.isMesh) return;
      const name = (m.material as THREE.Material).name;
      m.castShadow = true; m.receiveShadow = true; m.frustumCulled = false;
      m.material = name === "skin" ? skin : name === "hair" ? hair : name === "eyes" ? eyes : clothMat(name, l.wear[name] ?? ["#cccccc"]);
      if (m.morphTargetDictionary && Object.keys(m.morphTargetDictionary).length) this.faces.push(m);
    });
    this.group.add(root);
    this.mixer = new THREE.AnimationMixer(root);
    this.scale = (this.bones.hips?.position.y ?? clipHips) / clipHips;
  }

  private scale: number;

  private action(name: string, part = false) {
    const key = name + (part ? "+" : "");
    if (this.acts[key]) return this.acts[key];
    const from = this.clips.get(name);
    if (!from) throw new Error("no clip " + name);
    const clip = from.clone();
    clip.tracks = clip.tracks.filter((t) => {
      const [bone, what] = t.name.split(".");
      if (what === "scale") return false;
      if (part) return what === "quaternion" && UPPER.test(bone);
      return what === "quaternion" || bone === "hips" || bone === "root";
    }).map((t) => {
      if (!t.name.endsWith(".position") || this.scale === 1) return t;
      const c = t.clone();
      for (let i = 0; i < c.values.length; i++) c.values[i] *= this.scale;
      return c;
    });
    return (this.acts[key] = this.mixer.clipAction(clip));
  }

  play(name: string, fade = 0.3, once = false, at = 0) {
    if (this.now === name && !once) return;
    const next = this.action(name);
    const old = this.now ? this.acts[this.now] : null;
    next.reset(); next.time = at % next.getClip().duration;
    next.setLoop(once ? THREE.LoopOnce : THREE.LoopRepeat, Infinity);
    next.clampWhenFinished = once;
    next.setEffectiveWeight(1).play();
    if (old && old !== next) { if (fade > 0) old.crossFadeTo(next, fade, false); else old.stop(); }
    this.now = name;
  }

  pace(k: number) { if (this.now) this.acts[this.now].timeScale = k; }

  /** Only the upper body does this, whatever the legs are doing. */
  also(name: string, loop = false) {
    this.over?.fadeOut(0.3);
    const a = this.action(name, true);
    a.reset().setLoop(loop ? THREE.LoopRepeat : THREE.LoopOnce, Infinity);
    a.clampWhenFinished = true;
    a.play();
    this.over = a; this.overLoop = loop; this.overIn = 0;
    this.overUntil = a.getClip().duration - 0.35;
  }
  stopAlso() { if (this.over) { this.overLoop = false; this.overUntil = 0; } }
  get busy() { return !!this.over; }

  hold(prop: THREE.Object3D, how: Hold["how"]) { this.holds.push({ prop, how }); }
  drop(prop?: THREE.Object3D) { this.holds = this.holds.filter((h) => { if (prop && h.prop !== prop) return true; h.prop.removeFromParent(); return false; }); }

  at(x: number, y: number, z: number, turn: number) { this.group.position.set(x, y, z); this.group.rotation.y = turn; return this; }

  headAt(to = new THREE.Vector3()) { return this.bones.head.getWorldPosition(to); }

  update(dt: number) {
    this.t += dt;
    if (this.over) {
      this.overIn += dt;
      const ending = !this.overLoop && this.over.time >= this.overUntil;
      const w = ending ? Math.max(0, 1 - (this.over.time - this.overUntil) / 0.35) : Math.min(1, this.overIn / 0.3);
      this.over.setEffectiveWeight(w * w * 30);
      if (ending && (w <= 0.01 || this.overUntil === 0)) { this.over.stop(); this.over = null; }
    }
    this.mixer.update(dt);
    const beat = this.t % 3.9, blink = beat < 0.16 ? Math.sin((beat / 0.16) * Math.PI) : 0;
    for (const f of this.faces) {
      const d = f.morphTargetDictionary!, w = f.morphTargetInfluences!;
      if (d.blink !== undefined) w[d.blink] = this.now === "sleep" ? 1 : blink;
      if (d.smile !== undefined) w[d.smile] = Math.max(0, this.smile * this.faceGain);
      if (d.sad !== undefined) w[d.sad] = Math.max(0, -this.smile * this.faceGain);
      if (d.open !== undefined) w[d.open] = this.talking ? this.faceGain * 0.12 + this.faceGain * 0.16 * Math.abs(Math.sin(this.t * 8.3) * Math.sin(this.t * 3.1)) : 0;
    }
    const head = this.bones.head;
    this.lookAmount = THREE.MathUtils.damp(this.lookAmount, this.look ? 1 : 0, 4, dt);
    if (this.look && head.parent && this.lookAmount > 0.01) {
      this.group.updateMatrixWorld(true);
      A.copy(this.look); this.group.worldToLocal(A);
      this.headAt(B); this.group.worldToLocal(B);
      const yaw = THREE.MathUtils.clamp(Math.atan2(A.x - B.x, A.z - B.z), -0.9, 0.9), pitch = THREE.MathUtils.clamp(-Math.atan2(A.y - B.y - 0.06, Math.hypot(A.x - B.x, A.z - B.z)), -0.5, 0.6);
      const want = new THREE.Quaternion().setFromEuler(new THREE.Euler(pitch * this.lookAmount * 0.8, yaw * this.lookAmount * 0.75, 0, "YXZ"));
      const g = this.group.getWorldQuaternion(new THREE.Quaternion()), p = head.parent.getWorldQuaternion(new THREE.Quaternion());
      // The turn is worked out in the body's space, then put into the neck's.
      const turn = p.clone().invert().multiply(g).multiply(want).multiply(g.clone().invert()).multiply(p);
      head.quaternion.premultiply(turn);
    }
  }

  /** Puts held things in the hands. Call after update, once the body is where it should be. */
  carry() {
    if (!this.holds.length) return;
    this.group.updateMatrixWorld(true);
    const at = (n: string, to: THREE.Vector3) => this.bones[n].getWorldPosition(to);
    for (const h of this.holds) {
      const turn = this.group.rotation.y;
      if (h.how === "between") {
        at("middle_02_l", A); at("middle_02_r", B);
        h.prop.position.copy(A).add(B).multiplyScalar(0.5);
        h.prop.rotation.set(0, turn, 0);
        h.prop.position.y += 0.0;
      } else if (h.how === "cup") {
        at("middle_02_l", A); at("thumb_02_l", B);
        h.prop.position.copy(A).add(B).multiplyScalar(0.5);
        h.prop.position.y += 0.005;
        h.prop.rotation.set(0, turn, 0);
      } else if (h.how === "tool") {
        at("index_01_r", A); at("pinky_01_r", B); at("hand_r", C);
        h.prop.position.copy(A).add(B).multiplyScalar(0.5);
        DOWN.copy(A).sub(B).normalize();
        h.prop.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), DOWN);
      } else {
        at("middle_01_l", A); at("middle_01_r", B);
        DOWN.copy(A).sub(B).normalize();
        h.prop.position.copy(B);
        Q.setFromUnitVectors(new THREE.Vector3(0, 1, 0), DOWN);
        h.prop.quaternion.copy(Q);
      }
    }
  }
}
