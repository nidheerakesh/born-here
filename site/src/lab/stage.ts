import * as THREE from "three";
import { clone } from "three/examples/jsm/utils/SkeletonUtils.js";
import type { GLTF } from "three/examples/jsm/loaders/GLTFLoader.js";
import { makeRenderer } from "../world/gl";
import { opener, textures } from "../world/load";
import { Actor } from "../world/people";
import { join, restyle, STYLES, type Styled } from "./styles";

export const MOVES = [
  { id: "walk_happy", name: "Walk", smile: 0.45, speed: 1.24 },
  { id: "run", name: "Run", smile: 0.3, speed: 3.2 },
  { id: "wave", name: "Wave", smile: 0.5, speed: 0 },
  { id: "laugh", name: "Laugh", smile: 0.6, speed: 0 },
  { id: "talk_hands", name: "Talk", smile: 0.2, speed: 0 },
  { id: "cough_sit", name: "Cough", smile: -0.35, speed: 0 },
];
export const WHO = [{ id: "you", name: "You" }, { id: "rosa", name: "Rosa" }, { id: "omar", name: "Omar" }, { id: "mia", name: "Mia" }];

type Spare = { scene: THREE.Object3D; styled: Map<string, Styled>; actors: Actor[] };

/** Four copies of one person doing one thing, each in its own way of moving. */
export class Stage {
  scene = new THREE.Scene();
  camera = new THREE.PerspectiveCamera(26, 1, 0.1, 60);
  renderer: THREE.WebGLRenderer;
  who = "you"; move = "walk_happy"; slow = false; big = true; face = false;
  /** One style alone, or null to see all. */
  only: number | null = null;
  yaw = 0.55;
  paused = false;
  private sun = new THREE.DirectionalLight("#fff1d6", 2.6);
  private rim = new THREE.DirectionalLight("#ffffff", 1.3);
  private seat: THREE.Mesh; private marks: THREE.InstancedMesh;
  private people = new Map<string, Spare>(); private clips = new Map<string, THREE.AnimationClip>();
  private hips = 1; private t = 0; private tex!: Awaited<ReturnType<typeof textures>>; private fetchOne!: (n: string) => Promise<GLTF>;
  private aim = new THREE.Vector3(); private tall = 1.6; private ground = 0; private owed = 0;

  constructor(private canvas: HTMLCanvasElement) {
    this.renderer = makeRenderer(canvas);
    this.renderer.shadowMap.enabled = true; this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.toneMapping = THREE.NeutralToneMapping; this.renderer.setScissorTest(true);
    this.sun.castShadow = true; this.sun.shadow.mapSize.set(1024, 1024); this.sun.shadow.normalBias = 0.02; this.sun.shadow.radius = 5;
    const c = this.sun.shadow.camera; c.left = c.bottom = -1.7; c.right = c.top = 1.7; c.far = 14;
    this.sun.position.set(2.6, 5, 3.4); this.sun.target.position.set(0, 0.8, 0); this.rim.position.set(-3, 3, -4);
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(40, 40).rotateX(-Math.PI / 2), new THREE.ShadowMaterial({ opacity: 0.26, color: "#4a1d10" })); floor.receiveShadow = true;
    this.seat = new THREE.Mesh(new THREE.CylinderGeometry(0.27, 0.24, 1, 40), new THREE.MeshStandardMaterial({ color: "#fff3dc", roughness: 0.7 })); this.seat.castShadow = this.seat.receiveShadow = true;
    this.marks = new THREE.InstancedMesh(new THREE.CircleGeometry(0.2, 32).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: "#fff", transparent: true, opacity: 0.34, depthWrite: false }), 14);
    this.scene.add(this.sun, this.sun.target, this.rim, new THREE.HemisphereLight("#fff8ea", "#ffb58a", 1.7), floor, this.seat, this.marks);
  }

  async load(base: string, onShare: (s: number) => void) {
    this.fetchOne = await opener(base, (got) => onShare(Math.min(0.97, got / 1.75e6)));
    const [file, tex] = await Promise.all([this.fetchOne("clips"), textures(base)]);
    this.tex = tex; this.hips = file.scene.getObjectByName("hips")!.position.y;
    file.animations.forEach((a) => this.clips.set(a.name, a));
    this.clips.set("cough_sit", join(this.clips.get("sit")!, this.clips.get("cough")!, "cough_sit"));
    await this.show("you", "walk_happy");
    onShare(1);
  }

  /** Changes the person and what they do. */
  async show(who: string, move: string) {
    let p = this.people.get(who);
    if (!p) {
      const g = await this.fetchOne(who), spare = clone(g.scene);
      const actors = STYLES.map(() => new Actor(who, { ...g, scene: clone(g.scene) as THREE.Group }, new Map(), this.tex, this.hips, 1));
      p = { scene: spare, styled: new Map(), actors };
      actors.forEach((a, i) => (a.faceGain = STYLES[i].face));
      this.people.set(who, p);
    }
    const k = p.scene.getObjectByName("hips")!, scale = p.actors[0].bones.hips.userData.rest ?? (p.actors[0].bones.hips.userData.rest = k.position.y / this.hips), m = MOVES.find((x) => x.id === move)!;
    p.actors.forEach((a, i) => {
      const key = `${STYLES[i].id}:${move}`;
      if (!p.styled.has(key)) p.styled.set(key, restyle(this.clips.get(move)!, STYLES[i], p.scene, scale, m.speed === 0));
      a.clips.set(move, p.styled.get(key)!.clip);
      a.smile = m.smile; a.talking = move === "talk_hands" || move === "laugh"; a.play(move, 0);
    });
    for (const [n, o] of this.people) o.actors.forEach((a) => (n === who ? this.scene.add(a.group) : a.group.removeFromParent()));
    this.who = who; this.move = move; this.t = 0;
    // Where the feet and the seat are, taken from the plain recording.
    const a = p.actors[0]; a.group.position.set(0, 0, 0); a.group.scale.setScalar(1); a.group.rotation.set(0, 0, 0); a.bones.head.scale.setScalar(1); a.mixer.setTime(0); a.group.updateMatrixWorld(true);
    const y = (b: string) => a.bones[b].getWorldPosition(new THREE.Vector3());
    const sits = move === "cough_sit", foot = Math.min(y("ball_l").y, y("ball_r").y), h = y("hips");
    this.ground = sits ? 0.03 - foot : 0;
    this.seat.visible = sits; const top = Math.max(0.1, h.y + this.ground - 0.09); this.seat.scale.y = top; this.seat.position.set(h.x, top / 2, h.z - 0.02);
    this.tall = y("head").y + this.ground + 0.3; this.aim.set(h.x, 0, h.z);
  }

  /** Length of the loop on show, in seconds. */
  get loop() { return this.people.get(this.who)!.styled.get(`real:${this.move}`)!.clip.duration; }

  /** Draws each style into the box on the page that belongs to it. */
  frame(dt: number, boxes: (DOMRect | null)[]) {
    const p = this.people.get(this.who); if (!p) return;
    const step = this.paused ? 0 : dt * (this.slow ? 0.3 : 1), W = this.canvas.clientWidth, H = this.canvas.clientHeight, r = this.renderer, at = this.canvas.getBoundingClientRect();
    if (r.domElement.width !== Math.round(W * r.getPixelRatio()) || r.domElement.height !== Math.round(H * r.getPixelRatio())) { r.setPixelRatio(Math.min(devicePixelRatio, 1.75)); r.setSize(W, H, false); }
    this.t += step; this.owed += step;
    const speed = MOVES.find((m) => m.id === this.move)!.speed, M = new THREE.Matrix4();
    this.marks.visible = speed > 0;
    p.actors.forEach((a, i) => {
      const s = STYLES[i];
      if (s.step) { if (this.owed >= 1 / s.step) { a.update(this.owed); this.owed %= 1 / s.step / 8; } } else a.update(step);
      const sq = p.styled.get(`${s.id}:${this.move}`)!.squash, k = ((a.mixer.time % (sq.length / 40)) * 40) | 0, tall = sq[Math.min(k, sq.length - 1)];
      a.group.scale.set(1 / Math.sqrt(tall), tall, 1 / Math.sqrt(tall)); a.group.position.y = this.ground;
      a.bones.head.scale.setScalar(this.big ? 1.3 : 1); a.bones.hand_l.scale.setScalar(this.big ? 1.16 : 1); a.bones.hand_r.scale.setScalar(this.big ? 1.16 : 1);
      const box = boxes[i]; if (!box || box.width < 2) return;
      p.actors.forEach((o, j) => (o.group.visible = j === i));
      for (let n = 0; n < 14; n++) { const z = (((n * 0.55 - (s.step ? Math.floor(this.t * s.step) / s.step : this.t) * speed) % 7.7) + 7.7) % 7.7 - 3.85; M.makeTranslation(n % 2 ? 0.42 : -0.42, 0.004, z); this.marks.setMatrixAt(n, M); } this.marks.instanceMatrix.needsUpdate = true;
      const cam = this.camera; cam.aspect = box.width / box.height;
      const high = this.face ? 0.62 : this.tall + (this.big ? 0.12 : 0), mid = this.face ? this.tall - 0.2 : high * 0.47, wide = this.face ? 0.55 : 1.25;
      const d = Math.max((high * 1.24) / 2 / Math.tan((13 * Math.PI) / 180), wide / 2 / Math.tan((13 * Math.PI) / 180) / cam.aspect);
      const look = new THREE.Vector3(this.aim.x, mid, this.aim.z);
      if (this.face) { a.group.updateMatrixWorld(true); a.headAt(look); look.y -= 0.02; }
      cam.position.set(look.x + Math.sin(this.yaw) * d, look.y + d * 0.13, look.z + Math.cos(this.yaw) * d); cam.lookAt(look); cam.updateProjectionMatrix();
      const x = box.left - at.left, y = H - (box.bottom - at.top);
      r.setViewport(x, y, box.width, box.height); r.setScissor(x, y, box.width, box.height); r.setClearColor(s.colour); r.clear(); r.render(this.scene, cam);
    });
  }
}
