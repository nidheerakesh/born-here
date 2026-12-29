import * as THREE from "three";
import { GLTFLoader, type GLTF } from "three/examples/jsm/loaders/GLTFLoader.js";
import { MeshoptDecoder } from "three/examples/jsm/libs/meshopt_decoder.module.js";
import { random } from "./build";
import { Sky } from "./sky";
import { buildTown, groundY, SOLIDS, SPOT, type Town } from "./town";
import { Actor, LOOKS, type Tex } from "./people";
import { CHAPTERS, type Shot } from "./story";
import Cook from "./cook.js";

export type Dish = { name: string; taste: number; gentle: number; safe: number; kcal: number };
export type Hud = {
  hour: number; day: number; coins: number; food: number; rosa: number; rosaFed: boolean;
  prompt: string; key: string; note: string;
  bag: { rice: number; salt: number; onion: number; egg: number; bun: number };
  bowl: Dish | null; cooking: null | { status: string; dish: string; heat: number; hot: boolean };
  stall: boolean; asleep: boolean; ended: boolean; worked: number; sick: string;
};

const TINT: Record<string, string> = { onion: "#c2557f", tomato: "#ee3a22", potato: "#c69352", banana: "#ffd02e", egg: "#fff", garlic: "#fff6e6", coconut: "#8a5a34", fish: "#8fb9d6" };
const PRICE = { onion: 3, egg: 7, bun: 12, clinic: 120, wage: 28 };
const V = new THREE.Vector3(), W = new THREE.Vector3();
const near = (a: THREE.Vector3, b: THREE.Vector3) => Math.hypot(a.x - b.x, a.z - b.z);
const turnTo = (from: number, to: number, k: number) => from + Math.atan2(Math.sin(to - from), Math.cos(to - from)) * k;

export class World {
  scene = new THREE.Scene();
  camera = new THREE.PerspectiveCamera(42, 1, 0.08, 700);
  renderer: THREE.WebGLRenderer;
  sky: Sky;
  town: Town;
  cast: Record<string, Actor> = {};
  props: Record<string, THREE.Object3D> = {};
  mode: "story" | "play" = "story";
  /** Where the visitor is in the story, 0 to the number of chapters. */
  progress = 0;
  time = 0;
  hud: Hud;
  onHud: (h: Hud) => void = () => {};
  keys = new Set<string>();
  stick = { x: 0, y: 0 };
  private low: boolean;
  private shown = 0;
  private yaw = Math.PI; private pitch = 0.22; private dist = 4.6;
  private walkSpeed = 0;
  private busy = 0;
  private busyThen: (() => void) | null = null;
  private pot = Cook.mk("pot");
  private potWater!: THREE.Mesh; private grains!: THREE.InstancedMesh; private bits!: THREE.InstancedMesh;
  private steam: THREE.Sprite[] = []; private flame!: THREE.Mesh; private potGroup = new THREE.Group();
  private bowl!: THREE.Object3D; private bowlFood!: THREE.Mesh; private spoon!: THREE.Object3D;
  private ladle!: THREE.Object3D; private hoe!: THREE.Object3D; private ball!: THREE.Object3D;
  private birds!: THREE.InstancedMesh; private coughAt = 2; private cam = new THREE.Vector3(); private aim = new THREE.Vector3();
  private lastHud = 0; private chapter = -1; private storyBlend = 1; private still = 0;
  private lean = 0;
  private from = { pos: new THREE.Vector3(), aim: new THREE.Vector3() };

  constructor(canvas: HTMLCanvasElement, private opts: { low?: boolean; film?: boolean } = {}) {
    this.low = !!opts.low;
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: "high-performance", preserveDrawingBuffer: !!opts.film });
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.NeutralToneMapping;
    this.renderer.toneMappingExposure = 0.98;
    this.sky = new Sky(this.low ? 1024 : 2048);
    this.town = buildTown(this.low);
    this.scene.fog = this.sky.fog;
    this.scene.add(this.sky.group, this.town.group);
    this.hud = this.freshDay();
  }

  private freshDay(): Hud {
    return { hour: 6.8, day: 1, coins: 140, food: 62, rosa: 62, rosaFed: false, prompt: "", key: "", note: "", bag: { rice: 150, salt: 6, onion: 0, egg: 0, bun: 0 }, bowl: null, cooking: null, stall: false, asleep: false, ended: false, worked: 0, sick: "coughing" };
  }

  async load(base: string, onProgress: (share: number) => void) {
    const names = Object.keys(LOOKS), files = [...names, "clips", "props"], total = 5.3e6;
    let got = 0;
    const loader = new GLTFLoader();
    // Some hosts forbid WebAssembly. The plain script decoder is slower and gives the same result.
    const decoder = await MeshoptDecoder.ready.then(() => MeshoptDecoder, async () => (await import("../../node_modules/meshoptimizer/meshopt_decoder_reference.js")).MeshoptDecoder);
    loader.setMeshoptDecoder(decoder as unknown as typeof MeshoptDecoder);
    const one = async (n: string): Promise<GLTF> => {
      const res = await fetch(`${base}/${n}.glb`);
      if (!res.ok) throw new Error(`${n}: ${res.status}`);
      let buf = await res.arrayBuffer();
      // Packed for hosts that only serve text: a quoted base64 string.
      if (new Uint8Array(buf, 0, 1)[0] === 34) buf = Uint8Array.from(atob(JSON.parse(new TextDecoder().decode(buf))), (c) => c.charCodeAt(0)).buffer;
      got += buf.byteLength; onProgress(Math.min(0.97, got / total));
      return loader.parseAsync(buf, "");
    };
    const texs = new THREE.TextureLoader();
    const tex = async (n: string, srgb = false) => { const t = await texs.loadAsync(`${base}/${n}.webp`); t.flipY = false; t.anisotropy = 4; if (srgb) t.colorSpace = THREE.SRGBColorSpace; return t; };
    const [models, detail, brows, hair, eyes] = await Promise.all([Promise.all(files.map(one)), tex("skin_detail"), tex("skin_hair"), tex("hair"), tex("eyes", true)]);
    const T: Tex = { detail, brows, hair, eyes };
    const clipFile = models[names.length], clips = new Map(clipFile.animations.map((a) => [a.name, a]));
    const hips = clipFile.scene.getObjectByName("hips")!.position.y;
    names.forEach((n, i) => { const a = new Actor(n, models[i], clips, T, hips, i); this.cast[n] = a; this.scene.add(a.group); });
    models[names.length + 1].scene.traverse((o) => { if (o.name.startsWith("prop_")) this.props[o.name.slice(5)] = o; });
    Object.values(this.props).forEach((p) => { p.removeFromParent(); p.traverse((o) => { if ((o as THREE.Mesh).isMesh) { o.castShadow = true; o.receiveShadow = true; } }); });
    this.dress();
    this.scatterFood();
    this.toStory();
    onProgress(1);
  }

  private prop(n: string, scale = 1) { const g = new THREE.Group(), c = this.props[n]?.clone(); if (c) g.add(c); g.scale.setScalar(scale); return g; }

  /** The pot, the bowl and everybody's place in the day. */
  private dress() {
    const y = 1.255 + 0;
    this.potGroup.position.set(SPOT.stove.x, y, SPOT.stove.z);
    const shell = new THREE.MeshStandardMaterial({ color: "#e8542f", roughness: 0.32, metalness: 0.15, side: THREE.DoubleSide });
    const inside = new THREE.MeshStandardMaterial({ color: "#fff4e2", roughness: 0.4, side: THREE.DoubleSide });
    const wall = new THREE.Mesh(new THREE.LatheGeometry([[0, 0], [0.128, 0], [0.142, 0.018], [0.147, 0.096], [0.153, 0.103], [0.147, 0.107]].map(([a, b]) => new THREE.Vector2(a, b)), 40), shell);
    const inner = new THREE.Mesh(new THREE.LatheGeometry([[0, 0.012], [0.126, 0.012], [0.137, 0.025], [0.143, 0.105]].map(([a, b]) => new THREE.Vector2(a, b)), 40), inside);
    this.potGroup.add(wall, inner);
    for (const k of [-1, 1]) { const h = new THREE.Mesh(new THREE.TorusGeometry(0.034, 0.009, 8, 16, Math.PI), shell); h.position.set(0, 0.082, k * 0.146); h.rotation.set(k * Math.PI / 2, 0, 0); this.potGroup.add(h); }
    this.potWater = new THREE.Mesh(new THREE.CircleGeometry(0.139, 40).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ color: "#bfe3ea", roughness: 0.12, transparent: true, opacity: 0.8 }));
    const grain = new THREE.SphereGeometry(0.0042, 6, 5).scale(0.62, 0.62, 1.75);
    this.grains = new THREE.InstancedMesh(grain, new THREE.MeshStandardMaterial({ color: "#fffbee", roughness: 0.6 }), 420);
    this.bits = new THREE.InstancedMesh(new THREE.BoxGeometry(0.017, 0.011, 0.015), new THREE.MeshStandardMaterial({ roughness: 0.55 }), 60);
    for (let i = 0; i < 60; i++) this.bits.setColorAt(i, new THREE.Color("#fff"));
    this.grains.frustumCulled = this.bits.frustumCulled = false;
    this.flame = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.075, 0.022, 26, 1, true), new THREE.MeshBasicMaterial({ color: "#59b7ff", transparent: true, opacity: 0.85, side: THREE.DoubleSide }));
    this.flame.position.y = -0.012;
    this.potGroup.add(this.potWater, this.grains, this.bits, this.flame);
    this.potGroup.traverse((o) => { if ((o as THREE.Mesh).isMesh && o !== this.potWater && o !== this.flame) { o.castShadow = true; o.receiveShadow = true; } });
    this.scene.add(this.potGroup);

    const cv = document.createElement("canvas"); cv.width = cv.height = 64;
    const x = cv.getContext("2d")!, g = x.createRadialGradient(32, 32, 0, 32, 32, 32);
    g.addColorStop(0, "rgba(255,255,255,.75)"); g.addColorStop(1, "rgba(255,255,255,0)"); x.fillStyle = g; x.fillRect(0, 0, 64, 64);
    const st = new THREE.CanvasTexture(cv);
    for (let i = 0; i < 12; i++) { const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: st, transparent: true, depthWrite: false, opacity: 0 })); this.steam.push(s); this.potGroup.add(s); }

    this.bowl = new THREE.Group();
    const bw = new THREE.Mesh(new THREE.LatheGeometry([[0, 0], [0.036, 0], [0.04, 0.008], [0.068, 0.034], [0.078, 0.062], [0.074, 0.062], [0.062, 0.035], [0.034, 0.012], [0, 0.01]].map(([a, b]) => new THREE.Vector2(a, b)), 32), new THREE.MeshStandardMaterial({ color: "#4d9de0", roughness: 0.3, side: THREE.DoubleSide }));
    this.bowlFood = new THREE.Mesh(new THREE.CircleGeometry(0.069, 28).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ color: "#fbf3da", roughness: 0.45 }));
    this.bowlFood.position.y = 0.05; bw.castShadow = true; this.bowl.add(bw, this.bowlFood);
    const handle = (len: number, end: THREE.Object3D, col: string) => { const h = new THREE.Group(), s = new THREE.Mesh(new THREE.CylinderGeometry(0.0055, 0.0055, len, 8), new THREE.MeshStandardMaterial({ color: col, roughness: 0.6 })); s.castShadow = true; s.position.y = len / 2 - 0.05; end.position.y = len - 0.045; h.add(s, end); return h; };
    const scoop = (r: number, col: string) => { const m = new THREE.Mesh(new THREE.SphereGeometry(r, 14, 10).scale(1, 1.35, 0.4), new THREE.MeshStandardMaterial({ color: col, roughness: 0.55 })); m.castShadow = true; return m; };
    this.spoon = handle(0.13, scoop(0.017, "#d9dde0"), "#d9dde0");
    this.ladle = handle(0.27, scoop(0.026, "#a9713f"), "#a9713f");
    const blade = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.03, 0.17), new THREE.MeshStandardMaterial({ color: "#8d99a5", roughness: 0.4, metalness: 0.6 })); blade.castShadow = true;
    this.hoe = new THREE.Group(); const sh = new THREE.Mesh(new THREE.CylinderGeometry(0.016, 0.018, 1.35, 10), new THREE.MeshStandardMaterial({ color: "#b9824e", roughness: 0.7 })); sh.position.y = 0.45; sh.castShadow = true; blade.position.set(0, 1.1, 0.07); this.hoe.add(sh, blade);
    this.ball = new THREE.Mesh(new THREE.IcosahedronGeometry(0.13, 3), new THREE.MeshStandardMaterial({ color: "#fff", roughness: 0.5, vertexColors: true }));
    { const p = (this.ball as THREE.Mesh).geometry.attributes.position, c = new Float32Array(p.count * 3); for (let i = 0; i < p.count; i++) { const on = Math.sin(Math.atan2(p.getZ(i), p.getX(i)) * 3) > 0; c.set(on ? [0.9, 0.12, 0.06] : [1, 1, 1], i * 3); } (this.ball as THREE.Mesh).geometry.setAttribute("color", new THREE.BufferAttribute(c, 3)); this.ball.castShadow = true; this.scene.add(this.ball); }

    const wing = new THREE.BufferGeometry(); wing.setAttribute("position", new THREE.Float32BufferAttribute([0, 0, 0.12, 0, 0, -0.12, 0.6, 0.12, -0.05, 0, 0, 0.12, -0.6, 0.12, -0.05, 0, 0, -0.12], 3)); wing.computeVertexNormals();
    this.birds = new THREE.InstancedMesh(wing, new THREE.MeshBasicMaterial({ color: "#3b4a68", side: THREE.DoubleSide }), 14); this.birds.frustumCulled = false; this.scene.add(this.birds);
  }

  private scatterFood() {
    const r = random(21), kinds = ["onion", "tomato", "potato", "banana", "egg", "garlic", "coconut", "fish"], m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler();
    kinds.forEach((k, n) => {
      const parts: THREE.Mesh[] = []; this.props[k]?.updateMatrixWorld(true); this.props[k]?.traverse((o) => { if ((o as THREE.Mesh).isMesh && !/col/i.test(o.name)) parts.push(o as THREE.Mesh); });
      const spots: THREE.Matrix4[] = [];
      for (let s = 0; s < 3; s++) for (let i = 0; i < 5; i++) if ((s * 5 + i * 3) % kinds.length === n) for (let j = 0; j < 26; j++) {
        const big = k === "coconut" ? 1.6 : k === "garlic" || k === "egg" ? 1.5 : 1.25;
        const dx = -0.36 + (j % 7) * 0.12 + r() * 0.03, dz = -0.2 + Math.floor(j / 7) * 0.12 + r() * 0.03;
        q.setFromEuler(e.set(r() * 6, r() * 6, r() * 6));
        spots.push(m.clone().compose(new THREE.Vector3(14 - 7.6 + s * 7.6 - 2.15 + i * 1.07 + dx, 1.17 + (dz + 0.2) * 0.18 + r() * 0.05, 11.4 + dz), k === "fish" ? new THREE.Quaternion().setFromEuler(e.set(0, r() * 0.4, 0)) : q, new THREE.Vector3(big, big, big)));
      }
      for (const p of parts) {
        const mat = (p.material as THREE.MeshStandardMaterial).clone(); mat.color.set(TINT[k]); mat.roughness = 0.6;
        const inst = new THREE.InstancedMesh(p.geometry, mat, spots.length);
        spots.forEach((s, i) => inst.setMatrixAt(i, new THREE.Matrix4().multiplyMatrices(s, p.matrixWorld)));
        inst.castShadow = true; inst.receiveShadow = true; this.scene.add(inst);
      }
    });
  }

  resize(w: number, h: number, ratio: number) {
    this.renderer.setPixelRatio(Math.min(ratio, this.low ? 1.25 : 1.75));
    this.renderer.setSize(w, h, false);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
  }

  // --- The town going about its day ---

  private neighbours(hour: number, dt: number) {
    const c = this.cast, evening = hour > 17.6 || hour < 5, t = this.time;
    for (const a of Object.values(c)) if (a.id !== "you") a.group.visible = true;
    c.omar.at(14, 0.06, 12.05, Math.PI).play(evening ? "idle" : "work_shop");
    c.kofi.drop();
    if (!evening) { c.kofi.at(57, 0.1, 5.6, -Math.PI / 2).play("work_farm"); c.kofi.hold(this.hoe, "shaft"); this.scene.add(this.hoe); }
    else c.kofi.at(33.6, 0, 6.05, 0.9).play("talk_hands");
    // The cafe table: two old friends, and whoever stops by.
    c.sam.at(35.1, 0, 5.75, Math.PI * 0.62).play("talk_calm"); c.yuki.at(36.6, 0, 5.45, -Math.PI * 0.4).play(Math.floor(t / 7) % 2 ? "laugh" : "idle_shift");
    c.sam.smile = 0.4; c.yuki.smile = 0.6; c.sam.talking = Math.floor(t / 3.5) % 2 === 0;
    c.lena.at(26.8 + Math.sin(t * 0.05) * 0.3, 0, -4.9, 0.2).play("idle_shift");
    // Two children and a ball on the green.
    const k = t * 0.42, leo = c.leo.group, r = 5.2;
    leo.position.set(-22 + Math.cos(k) * r * 1.25, 0, 32 + Math.sin(k) * r * 0.8); leo.rotation.y = Math.atan2(-Math.sin(k) * 1.25, Math.cos(k) * 0.8); c.leo.play("run"); c.leo.smile = 0.8;
    const hop = Math.abs(Math.sin(t * 3.1)) * 0.22, kb = k + 0.2;
    this.ball.position.set(-22 + Math.cos(kb) * r * 1.25, 0.13 + hop, 32 + Math.sin(kb) * r * 0.8); this.ball.rotation.x = t * 6; this.ball.rotation.z = t * 2;
    c.mia.at(-22, 0, 32.4, 0).play("wave"); c.mia.group.rotation.y = Math.atan2(leo.position.x + 22, leo.position.z - 32.4); c.mia.smile = 0.85;
    this.rosaSits(dt);
  }

  private rosaSits(dt: number) {
    const a = this.cast.rosa, ill = this.hud.rosa < 74;
    if (a.now === "hug_back") return;
    a.at(SPOT.rosa.x, 0.51, SPOT.rosa.z - 0.12, 0).play("sit");
    a.smile = ill ? -0.45 : 0.45;
    this.coughAt -= dt;
    if (this.coughAt <= 0) { if (ill && !a.busy) a.also("cough"); this.coughAt = this.hud.rosa < 55 ? 5 : 7.5; }
  }

  /** Close enough that the spoon reaches her mouth. */
  private besideRosa() {
    const r = this.cast.rosa; if (r.now !== "sit") r.play("sit", 0);
    r.at(SPOT.rosa.x, 0.51, SPOT.rosa.z - 0.12, 0).update(0); r.group.updateMatrixWorld(true); r.headAt(V);
    this.cast.you.at(V.x, 0.3, V.z + 0.76, Math.PI);
  }

  // --- The story, moved by scrolling ---

  toStory() {
    this.mode = "story"; this.hud = this.freshDay(); this.pot = Cook.mk("pot"); this.busy = 0; this.busyThen = null; this.chapter = -1; this.storyBlend = 1;
    this.push(true);
  }

  private enter(s: Shot) {
    const you = this.cast.you;
    you.drop(); you.stopAlso(); you.look = null; you.talking = false; you.smile = 0.2;
    this.cast.rosa.look = null; this.cast.rosa.stopAlso();
    if (this.cast.rosa.now === "hug_back") { this.cast.rosa.play("sit", 0); }
    this.bowl.removeFromParent();
    this.still = 0;
    this.hud.rosa = s.rosa ?? 62;
    this.coughAt = 0.9;
    const scene = this.scene;
    switch (s.act) {
      case "watch": you.at(-35.1, 0, -3.95, Math.PI * 0.86).play("idle", 0); you.smile = -0.2; you.look = this.cast.rosa.headAt().clone(); break;
      case "walk": you.at(s.x ?? 0, 0, s.z ?? 0, s.turn ?? 0).play("walk_happy", 0); break;
      case "buy": you.at(14.2, 0.05, 10.15, 0).play("talk_hands", 0); you.talking = true; this.cast.omar.look = you.headAt().clone(); break;
      case "stir": you.at(SPOT.cook.x + 0.02, 0.3, SPOT.cook.z, -Math.PI / 2).play("stir", 0); you.hold(this.ladle, "tool"); scene.add(this.ladle); break;
      case "feed": this.besideRosa(); you.play("feed", 0); you.hold(this.spoon, "tool"); you.hold(this.bowl, "cup"); scene.add(this.spoon, this.bowl); break;
      case "farm": you.at(57.2, 0.1, 9.2, -Math.PI / 2).play("work_farm", 0, false, 2.4); { const h = this.hoe.clone(); you.hold(h, "shaft"); scene.add(h); } break;
      case "sit": you.at(37.2, 0, 6.9, -2.6).play("laugh", 0); you.smile = 0.8; break;
      case "hug": you.at(-36.2, 0, -3.1, 1.15).play("hug", 0, true); this.cast.rosa.at(-36.2 + Math.sin(1.15) * 0.42, 0, -3.1 + Math.cos(1.15) * 0.42, 1.15 + Math.PI).play("hug_back", 0, true); you.smile = 0.6; this.cast.rosa.smile = 0.7; break;
      default: if (this.progress < 1) { you.at(-34.9, 0, -2.9, 0.75).play("wave", 0); you.smile = 0.8; } else you.at(-37.4, 0, -3.4, 0.35).play("idle", 0);
    }
    this.pot = Cook.mk("pot");
    if (s.act === "stir" || s.act === "feed") { Cook.add(this.pot, "rice", 1); Cook.add(this.pot, "water", 9); Cook.add(this.pot, "salt", 1); Cook.add(this.pot, "onion", 0.6); this.pot.items.forEach((i: { k: string; size: number }) => { if (i.k === "onion") i.size = 0.25; }); this.pot.heat = 2; for (let i = 0; i < 170; i++) Cook.step(this.pot, 0.1); }
  }

  shotAt(i: number) { return CHAPTERS[THREE.MathUtils.clamp(i, 0, CHAPTERS.length - 1)]; }

  private story(dt: number) {
    const i = Math.min(CHAPTERS.length - 1, Math.floor(this.progress)), k = THREE.MathUtils.clamp(this.progress - i, 0, 1), s = CHAPTERS[i];
    if (i !== this.chapter) {
      this.from.pos.copy(this.cam); this.from.aim.copy(this.aim);
      const first = this.chapter < 0; this.chapter = i; this.enter(s); this.storyBlend = first || this.opts.film ? 1 : 0;
    }
    this.still += dt;
    this.storyBlend = Math.min(1, this.storyBlend + dt / 1.5);
    const e = THREE.MathUtils.smootherstep(k, 0, 1), b = THREE.MathUtils.smootherstep(this.storyBlend, 0, 1);
    this.cam.fromArray(s.from).lerp(V.fromArray(s.to), e);
    this.aim.fromArray(s.aim).lerp(V.fromArray(s.aimTo ?? s.aim), e);
    if (this.camera.aspect < 0.9) { V.copy(this.cam).sub(this.aim).multiplyScalar(s.act ? 1.75 : 1.25); this.cam.copy(this.aim).add(V); }
    const hour = THREE.MathUtils.lerp(s.hour, s.hourTo ?? s.hour, e);
    this.hud.hour = hour;
    this.neighbours(hour, dt);
    const you = this.cast.you;
    if (s.act === "walk") { const sp = 1.24 * dt; you.group.position.x += Math.sin(you.group.rotation.y) * sp; you.group.position.z += Math.cos(you.group.rotation.y) * sp; if (this.still > 13 && !this.opts.film) { this.enter(s); } if (s.follow) { V.copy(you.group.position).sub(W.set(s.x!, 0, s.z!)); this.cam.add(V); this.aim.add(V); } }
    if (s.act === "hug" && this.still > 7 && !this.opts.film) { you.now = ""; this.cast.rosa.now = "hug_back"; this.still = 0; you.play("hug", 0, true); this.cast.rosa.play("hug_back", 0, true); }
    if (s.act === "stir") Cook.step(this.pot, dt * 0.4);
    if (b < 1) { this.cam.lerpVectors(this.from.pos, V.copy(this.cam), b); this.aim.lerpVectors(this.from.aim, V.copy(this.aim), b); this.cam.y += Math.sin(b * Math.PI) * Math.min(9, this.from.pos.distanceTo(this.cam) * 0.22); }
    this.camera.fov = s.fov ?? 42;
    // Leave room for the words: what matters stands on the other side.
    const lean = i < CHAPTERS.length - 1 && this.camera.aspect > 1.1 ? (this.opts.film || s.side === "left" ? -0.14 : 0.14) : 0;
    this.lean = this.opts.film ? lean : THREE.MathUtils.damp(this.lean, lean, 3, dt);
    this.sky.set(hour, this.aim, s.act ? 16 : 52, this.time);
  }

  // --- Playing the first day ---

  toPlay() {
    this.hud = this.freshDay(); this.pot = Cook.mk("pot"); this.mode = "play";
    const you = this.cast.you; you.drop(); you.stopAlso(); you.look = null; you.talking = false; you.smile = 0.1;
    this.bowl.removeFromParent();
    if (this.cast.rosa.now === "hug_back") this.cast.rosa.play("sit", 0);
    you.at(-36.6, 0, -3.2, Math.PI * 0.75).play("idle", 0);
    this.yaw = 0.42; this.pitch = 0.2; this.dist = 4.4; this.walkSpeed = 0; this.busy = 0;
    this.push(true);
  }

  orbit(dx: number, dy: number) { this.yaw -= dx * 0.0052; this.pitch = THREE.MathUtils.clamp(this.pitch + dy * 0.004, -0.12, 1.15); }
  zoom(d: number) { this.dist = THREE.MathUtils.clamp(this.dist + d, 2.4, 9); }

  private doing(sec: number, then: () => void) { this.busy = sec; this.busyThen = then; this.walkSpeed = 0; }
  private say(t: string) { this.hud.note = t; clearTimeout(this.noteTimer); this.noteTimer = setTimeout(() => { this.hud.note = ""; this.push(true); }, 4200); this.push(true); }
  private noteTimer: ReturnType<typeof setTimeout> | undefined;

  /** The thing in front of you, and the physical action. Never advice. */
  private spot(): [string, string] | null {
    const p = this.cast.you.group.position, h = this.hud;
    if (this.busy > 0 || h.asleep) return null;
    if (near(p, SPOT.cook) < 1.1) return ["stove", "Stove: cook"];
    if (near(p, SPOT.carer) < 1.5) return h.bowl ? ["feed", `Rosa: give ${h.bowl.name.toLowerCase()}`] : ["sitby", "Rosa: hold her hand"];
    if (near(p, SPOT.stall) < 1.6) return ["stall", h.hour < 17.6 ? "Stall: open the purse" : "Stall: closed"];
    if (near(p, SPOT.clinic) < 1.8) return ["clinic", h.hour < 17 && h.hour >= 9 ? `Clinic: pay ${PRICE.clinic} coins` : "Clinic: closed"];
    if (near(p, SPOT.field) < 3) return ["field", h.hour < 17 ? "Field: work an hour" : "Field: too dark"];
    if (near(p, SPOT.bed) < 1.1) return ["bed", "Door: go in and sleep"];
    if (h.bowl) return ["eat", `Bowl: eat ${h.bowl.name.toLowerCase()}`];
    if (h.bag.bun > 0) return ["bun", "Bun: eat"];
    return null;
  }

  act() {
    const s = this.spot(), h = this.hud, you = this.cast.you;
    if (!s || h.cooking || h.stall) return;
    const face = (v: THREE.Vector3) => { you.group.rotation.y = Math.atan2(v.x - you.group.position.x, v.z - you.group.position.z); };
    switch (s[0]) {
      case "stove": you.at(SPOT.cook.x, 0.3, SPOT.cook.z, -Math.PI / 2).play("idle"); h.cooking = { status: "", dish: "", heat: this.pot.heat, hot: false }; break;
      case "stall": if (h.hour < 17.6) { face(W.set(14, 0, 12)); h.stall = true; this.cast.omar.look = you.headAt().clone(); } break;
      case "feed": {
        const b = h.bowl!;
        this.besideRosa(); you.play("feed"); you.drop(); you.hold(this.spoon, "tool"); you.hold(this.bowl, "cup"); this.scene.add(this.spoon, this.bowl);
        this.doing(7.5, () => {
          const good = (b.gentle - 50) * 0.22 + (b.safe - 80) * 0.35 + Math.min(6, b.kcal / 40);
          h.rosa = THREE.MathUtils.clamp(h.rosa + good, 5, 100); if (good > 2) h.rosaFed = true; h.bowl = null; you.drop(); h.hour += 0.4; you.play("idle");
          this.say(good > 9 ? "She eats all of it, slowly." : good > 2 ? "She eats about half." : "She turns her head away after two spoons.");
        });
        break;
      }
      case "sitby": this.cast.rosa.look = you.headAt().clone(); you.look = this.cast.rosa.headAt().clone(); face(SPOT.rosa); you.play("talk_calm"); you.talking = true; this.doing(4, () => { you.look = null; this.cast.rosa.look = null; you.talking = false; you.play("idle"); h.hour += 0.25; this.say(h.rosa < 55 ? "Her hand is very hot." : h.rosa < 74 ? "Her hand is warm. She coughs." : "Her hand is cool. She smiles at you."); }); break;
      case "clinic": if (h.hour >= 9 && h.hour < 17) { if (h.coins >= PRICE.clinic) { h.coins -= PRICE.clinic; h.rosa = Math.min(100, h.rosa + 14); h.hour += 1; this.say("The nurse walks back with you to see Rosa."); } else this.say(`You have ${h.coins} coins.`); } break;
      case "field": if (h.hour < 17) { you.at(57.2, 0.1, 9.2, -Math.PI / 2).play("work_farm"); you.hold(this.hoe.clone(), "shaft"); this.scene.add(you.holds[you.holds.length - 1].prop); this.doing(5, () => { you.drop(); you.play("idle"); h.hour += 1; h.coins += PRICE.wage; h.worked++; h.food = Math.max(0, h.food - 7); you.at(55, 0, 8.6, -Math.PI / 2); this.push(true); }); } break;
      case "eat": { const b = h.bowl!; h.food = Math.min(100, h.food + b.kcal / 7); h.bowl = null; you.drop(); this.say(b.taste > 60 ? "Warm, and good." : "It fills you, a little."); break; }
      case "bun": h.bag.bun--; h.food = Math.min(100, h.food + 14); break;
      case "bed": this.sleep(); break;
    }
    this.push(true);
  }

  buy(what: "onion" | "egg" | "bun") { const h = this.hud; if (h.coins >= PRICE[what]) { h.coins -= PRICE[what]; h.bag[what]++; } this.push(true); }
  prices = PRICE;
  closeStall() { this.hud.stall = false; this.cast.omar.look = null; this.push(true); }

  addToPot(k: "rice" | "water" | "salt" | "onion" | "egg") {
    const b = this.hud.bag;
    if (k === "rice") { if (b.rice < 50) return; b.rice -= 50; Cook.add(this.pot, "rice", 1); }
    else if (k === "water") { if (this.pot.water > 1900) return; Cook.add(this.pot, "water", 2); }
    else if (k === "salt") { if (b.salt < 1) return; b.salt--; Cook.add(this.pot, "salt", 1); }
    else if (k === "onion") { if (b.onion < 1) return; b.onion--; const i = Cook.add(this.pot, "onion", 1); if (i) i.size = 0.25; }
    else { if (b.egg < 1) return; b.egg--; const i = Cook.add(this.pot, "egg", 1); if (i) i.shell = 0; }
    this.push(true);
  }
  heat(n: number) { this.pot.heat = n; if (this.hud.cooking) this.hud.cooking.heat = n; this.push(true); }
  stirPot() { Cook.stir(this.pot); const y = this.cast.you; if (!y.holds.length) { y.hold(this.ladle, "tool"); this.scene.add(this.ladle); } y.play("stir"); this.push(true); }
  serve() {
    const h = this.hud, j = Cook.judge(this.pot);
    if (!j || !j.name) return;
    h.bowl = { name: j.name, taste: j.taste, gentle: j.gentle, safe: j.safe, kcal: j.kcal };
    this.pot = Cook.mk("pot"); this.leaveStove();
    this.cast.you.hold(this.bowl, "between"); this.scene.add(this.bowl);
    this.push(true);
  }
  emptyPot() { this.pot = Cook.mk("pot"); this.push(true); }
  leaveStove() { this.hud.cooking = null; const y = this.cast.you; y.drop(this.ladle); y.play("idle"); this.push(true); }

  private sleep() { const h = this.hud; h.asleep = true; h.bowl = null; this.cast.you.drop(); this.cast.you.group.visible = false; this.push(true); }
  wake() {
    const h = this.hud;
    h.rosa = THREE.MathUtils.clamp(h.rosa + (h.rosaFed ? 6 : h.rosa > 80 ? -3 : -13), 4, 100);
    h.day++; h.hour = 6.8; h.food = Math.max(5, h.food - 26); h.rosaFed = false; h.worked = 0; h.asleep = false;
    if (h.bag.rice < 100) h.bag.rice += 0;
    const y = this.cast.you; y.group.visible = true; y.at(-37.5, 0.3, -7.9, 0).play("idle", 0); this.yaw = 0; this.push(true);
  }

  private push(now = false) {
    const h = this.hud;
    h.sick = h.rosa < 40 ? "very ill" : h.rosa < 74 ? "coughing" : "";
    if (now || this.time - this.lastHud > 0.2) { this.lastHud = this.time; this.onHud({ ...h, bag: { ...h.bag }, cooking: h.cooking ? { ...h.cooking } : null }); }
  }

  private play(dt: number) {
    const h = this.hud, you = this.cast.you, p = you.group.position;
    if (!h.asleep) { h.hour = Math.min(23.9, h.hour + dt / 26); h.food = Math.max(0, h.food - dt * 0.035); }
    if (this.pot.heat > 0 || this.pot.T > 40) for (let i = 0; i < 2; i++) Cook.step(this.pot, dt * 0.6);
    if (h.cooking) { const j = Cook.empty(this.pot) ? null : Cook.judge(this.pot); h.cooking.status = Cook.status(this.pot); h.cooking.dish = j?.name ?? ""; h.cooking.hot = this.pot.T > 60; }
    if (this.busy > 0) { this.busy -= dt; if (this.busy <= 0) { this.busy = 0; const f = this.busyThen; this.busyThen = null; f?.(); } }
    const frozen = this.busy > 0 || !!h.cooking || h.stall || h.asleep;
    let mx = this.stick.x, my = this.stick.y;
    if (this.keys.has("w") || this.keys.has("arrowup")) my -= 1;
    if (this.keys.has("s") || this.keys.has("arrowdown")) my += 1;
    if (this.keys.has("a") || this.keys.has("arrowleft")) mx -= 1;
    if (this.keys.has("d") || this.keys.has("arrowright")) mx += 1;
    const len = Math.min(1, Math.hypot(mx, my)), run = this.keys.has("shift") && !h.bowl;
    const want = frozen || len < 0.12 ? 0 : (h.bowl ? 1.5 : run ? 4.2 : 1.9) * len;
    this.walkSpeed = THREE.MathUtils.damp(this.walkSpeed, want, want > this.walkSpeed ? 7 : 11, dt);
    if (want > 0) you.group.rotation.y = turnTo(you.group.rotation.y, this.yaw + Math.atan2(mx, my), 1 - Math.exp(-dt * 11));
    if (this.walkSpeed > 0.06) {
      p.x += Math.sin(you.group.rotation.y) * this.walkSpeed * dt; p.z += Math.cos(you.group.rotation.y) * this.walkSpeed * dt;
      const R = 0.3;
      for (const s of SOLIDS) { const dx = p.x - s.x, dz = p.z - s.z, ox = s.hx + R - Math.abs(dx), oz = s.hz + R - Math.abs(dz); if (ox > 0 && oz > 0) { if (ox < oz) p.x += Math.sign(dx) * ox; else p.z += Math.sign(dz) * oz; } }
      for (const a of Object.values(this.cast)) if (a !== you) { const d = near(p, a.group.position); if (d < 0.5 && d > 0) { p.x += ((p.x - a.group.position.x) / d) * (0.5 - d); p.z += ((p.z - a.group.position.z) / d) * (0.5 - d); } }
      const w = Math.hypot(p.x + 64, p.z); if (w < 9.6 && Math.abs(p.z) > 0.8) { p.x = -64 + ((p.x + 64) / w) * 9.6; p.z = (p.z / w) * 9.6; }
      p.x = THREE.MathUtils.clamp(p.x, -78, 82); p.z = THREE.MathUtils.clamp(p.z, -48, 52);
      const running = this.walkSpeed > 2.7;
      you.play(h.bowl ? "walk_carry" : running ? "run" : "walk", 0.22); you.pace(this.walkSpeed / (h.bowl ? 1.1 : running ? 2.07 : 1.352));
    } else if (!frozen && !["idle", "carry"].includes(you.now)) you.play(h.bowl ? "carry" : "idle", 0.25);
    const wantY = Math.hypot(p.x + 58, p.z) < 6 && Math.abs(p.z) < 0.9 && p.x < -54.5 ? 0.28 : Math.max(-0.6, groundY(p.x, p.z));
    p.y = THREE.MathUtils.damp(p.y, you.now === "work_farm" ? 0.1 : wantY, 14, dt);
    const s = this.spot(); h.prompt = h.cooking || h.stall ? "" : s?.[1] ?? "";
    this.neighbours(h.hour, dt);
    // Camera
    if (h.cooking) { this.aim.lerp(V.set(SPOT.stove.x, 1.33, SPOT.stove.z), 1 - Math.exp(-dt * 5)); this.cam.lerp(W.set(SPOT.stove.x - 0.2, 2.12, SPOT.stove.z + 0.98), 1 - Math.exp(-dt * 5)); this.camera.fov = 40; }
    else {
      V.set(p.x, p.y + 1.42, p.z);
      this.aim.lerp(V, 1 - Math.exp(-dt * 14));
      const cp = Math.cos(this.pitch), d = h.stall ? 3 : this.dist;
      W.set(this.aim.x + Math.sin(this.yaw) * cp * d, this.aim.y + Math.sin(this.pitch) * d, this.aim.z + Math.cos(this.yaw) * cp * d);
      // Come closer instead of going through a wall.
      let t = 1; for (let i = 1; i <= 14; i++) { const q = i / 14, x = THREE.MathUtils.lerp(this.aim.x, W.x, q), z = THREE.MathUtils.lerp(this.aim.z, W.z, q), y = THREE.MathUtils.lerp(this.aim.y, W.y, q); if (y < 5.5 && SOLIDS.some((s) => s.hx > 1 && s.hz > 1 && Math.abs(x - s.x) < s.hx + 0.15 && Math.abs(z - s.z) < s.hz + 0.15)) { t = Math.max(0.25, (i - 1.4) / 14); break; } }
      W.lerpVectors(this.aim, W.clone(), t); W.y = Math.max(W.y, groundY(W.x, W.z) + 0.25);
      this.cam.lerp(W, 1 - Math.exp(-dt * 10)); this.camera.fov = 50;
    }
    this.sky.set(h.hour, this.aim, 24, this.time);
    this.push();
  }

  // --- Drawing ---

  private drawPot() {
    const p = this.pot, solid = Cook.solids(p), level = 0.03 + Math.min(0.066, ((p.water + p.oil + solid * 0.75) / 1000 / (Math.PI * 0.139 * 0.139)) * 2.2);
    this.potWater.visible = p.water > 4; this.potWater.position.y = level;
    const rice = p.items.filter((i: { k: string }) => i.k === "rice"), rg = rice.reduce((a: number, i: { g: number }) => a + i.g, 0), hyd = rice[0]?.hyd ?? 0, cooked = Math.min(1, rice[0]?.cook ?? 0), brown = Math.min(1, rice[0]?.brown ?? 0);
    const wm = this.potWater.material as THREE.MeshStandardMaterial; wm.color.set("#a9dcec").lerp(new THREE.Color("#fff6de"), rg > 0 ? 0.25 + cooked * 0.65 : 0); wm.opacity = rg > 0 ? 0.62 + cooked * 0.24 : 0.62; wm.roughness = 0.1 + cooked * 0.25;
    const boil = p.T > 95 && p.water > 5 ? 1 : p.T > 80 && p.water > 5 ? 0.35 : 0, n = Math.min(420, Math.round(rg * 2.8)), m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), s = 1 + Math.min(1.1, hyd * 0.42);
    this.grains.count = n; (this.grains.material as THREE.MeshStandardMaterial).color.set("#fffaf0").lerp(new THREE.Color("#4a2a14"), brown);
    const top = p.water > 5 ? level + cooked * 0.0015 - 0.001 : 0.032 + Math.min(0.05, rg * 0.0003 * (1 + hyd));
    for (let i = 0; i < n; i++) {
      const a = i * 2.39996, r = 0.13 * Math.sqrt((i + 0.5) / Math.max(n, 1)), t = this.time * 2 + i, w = boil * 0.006;
      m.compose(V.set(Math.cos(a) * r + Math.sin(t * 1.3) * w, top + (i % 4) * 0.0014 - (boil ? 0 : p.water > 5 && cooked < 0.3 ? Math.min(0.02, level * 0.3) : 0) + Math.sin(t * 2.1) * w * 0.7, Math.sin(a) * r + Math.cos(t) * w), q.setFromEuler(e.set(0, i * 1.7 + Math.sin(t * 0.7) * boil, Math.sin(i) * 0.4)), W.setScalar(s));
      this.grains.setMatrixAt(i, m);
    }
    this.grains.instanceMatrix.needsUpdate = true;
    let b = 0;
    for (const it of p.items as { k: string; g: number; cook: number; brown: number }[]) {
      const base = ({ onion: "#e9a6cb", egg: "#ffd23f" } as Record<string, string>)[it.k]; if (!base) continue;
      const c = new THREE.Color(base).lerp(new THREE.Color("#fff0d8"), Math.min(0.55, it.cook * 0.5)).lerp(new THREE.Color("#3f2412"), Math.min(1, it.brown));
      for (let i = 0; i < Math.min(24, it.g / 2.6) && b < 60; i++, b++) { const a = i * 2.4 + 1 + b, r = 0.118 * Math.sqrt(((i * 7) % 24 + 0.5) / 24), t = this.time * 1.6 + i; m.compose(V.set(Math.cos(a) * r, top + 0.004 + Math.sin(t) * boil * 0.004, Math.sin(a) * r), q.setFromEuler(e.set(Math.sin(t) * 0.3 * boil, i, 0.2)), W.setScalar(0.9)); this.bits.setMatrixAt(b, m); this.bits.setColorAt(b, c); }
    }
    this.bits.count = b; this.bits.instanceMatrix.needsUpdate = true; if (this.bits.instanceColor) this.bits.instanceColor.needsUpdate = true;
    this.flame.visible = p.heat > 0; this.flame.scale.set(1, 0.5 + p.heat * 0.5 + Math.sin(this.time * 30) * 0.08, 1);
    const hot = THREE.MathUtils.clamp((p.T - 55) / 45, 0, 1) * (Cook.empty(p) ? 0 : 1), smoke = brown > 0.75 || p.T > 215;
    this.steam.forEach((sp, i) => { const k = (this.time * 0.28 + i / 12) % 1; sp.position.set(Math.sin(i * 2.1 + this.time * 0.6) * 0.05 * (1 + k), 0.12 + k * 0.62, Math.cos(i * 1.7) * 0.05 * (1 + k)); sp.scale.setScalar(0.09 + k * 0.26); const mt = sp.material as THREE.SpriteMaterial; mt.opacity = hot * 0.34 * Math.sin(k * Math.PI); mt.color.set(smoke ? "#55504c" : "#ffffff"); });
  }

  tick(dt: number) {
    this.time += dt;
    this.town.wind.value = this.time;
    if (this.mode === "play") this.play(dt); else this.story(dt);
    for (const a of Object.values(this.cast)) { a.update(dt); a.carry(); }
    this.drawPot();
    const lit = this.sky.lamps;
    this.town.glow.emissiveIntensity = lit * 1.15;
    this.town.glow.emissive.setRGB(1 * Math.min(1, lit + 0.02), 0.62 * Math.min(1, lit + 0.02), 0.25 * Math.min(1, lit + 0.02));
    this.town.lights.forEach((l) => (l.intensity = lit * (l.userData.k as number) * 1.5));
    const m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler();
    for (let i = 0; i < 14; i++) { const t = this.time * 0.09 + (i < 8 ? i * 0.035 : 3 + i * 0.05), r = 46 + (i % 5) * 3; m.compose(V.set(Math.cos(t) * r - 5, 21 + (i % 4) * 1.6 + Math.sin(this.time + i) * 0.4, Math.sin(t) * r), q.setFromEuler(e.set(0, -t, 0)), W.set(1, Math.sin(this.time * 7 + i) * 3, 1)); this.birds.setMatrixAt(i, m); }
    this.birds.instanceMatrix.needsUpdate = true;
    this.birds.visible = this.hud.hour < 19.4;
    this.camera.position.copy(this.cam); this.camera.lookAt(this.aim);
    { const w = this.renderer.domElement.width, h = this.renderer.domElement.height; this.camera.setViewOffset(w, h, (this.mode === "play" ? 0 : this.lean) * w, this.camera.aspect < 0.9 && this.mode === "play" && (this.hud.cooking || this.hud.stall) ? h * 0.2 : this.camera.aspect < 0.9 && this.mode === "story" ? h * (this.chapter === 0 || this.chapter === CHAPTERS.length - 1 ? -0.13 : 0.2) : 0, w, h); }
    this.renderer.render(this.scene, this.camera);
  }
}
