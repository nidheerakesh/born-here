import * as THREE from "three";
import { Builder, random } from "./build";

/** The same map as the game (data/places.json), in metres. The road runs along z = 0. */
export const SPOT = {
  stove: new THREE.Vector3(-41.1, 0, -7.4),
  cook: new THREE.Vector3(-40.72, 0, -7.4),
  rosa: new THREE.Vector3(-34, 0, -7.15),
  carer: new THREE.Vector3(-34, 0, -6.35),
  stall: new THREE.Vector3(14, 0, 9.95),
  clinic: new THREE.Vector3(26, 0, -7.6),
  field: new THREE.Vector3(55, 0, 5.5),
  bed: new THREE.Vector3(-37.5, 0, -8.5),
  green: new THREE.Vector3(-22, 0, 31),
};

export type Solid = { x: number; z: number; hx: number; hz: number };
export const SOLIDS: Solid[] = [];
const solid = (x: number, z: number, w: number, d: number) => SOLIDS.push({ x, z, hx: w / 2, hz: d / 2 });

const PORCH = { x0: -42.2, x1: -29.8, z0: -9, z1: -5.55, y: 0.3 };

export function groundY(x: number, z: number) {
  if (x > PORCH.x0 && x < PORCH.x1 && z > PORCH.z0 && z < PORCH.z1 + 0.7) {
    if (z < PORCH.z1) return PORCH.y;
    return x > -38.8 && x < -36.2 ? PORCH.y * 0.5 : 0;
  }
  const r = Math.hypot(x + 64, z);
  if (r < 10) return -1.4 * Math.pow(1 - r / 10, 0.7);
  return hills(x, z);
}

function hills(x: number, z: number) {
  const r = Math.hypot((x - 2) * 0.72, z), t = Math.max(0, r - 62) / 60;
  return t <= 0 ? 0 : Math.pow(t, 1.5) * (9 + 7 * Math.sin(x * 0.035 + 1) * Math.cos(z * 0.03) + 5 * Math.sin(x * 0.08 + z * 0.05));
}

const WOOD = "#a9713f", DARK = "#6b4328", WHITE = "#fff8ea", STONE = "#b9ad9c";

function windowAt(b: Builder, x: number, y: number, z: number, w: number, h: number, shutter: string, flowers = "", side = 0) {
  const t = side * Math.PI / 2, s = Math.sin(t), c = Math.cos(t);
  const put = (dx: number, dy: number, dz: number, bw: number, bh: number, bd: number, col: string, mat: "solid" | "glow" = "solid") =>
    b.box(x + dx * c + dz * s, y + dy, z - dx * s + dz * c, bw, bh, bd, col, mat, [0, t, 0]);
  put(0, 0, 0.02, w, h, 0.05, "#ffdf9a", "glow");
  for (const k of [-1, 1]) {
    put(k * (w / 2 + 0.04), 0, 0.06, 0.1, h + 0.18, 0.1, WHITE);
    put(0, k * (h / 2 + 0.04), 0.06, w + 0.18, 0.1, 0.1, WHITE);
    put(k * (w / 2 + 0.36), 0, 0.07, 0.5, h + 0.1, 0.06, shutter);
    for (let i = 0; i < 5; i++) put(k * (w / 2 + 0.36), -h / 2 + 0.2 + i * (h - 0.3) / 4, 0.11, 0.38, 0.05, 0.03, shutter);
  }
  put(0, 0, 0.06, 0.05, h, 0.05, WHITE);
  put(0, 0, 0.06, w, 0.05, 0.05, WHITE);
  put(0, -h / 2 - 0.1, 0.13, w + 0.35, 0.07, 0.26, WHITE);
  if (flowers) {
    put(0, -h / 2 - 0.27, 0.24, w + 0.1, 0.24, 0.26, WOOD);
    for (let i = 0; i < 9; i++) {
      const dx = -w / 2 + (i + 0.5) * w / 9, lift = -h / 2 - 0.05 + (i % 3) * 0.05;
      b.ball(x + dx * c + 0.27 * s, y + lift, z - dx * s + 0.27 * c, 0.1, i % 2 ? "#4f9a44" : flowers);
    }
  }
}

function door(b: Builder, x: number, z: number, y: number, col: string) {
  b.box(x, y + 1.08, z + 0.03, 1.15, 2.16, 0.09, col);
  for (const [dx, dy] of [[-0.26, 0.62], [0.26, 0.62], [-0.26, 1.45], [0.26, 1.45]]) b.box(x + dx, y + dy, z + 0.09, 0.36, 0.62, 0.04, new THREE.Color(col).multiplyScalar(0.82).getHexString().replace(/^/, "#"));
  for (const k of [-1, 1]) b.box(x + k * 0.66, y + 1.1, z + 0.05, 0.14, 2.3, 0.14, WHITE);
  b.box(x, y + 2.25, z + 0.05, 1.46, 0.14, 0.16, WHITE);
  b.ball(x + 0.44, y + 1.02, z + 0.13, 0.045, "#e8b64c");
}

type House = { x: number; z: number; w: number; d: number; turn: number; wall: string; roof: string; trim: string; door: string; flower: string; style: number };

function house(b: Builder, h: House) {
  b.place(h.x, h.z, h.turn);
  const { w, d } = h, H = 3.1, rise = 2.5, f = d / 2;
  b.box(0, 0.2, 0, w + 0.24, 0.4, d + 0.24, STONE);
  b.box(0, H / 2 + 0.2, 0, w, H, d, h.wall, "solid", [0, 0, 0], 0.13);
  for (const sx of [-1, 1]) {
    b.gable(sx * (w / 2 - 0.1), H + 0.2, 0, d, rise, 0.2, h.wall);
    for (const sz of [-1, 1]) b.box(sx * w / 2, H / 2 + 0.2, sz * f, 0.24, H, 0.24, h.trim);
    windowAt(b, sx * w / 2, 1.95, 0.4, 1.15, 1.25, h.trim, "", sx);
    b.tube(sx * (w / 2 + 0.02), H + 1.2, 0, 0.36, 0.36, 0.12, WHITE, 18, "solid", [0, 0, Math.PI / 2]);
    b.tube(sx * (w / 2 + 0.05), H + 1.2, 0, 0.27, 0.27, 0.12, "#ffdf9a", 18, "glow", [0, 0, Math.PI / 2]);
  }
  b.roof(0, H + 0.16, 0, w + 1.1, d + 1.3, rise + 0.35, h.roof);
  b.box(w * 0.28, H + rise + 0.2, -d * 0.18, 0.7, 1.9, 0.7, "#b5694d");
  b.box(w * 0.28, H + rise + 1.2, -d * 0.18, 0.9, 0.16, 0.9, "#8c4d38");
  for (const k of [-1, 1]) b.box(0, H + 0.12, k * (f + 0.62), w + 1.1, 0.12, 0.13, WHITE);
  if (h.style !== 0) {
    door(b, 0, f, 0.35, h.door);
    windowAt(b, -w * 0.31, 1.95, f, 1.35, 1.3, h.trim, h.flower);
    windowAt(b, w * 0.31, 1.95, f, 1.35, 1.3, h.trim, h.flower);
    b.box(0, 0.17, f + 0.75, 2.6, 0.34, 1.5, "#c9beab");
    b.box(0, 0.08, f + 1.65, 2.2, 0.16, 0.5, "#c9beab");
    if (h.style === 1) {
      for (const k of [-1, 1]) b.tube(k * 1.15, 1.45, f + 1.3, 0.08, 0.1, 2.25, WHITE, 10);
      b.box(0, 2.72, f + 0.78, 2.9, 0.12, 1.75, h.roof, "solid", [0.16, 0, 0]);
    } else {
      b.awning(0, 2.95, f, 2.4, 1.2, 0.42, h.door, WHITE);
    }
    for (const k of [-1, 1]) { b.tube(k * 1.7, 0.27, f + 0.5, 0.26, 0.19, 0.5, "#cf6a45", 12); b.ball(k * 1.7, 0.72, f + 0.5, 0.34, "#4c9a4c"); b.ball(k * 1.7 + 0.12, 0.92, f + 0.6, 0.12, h.flower); b.ball(k * 1.7 - 0.14, 0.86, f + 0.62, 0.1, h.flower); }
  }
}

function home(b: Builder) {
  house(b, { x: -36, z: -14, w: 12, d: 10, turn: 0, wall: "#f7c04a", roof: "#c8452f", trim: "#2f8f8a", door: "#e8542f", flower: "#ff6f8f", style: 0 });
  b.place(-36, -9);
  door(b, -1.5, 0, 0.3, "#e8542f");
  windowAt(b, 2, 2, 0, 1.7, 1.25, "#2f8f8a", "#ff6f8f");
  windowAt(b, 4.7, 2, 0, 1.0, 1.25, "#2f8f8a");
  // The open kitchen porch, so everything that happens can be seen from the road.
  for (let i = 0; i < 31; i++) b.box(-6 + i * 0.4, 0.15, 1.72, 0.38, 0.3, 3.45, i % 3 ? "#c08a55" : "#b57e4a");
  b.box(-1.5, 0.075, 3.85, 2.6, 0.15, 0.62, "#c9beab");
  for (const x of [-5.9, 5.9, 0.1, -3.3]) { b.box(x, 1.65, 3.3, 0.16, 2.75, 0.16, WHITE); b.box(x, 0.45, 3.3, 0.26, 0.3, 0.26, WHITE); }
  b.box(0, 3.0, 3.3, 12.2, 0.18, 0.18, WHITE);
  const rows = 11;
  for (let i = 0; i < rows; i++) b.box(0, 3.62 - i * 0.058, 0.1 + i * 0.37, 12.8, 0.07, 0.42, ["#d14e36", "#c8452f", "#b93d29"][i % 3], "solid", [0.24, 0, 0]);
  // Counter, stove and shelf along the left end.
  b.box(-5.42, 0.72, 1.55, 0.72, 0.84, 2.9, "#f4ead6");
  b.box(-5.42, 1.16, 1.55, 0.8, 0.06, 3.0, "#8b5a37");
  b.box(-5.1, 1.2, 1.6, 0.62, 0.05, 1.0, "#3b4148");
  for (const z of [1.35, 1.85]) { b.tube(-5.12, 1.235, z, 0.13, 0.13, 0.03, "#22262b", 18); b.box(-5.045, 1.0, z, 0.03, 0.07, 0.07, "#d9dde0"); }
  for (const [z, col] of [[0.55, "#2f8f8a"], [2.65, "#e98b3a"]] as const) b.box(-5.045, 0.72, z, 0.03, 0.62, 0.7, col);
  b.box(-5.75, 2.25, 1.5, 0.3, 0.05, 2.4, "#8b5a37");
  ["#e2574c", "#f3b23f", "#4d9de0", "#7bb662", "#f7f2e4", "#c86bb0"].forEach((col, i) => { b.tube(-5.74, 2.39, 0.5 + i * 0.38, 0.09, 0.09, 0.24, col, 12); b.tube(-5.74, 2.53, 0.5 + i * 0.38, 0.095, 0.095, 0.04, WHITE, 12); });
  // Rosa's seat at the edge of the porch.
  b.box(2, 0.6, 1.56, 1.7, 0.09, 0.5, WOOD);
  for (const k of [-0.75, 0.75]) b.box(2 + k, 0.44, 1.56, 0.09, 0.3, 0.42, DARK);
  b.box(2, 1.06, 1.3, 1.7, 0.36, 0.06, WOOD);
  b.box(2.6, 0.72, 1.54, 0.5, 0.14, 0.42, "#4d9de0"); b.box(1.36, 0.72, 1.54, 0.42, 0.14, 0.42, "#f2788f");
  // Pots of flowers and a mat.
  b.box(-1.5, 0.315, 0.75, 1.3, 0.03, 0.8, "#3f7fae"); b.box(-1.5, 0.32, 0.75, 1.0, 0.03, 0.55, "#f6d98a");
  for (const [x, col] of [[4.6, "#ff6f8f"], [5.5, "#ffd23f"], [0.6, "#b48cf2"]] as const) { b.tube(x, 0.52, 3.0, 0.24, 0.17, 0.44, "#cf6a45", 12); b.ball(x, 0.92, 3.0, 0.3, "#4c9a4c"); for (let i = 0; i < 6; i++) b.ball(x + Math.cos(i * 1.05) * 0.24, 1.02 + (i % 2) * 0.12, 3.0 + Math.sin(i * 1.05) * 0.24, 0.075, col); }
}

function market(b: Builder) {
  b.place(14, 16);
  b.box(0, 0.03, -1, 26, 0.06, 15, "#e5cfa4");
  const cols: [string, string][] = [["#e8542f", WHITE], ["#f3b23f", WHITE], ["#2f9c95", WHITE]];
  [-7.6, 0, 7.6].forEach((x, s) => {
    for (const k of [-1, 1]) { b.tube(x + k * 2.75, 1.4, -5.0, 0.07, 0.07, 2.8, WHITE, 10); b.tube(x + k * 2.75, 1.65, -2.4, 0.07, 0.07, 3.3, WHITE, 10); }
    b.place(14, 16, Math.PI);
    b.awning(-x, 3.35, 2.3, 6, 3.4, 0.75, cols[s][0], cols[s][1]);
    b.place(14, 16);
    b.box(x, 0.45, -4.55, 5.4, 0.9, 0.75, "#b9824e"); b.box(x, 0.92, -4.55, 5.6, 0.06, 0.9, "#d7a468");
    for (let i = 0; i < 9; i++) b.box(x - 2.4 + i * 0.6, 0.45, -4.94, 0.05, 0.8, 0.03, "#8f5f35");
    for (let i = 0; i < 5; i++) { b.box(x - 2.15 + i * 1.07, 1.03, -4.62, 0.95, 0.17, 0.66, "#caa06a", "solid", [-0.18, 0, 0]); b.box(x - 2.15 + i * 1.07, 1.1, -4.6, 0.85, 0.12, 0.56, "#6b4a2c", "solid", [-0.18, 0, 0]); }
    solid(14 + x, 16 - 4.5, 5.7, 1.1);
  });
  const store = (x: number, wall: string, roof: string) => { b.box(x, 1.9, 4, 8.2, 3.8, 5, wall, "solid", [0, 0, 0], 0.12); b.box(x, 3.95, 4, 8.7, 0.3, 5.5, roof); b.box(x, 4.2, 4, 7.8, 0.3, 4.6, roof); };
  store(-8.4, "#ef8f9f", "#8c3f6b"); store(0, "#77bfe0", "#2c5f94"); store(8.4, "#a6d49a", "#3f7d4f");
  b.place(14, 16, Math.PI);
  for (const x of [-8.4, 0, 8.4]) { door(b, x, -1.5, 0.05, "#fff3d6"); windowAt(b, x - 2.4, 1.8, -1.5, 1.7, 1.5, WHITE); windowAt(b, x + 2.4, 1.8, -1.5, 1.7, 1.5, WHITE); }
  solid(14, 20, 25.5, 5.4);
}

function clinic(b: Builder) {
  b.place(26, -14);
  b.box(0, 0.2, 0, 14.3, 0.4, 10.3, STONE);
  b.box(0, 2.0, 0, 14, 3.6, 10, "#f4fbfb", "solid", [0, 0, 0], 0.1);
  b.box(0, 0.75, 0, 14.06, 0.7, 10.06, "#35a7a0");
  b.box(0, 3.95, 0, 14.9, 0.35, 10.9, "#35a7a0"); b.box(0, 4.2, 0, 13.6, 0.3, 9.6, "#2b8a85");
  door(b, 0, 5, 0.35, "#35a7a0");
  for (const x of [-5, -2.6, 2.6, 5]) windowAt(b, x, 2.1, 5, 1.3, 1.4, "#bfe6e2");
  b.box(0, 3.35, 5.1, 1.1, 1.1, 0.1, WHITE); b.box(0, 3.35, 5.17, 0.78, 0.26, 0.06, "#e8542f"); b.box(0, 3.35, 5.17, 0.26, 0.78, 0.06, "#e8542f");
  b.box(0, 0.17, 5.8, 3, 0.34, 1.6, "#d8d0c2");
  b.box(4, 0.45, 5.9, 2.2, 0.08, 0.5, WOOD); for (const k of [-0.9, 0.9]) b.box(4 + k, 0.22, 5.9, 0.08, 0.44, 0.44, DARK);
}

function cafe(b: Builder) {
  b.place(36, 12, Math.PI);
  b.box(0, 1.7, -0.6, 7, 3.4, 4.6, "#f29a5b", "solid", [0, 0, 0], 0.12);
  b.box(0, 3.5, -0.6, 7.6, 0.25, 5.2, "#7a3d5d"); b.box(0, 3.72, -0.6, 6.6, 0.25, 4.2, "#8f4a6e");
  b.awning(0, 3.05, 1.7, 7, 1.7, 0.6, "#7a3d5d", "#ffe9c9");
  b.box(0, 1.75, 1.72, 5.6, 1.5, 0.06, "#ffdf9a", "glow");
  b.box(0, 0.98, 1.95, 6, 0.1, 0.65, "#8b5a37"); b.box(0, 0.5, 1.9, 5.8, 0.95, 0.4, "#fff3df");
  ["#4d9de0", "#e2574c", "#7bb662", "#f3b23f", "#fff"].forEach((c, i) => b.tube(-2 + i, 1.1, 1.95, 0.07, 0.055, 0.14, c, 12));
  for (const [x, z, col] of [[-3.4, 5.1, "#e8542f"], [0.2, 5.6, "#38b8aa"], [3.6, 5, "#f3b23f"]] as const) {
    b.tube(x, 0.72, z, 0.55, 0.55, 0.05, WHITE, 20); b.tube(x, 0.36, z, 0.05, 0.05, 0.72, "#666", 8); b.tube(x, 0.02, z, 0.3, 0.32, 0.04, "#666", 14);
    b.tube(x, 1.5, z, 0.03, 0.03, 1.7, WHITE, 8);
    const g = new THREE.ConeGeometry(1.35, 0.5, 8);
    b.add(g, col, new THREE.Matrix4().setPosition(x, 2.5, z), "cloth");
    solid(36 - x, 12 - z, 1, 1);
  }
}

function farm(b: Builder, r: () => number) {
  b.place(64, 0);
  b.box(0, 0.02, 0, 30, 0.04, 30, "#a87a48");
  const greens = ["#4f9f43", "#6cb84f", "#3f8b4a"];
  for (let i = 0; i < 9; i++) {
    const z = -12.5 + i * 3.1;
    if (Math.abs(z) < 1.4) continue;
    b.box(1, 0.12, z, 25, 0.24, 1.3, i % 2 ? "#7b4f2d" : "#865833");
    for (let k = 0; k < 26; k++) {
      const x = -11 + k * 0.95 + r() * 0.2, kind = i % 4;
      if (z > 3 && z < 7 && x < -5) continue;
      if (kind === 0) { b.ball(x, 0.42, z, 0.32, greens[k % 3], "solid", 0.75); b.ball(x, 0.5, z, 0.2, "#a5d977", "solid", 0.8); }
      else if (kind === 1) { b.tube(x, 0.95, z, 0.03, 0.04, 1.5, "#4c8a3a", 5); b.tube(x, 1.75, z + 0.05, 0.26, 0.26, 0.05, "#ffc928", 12, "solid", [1.2, 0, 0]); b.tube(x, 1.75, z + 0.09, 0.13, 0.13, 0.05, "#6b3f1e", 10, "solid", [1.2, 0, 0]); b.ball(x + 0.14, 0.9, z, 0.14, greens[k % 3], "solid", 0.4); }
      else if (kind === 2) { b.ball(x, 0.6, z, 0.3, greens[(k + 1) % 3]); for (let q = 0; q < 3; q++) b.ball(x + Math.cos(q * 2.1 + k) * 0.26, 0.5 + q * 0.14, z + 0.2 + Math.sin(q * 2.1) * 0.08, 0.075, "#e8402c"); }
      else { b.ball(x, 0.34, z, 0.26, greens[k % 3], "solid", 0.7); if (k % 3 === 0) b.ball(x + 0.3, 0.34, z + 0.2, 0.24, "#f08a24", "solid", 0.8); }
    }
  }
  b.box(11, 1.5, -11, 5, 3, 4.5, "#c94a3a", "solid", [0, 0, 0], 0.15); b.roof(11, 3, -11, 5.8, 5.4, 1.7, "#5d6d7e"); b.box(8.47, 1.1, -11, 0.06, 2.2, 1.7, WHITE);
  solid(75, -11, 5.2, 4.8);
  b.tube(-11, 0.45, 0, 0.75, 0.8, 0.9, "#a99c8a", 18); b.tube(-11, 0.93, 0, 0.55, 0.55, 0.04, "#3d8fb5", 18);
  for (const k of [-1, 1]) b.box(-11, 1.3, k * 0.75, 0.12, 1.9, 0.12, WOOD);
  b.roof(-11, 2.2, 0, 1.9, 2.2, 0.55, "#c8452f");
  solid(53, 0, 1.9, 1.9);
  // A scarecrow in a borrowed shirt.
  b.box(4, 1.1, 3, 0.09, 2.2, 0.09, DARK); b.box(4, 1.45, 3, 1.7, 0.08, 0.08, DARK); b.box(4, 1.3, 3, 0.62, 0.8, 0.3, "#4d9de0"); b.box(4, 1.45, 3, 1.4, 0.24, 0.22, "#4d9de0"); b.ball(4, 1.98, 3, 0.22, "#f1d6a0"); b.tube(4, 2.14, 3, 0.38, 0.38, 0.04, "#d8a441", 14); b.tube(4, 2.26, 3, 0.16, 0.2, 0.24, "#d8a441", 12);
}

function streetThings(b: Builder) {
  b.place(0, 0);
  const lampAt = (x: number, z: number) => { b.tube(x, 1.7, z, 0.05, 0.08, 3.4, "#33506b", 8); b.tube(x, 0.12, z, 0.14, 0.18, 0.24, "#33506b", 10); b.box(x, 3.55, z, 0.34, 0.42, 0.34, "#ffd98a", "glow"); b.tube(x, 3.85, z, 0.06, 0.32, 0.2, "#33506b", 4, "solid", [0, 0.78, 0]); };
  for (const x of [-47, -28, -8, 11, 31, 46]) lampAt(x, 3.9);
  for (const x of [-40, -20, -3, 19, 40]) lampAt(x, -3.9);
  const fence = (x0: number, z0: number, x1: number, z1: number, col = WHITE) => {
    const len = Math.hypot(x1 - x0, z1 - z0), n = Math.round(len / 0.34), t = Math.atan2(-(z1 - z0), x1 - x0);
    for (let i = 0; i <= n; i++) { const k = i / n; b.box(x0 + (x1 - x0) * k, 0.42, z0 + (z1 - z0) * k, 0.12, 0.84, 0.05, col, "solid", [0, t, 0]); }
    for (const y of [0.28, 0.62]) b.box((x0 + x1) / 2, y, (z0 + z1) / 2, len, 0.08, 0.04, col, "solid", [0, t, 0]);
  };
  fence(-43.5, -4.4, -39.2, -4.4); fence(-31, -4.4, -28.7, -4.4); fence(-43.5, -4.4, -43.5, -19);
  fence(-22, -5.2, -17.6, -5.2, "#ffe0a8"); fence(-14.4, -5.2, -10, -5.2, "#ffe0a8");
  fence(-1.8, -5.2, 2.4, -5.2, "#bfe3f2"); fence(5.6, -5.2, 10, -5.2, "#bfe3f2");
  fence(-38, 5.2, -33.6, 5.2, "#ffd0d6"); fence(-30.4, 5.2, -26.2, 5.2, "#ffd0d6");
  fence(-18, 5.2, -13.6, 5.2, "#d5efc9"); fence(-10.4, 5.2, -6, 5.2, "#d5efc9");
  fence(49, -15, 79, -15, "#d9a86a"); fence(49, 15, 79, 15, "#d9a86a"); fence(49, -15, 49, -2.4, "#d9a86a"); fence(49, 2.4, 49, 15, "#d9a86a");
  // The green: goals, benches, and a line of washing next door.
  for (const x of [-32.5, -11.5]) { for (const k of [-1.6, 1.6]) b.box(x, 1, 32 + k, 0.1, 2, 0.1, WHITE); b.box(x, 2, 32, 0.1, 0.1, 3.3, WHITE); }
  const bench = (x: number, z: number, t: number) => { b.place(x, z, t); b.box(0, 0.45, 0, 1.8, 0.07, 0.46, WOOD); b.box(0, 0.85, -0.24, 1.8, 0.3, 0.05, WOOD); for (const k of [-0.75, 0.75]) b.box(k, 0.24, 0, 0.08, 0.45, 0.42, "#33506b"); b.place(0, 0); };
  bench(-31, 24, 0); bench(-13, 24, 0); bench(-54, -5, -1.57); bench(-5.5, -3.9, 0); bench(22.5, 3.9, Math.PI);
  for (const k of [0, 6]) b.tube(-6 + k, 1.1, 22, 0.05, 0.05, 2.2, WHITE, 8);
  b.box(-3, 2.1, 22, 6, 0.015, 0.015, "#eee");
  ["#e8542f", "#fff8ea", "#4d9de0", "#f3b23f", "#f2788f", "#7bb662"].forEach((c, i) => b.box(-5.4 + i * 0.95, 1.65, 22, 0.72, 0.85 - (i % 2) * 0.2, 0.02, c, "cloth", [0.06 * (i % 3 - 1), 0, 0]));
  // Strings of flags and lights over the market street.
  const flags = ["#e8542f", "#f3b23f", "#2f9c95", "#f2788f", "#4d9de0"];
  for (const [x0, z0, x1, z1] of [[3, -5, 11, 9.3], [11, 9.3, 19, -5], [19, -5, 27, 9.3], [31, -3.9, 33, 8]] as const) for (let i = 0; i <= 26; i++) {
    const k = i / 26, y = 4.6 - Math.sin(k * Math.PI) * 0.9, x = x0 + (x1 - x0) * k, z = z0 + (z1 - z0) * k;
    if (i % 2) b.ball(x, y - 0.06, z, 0.055, "#ffe2a0", "glow");
    else { const g = new THREE.ConeGeometry(0.17, 0.32, 3); b.add(g, flags[(i / 2) % 5], new THREE.Matrix4().makeRotationX(Math.PI).setPosition(x, y - 0.16, z), "cloth"); }
  }
  for (const [x, z] of [[3, -5], [11, 9.3], [19, -5], [27, 9.3]] as const) b.tube(x, 2.3, z, 0.05, 0.07, 4.6, WHITE, 8);
  // Jetty and quiet stones on the hill.
  b.place(-58, 0); for (let i = 0; i < 13; i++) b.box(3.4 - i * 0.42, 0.24, 0, 0.38, 0.07, 1.8, i % 2 ? "#b98550" : "#a9773f"); for (const x of [-1.6, 1, 3]) for (const k of [-0.85, 0.85]) b.tube(x, -0.2, k, 0.08, 0.08, 1.4, DARK, 8);
  b.place(44, -26); for (let i = 0; i < 9; i++) { const x = -5 + (i % 5) * 2.4, z = -2 + Math.floor(i / 5) * 3.6; b.box(x, 0.42, z, 0.62, 0.84, 0.16, "#cfc8bd"); b.tube(x, 0.84, z, 0.31, 0.31, 0.16, "#cfc8bd", 16, "solid", [Math.PI / 2, 0, 0]); b.ball(x + 0.1, 0.1, z + 0.4, 0.13, i % 2 ? "#f2788f" : "#ffd23f"); }
  b.place(0, 0);
}

function leaves(r: () => number, top: string, low: string, kind: number, fine: number) {
  const b = new Builder();
  const h = kind === 2 ? 1.5 : 2.3;
  b.tube(0, h / 2, 0, 0.14, 0.26, h, "#7a5234", 7);
  const geo = new THREE.IcosahedronGeometry(1, fine);
  const p = geo.attributes.position;
  for (let i = 0; i < p.count; i++) { const k = 1 + 0.16 * Math.sin(p.getX(i) * 7) * Math.cos(p.getY(i) * 6 + p.getZ(i) * 5); p.setXYZ(i, p.getX(i) * k, p.getY(i) * k, p.getZ(i) * k); }
  { const q = geo.attributes.position, nn = geo.attributes.normal, t = new THREE.Vector3(); for (let i = 0; i < q.count; i++) { t.fromBufferAttribute(q as THREE.BufferAttribute, i).normalize(); nn.setXYZ(i, t.x, t.y, t.z); } }
  const n = kind === 1 ? 4 : 7;
  for (let i = 0; i < n; i++) {
    const a = i * 2.4, out = kind === 1 ? 0.1 : i === 0 ? 0 : 0.95 + r() * 0.35;
    const y = kind === 1 ? 1.7 + i * 1.0 : 3.1 + (i === 0 ? 1.1 : r() * 0.9), s = kind === 1 ? 1.35 - i * 0.28 : 1.05 + r() * 0.4;
    const col = new THREE.Color(low).lerp(new THREE.Color(top), i === 0 ? 1 : r());
    b.add(geo, col, new THREE.Matrix4().makeScale(s, s * (kind === 1 ? 1.05 : 0.86), s).setPosition(Math.cos(a) * out, y, Math.sin(a) * out), "solid", 0.42);
  }
  return b;
}

export type Town = { group: THREE.Group; glow: THREE.MeshStandardMaterial; lights: THREE.PointLight[]; wind: { value: number } };

export function buildTown(low: boolean): Town {
  const r = random(7), group = new THREE.Group(), wind = { value: 0 };
  SOLIDS.length = 0;
  const plaster = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.86 });
  // A little unevenness everywhere, so walls and wood do not look like plastic.
  plaster.onBeforeCompile = (s) => {
    s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vAt;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvAt = position;");
    s.fragmentShader = s.fragmentShader.replace("#include <common>", `#include <common>
      varying vec3 vAt;
      float hh(vec3 p){ return fract(sin(dot(p, vec3(127.1,311.7,74.7))) * 43758.5453); }
      float nn(vec3 p){ vec3 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
        return mix(mix(mix(hh(i),hh(i+vec3(1,0,0)),f.x),mix(hh(i+vec3(0,1,0)),hh(i+vec3(1,1,0)),f.x),f.y),mix(mix(hh(i+vec3(0,0,1)),hh(i+vec3(1,0,1)),f.x),mix(hh(i+vec3(0,1,1)),hh(i+vec3(1,1,1)),f.x),f.y),f.z); }`)
      .replace("#include <color_fragment>", "#include <color_fragment>\n float wear = nn(vAt * 1.3) * .5 + nn(vAt * 6.) * .3 + nn(vAt * 24.) * .2; diffuseColor.rgb *= .87 + .24 * wear;");
  };
  const glow = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.25, metalness: 0.1, emissive: "#ffb347", emissiveIntensity: 0 });
  glow.onBeforeCompile = (s) => { s.fragmentShader = s.fragmentShader.replace("#include <color_fragment>", "#include <color_fragment>\n float lit = clamp(emissive.r * 1.2, 0., 1.); diffuseColor.rgb = mix(vec3(.24,.42,.55), diffuseColor.rgb, lit);"); };
  const cloth = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, side: THREE.DoubleSide });
  const mats = { solid: plaster, glow, cloth };

  const b = new Builder();
  home(b);
  const rows: House[] = [
    { x: -16, z: -14, w: 10, d: 9, turn: 0, wall: "#f28f79", roof: "#3f5f8f", trim: "#fff1d9", door: "#2f8f8a", flower: "#ffd23f", style: 1 },
    { x: 4, z: -14, w: 10, d: 9, turn: 0, wall: "#7cc4e8", roof: "#d9693a", trim: "#f9f5e8", door: "#e8542f", flower: "#ff9f1c", style: 2 },
    { x: -32, z: 14, w: 10, d: 9, turn: Math.PI, wall: "#b7dc9a", roof: "#7a3d5d", trim: "#fff6df", door: "#f3b23f", flower: "#ff6f8f", style: 2 },
    { x: -12, z: 14, w: 10, d: 9, turn: Math.PI, wall: "#f4a6bd", roof: "#3f7d6f", trim: "#fff6df", door: "#4d6fd0", flower: "#fff2a8", style: 1 },
  ];
  rows.forEach((h) => { house(b, h); solid(h.x, h.z, h.w + 0.4, h.d + 0.4); });
  solid(-36, -14, 12.4, 10); solid(-41.4, -7.45, 0.9, 3.1); solid(26, -14, 14.4, 10.3); solid(36, 12.4, 7.2, 5.4); solid(-34, -7.5, 1.8, 0.7);
  market(b); clinic(b); cafe(b); farm(b, r); streetThings(b);
  group.add(b.meshes(mats));

  // Ground
  const ground = new THREE.PlaneGeometry(420, 340, low ? 130 : 210, low ? 100 : 170).rotateX(-Math.PI / 2);
  const p = ground.attributes.position, col = new Float32Array(p.count * 3);
  const g1 = new THREE.Color("#7fc24a"), g2 = new THREE.Color("#5aa83f"), g3 = new THREE.Color("#a9d65c"), sand = new THREE.Color("#e4cf95"), k = new THREE.Color();
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), z = p.getZ(i), y = groundY(x, z);
    const onPorch = y > 0 && y <= 0.31 && Math.hypot(x + 36, z + 7) < 9;
    p.setY(i, onPorch ? -0.05 : y - 0.02);
    const n = 0.5 + 0.5 * Math.sin(x * 0.17 + Math.sin(z * 0.13) * 2) * Math.cos(z * 0.19);
    k.copy(g2).lerp(n > 0.5 ? g3 : g1, Math.abs(n - 0.5) * 1.6);
    const pond = Math.hypot(x + 64, z);
    if (pond < 11.5) k.lerp(sand, THREE.MathUtils.smoothstep(11.5 - pond, 0, 2));
    if (Math.abs(x + 22) < 11 && Math.abs(z - 32) < 9 && Math.floor((x + 100) / 2.6) % 2) k.lerp(g3, 0.35);
    col.set([k.r, k.g, k.b], i * 3);
  }
  ground.setAttribute("color", new THREE.BufferAttribute(col, 3));
  ground.computeVertexNormals();
  const land = new THREE.Mesh(ground, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1 }));
  land.receiveShadow = true;
  group.add(land);

  // Roads with soft, uneven edges
  const road = (pts: [number, number][], w: number, colour: string, y: number) => {
    const s = new THREE.Shape(), left: [number, number][] = [], right: [number, number][] = [];
    const curve = new THREE.CatmullRomCurve3(pts.map(([x, z]) => new THREE.Vector3(x, 0, z)));
    const len = curve.getLength(), n = Math.ceil(len / 0.8);
    for (let i = 0; i <= n; i++) { const a = curve.getPointAt(i / n), t = curve.getTangentAt(i / n), e = w / 2 + Math.sin(i * 1.7) * 0.09 + Math.sin(i * 0.6) * 0.12; left.push([a.x - t.z * e, a.z + t.x * e]); right.push([a.x + t.z * e, a.z - t.x * e]); }
    [...left, ...right.reverse()].forEach(([x, z], i) => (i ? s.lineTo(x, -z) : s.moveTo(x, -z)));
    const m = new THREE.Mesh(new THREE.ShapeGeometry(s).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ color: colour, roughness: 1, polygonOffset: true, polygonOffsetFactor: -y * 100, polygonOffsetUnits: -y * 100 }));
    m.position.y = y; m.receiveShadow = true;
    group.add(m);
  };
  road([[-53, 0.4], [-36, 0], [-10, 0.3], [20, -0.2], [49, 0]], 6.6, "#d9bd8b", 0.012);
  road([[-53, 0.4], [-36, 0], [-10, 0.3], [20, -0.2], [49, 0]], 5.4, "#ecd6a8", 0.02);
  for (const q of [[[-37.5, -2], [-37.5, -4.9]], [[-16, -2], [-16, -8]], [[4, -2], [4, -8]], [[26, -2], [26, -8]], [[-32, 2], [-32, 8]], [[-12, 2], [-12, 8]], [[14, 2], [14, 9.5]], [[36, 2], [36, 8.5]], [[-22, 2], [-22.4, 12], [-22, 23]], [[44, -2], [44.5, -10], [44, -20]]] as [number, number][][]) road(q, 1.9, "#e6cd9c", 0.03);

  // Pond
  const water = new THREE.Mesh(new THREE.CircleGeometry(9.7, 48).rotateX(-Math.PI / 2), new THREE.MeshStandardMaterial({ color: "#3fb3d6", roughness: 0.08, metalness: 0.15, transparent: true, opacity: 0.86 }));
  water.material.onBeforeCompile = (s) => {
    s.uniforms.wind = wind;
    s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nvarying vec2 vW;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvW = position.xz;");
    s.fragmentShader = s.fragmentShader.replace("#include <common>", "#include <common>\nvarying vec2 vW; uniform float wind;")
      .replace("#include <normal_fragment_maps>", "#include <normal_fragment_maps>\n vec2 w = vec2(sin(vW.x*2.1+wind*1.3)+sin(vW.y*3.3-wind), cos(vW.y*2.4+wind*1.1)+sin((vW.x+vW.y)*2.9+wind*1.7)) * .045; normal = normalize(normal + vec3(w.x, w.y, 0.));");
  };
  water.position.set(-64, -0.16, 0);
  group.add(water);

  // Trees, bushes, grass, flowers
  const swayMat = (amount: number, flat = false) => {
    const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.9, side: THREE.DoubleSide });
    m.customProgramCacheKey = () => `sway${amount}${flat}`;
    m.onBeforeCompile = (s) => { if (flat) s.fragmentShader = s.fragmentShader.replace("#include <normal_fragment_begin>", "#include <normal_fragment_begin>\n normal = normalize(vNormal);"); s.uniforms.wind = wind; s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nuniform float wind;").replace("#include <begin_vertex>", `#include <begin_vertex>
      #ifdef USE_INSTANCING
      vec3 root = instanceMatrix[3].xyz; float bend = position.y * ${amount.toFixed(3)};
      transformed.x += sin(wind * 1.6 + root.x * .5 + position.y) * bend; transformed.z += cos(wind * 1.2 + root.z * .6) * bend * .6;
      #endif`); };
    return m;
  };
  const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), up = new THREE.Vector3(0, 1, 0), tint = new THREE.Color();
  const free = (x: number, z: number, gap: number) => Math.abs(z) > 4.4 && Math.hypot(x + 64, z) > 11 && !(x > 47 && x < 81 && Math.abs(z) < 17) && !(x > -1 && x < 29 && z > 3 && z < 25) && !(Math.abs(x + 22) < 13 && z > 3 && z < 44) && !(x > 30 && x < 42 && z > 0 && z < 17) && !(Math.abs(x - 44) < 9 && z < 0 && z > -34) && !SOLIDS.some((s) => Math.abs(x - s.x) < s.hx + gap && Math.abs(z - s.z) < s.hz + gap) && !(x > -44 && x < -28 && z > -10 && z < 0) && !(z < 0 && z > -9.6 && x > -46 && x < 34);
  const kinds: [string, string, number][] = [["#8fd14f", "#3f8f3a", 0], ["#5fb562", "#2f7a4a", 1], ["#ffb3c9", "#ef6f96", 2], ["#ffcf4a", "#ef8f2f", 0]];
  const spots: [number, number, number, number][] = [];
  for (const [x, z, t, s] of [[-45.5, -11, 0, 1.25], [-25.5, -13, 2, 1.15], [-6, -15, 0, 1.2], [12.5, -14, 3, 1.1], [-41, 13, 1, 1.2], [-3.5, 12.5, 2, 1.1], [45, 9.5, 0, 1.2], [-35.5, 27, 0, 1.6], [-8, 28, 3, 1.35], [-50, 8, 2, 1.2], [-52, -10, 0, 1.4], [38, -10, 2, 1.1], [30.5, 22, 1, 1.4]] as [number, number, number, number][]) { spots.push([x, z, t, s]); solid(x, z, 0.7, 0.7); }
  for (let i = 0; i < 900 && spots.length < (low ? 150 : 250); i++) {
    const a = r() * 6.283, d = 34 + r() * 95, x = 2 + Math.cos(a) * d * 1.35, z = Math.sin(a) * d;
    if (free(x, z, 3) && Math.abs(z) > 24) spots.push([x, z, r() < 0.08 ? 2 : r() < 0.09 ? 3 : r() < 0.45 ? 1 : 0, 1 + r() * 0.9]);
  }
  kinds.forEach(([top, lowc, kind], t) => {
    const near = leaves(random(t + 3), top, lowc, kind, 2).meshes({ solid: swayMat(0.012), glow, cloth }).children[0] as THREE.Mesh;
    const list = spots.filter((s) => s[2] === t);
    const inst = new THREE.InstancedMesh(near.geometry, near.material, list.length);
    list.forEach(([x, z, , s], i) => { m4.compose(new THREE.Vector3(x, groundY(x, z) - 0.05, z), q.setFromAxisAngle(up, i * 2.1), new THREE.Vector3(s, s * (0.9 + (i % 4) * 0.08), s)); inst.setMatrixAt(i, m4); inst.setColorAt(i, tint.setHSL(0, 0, 0.86 + (i % 5) * 0.045)); });
    inst.castShadow = true; inst.receiveShadow = true; inst.frustumCulled = false;
    group.add(inst);
  });
  const tuft = new THREE.BufferGeometry(), tp: number[] = [], tn: number[] = [], tc: number[] = [];
  for (let i = 0; i < 5; i++) { const a = i * 1.256, cx = Math.cos(a) * 0.05, cz = Math.sin(a) * 0.05, w = 0.016, h = 0.1 + (i % 3) * 0.035, l = 0.06; const dx = Math.cos(a + 1.57) * w, dz = Math.sin(a + 1.57) * w; tp.push(cx - dx, 0, cz - dz, cx + dx, 0, cz + dz, cx + Math.cos(a) * l, h, cz + Math.sin(a) * l); for (let j = 0; j < 3; j++) { tn.push(0, 1, 0); tc.push(...(j < 2 ? [0.17, 0.42, 0.07] : [0.36, 0.66, 0.12])); } }
  tuft.setAttribute("position", new THREE.Float32BufferAttribute(tp, 3)); tuft.setAttribute("normal", new THREE.Float32BufferAttribute(tn, 3)); tuft.setAttribute("color", new THREE.Float32BufferAttribute(tc, 3));
  const flower = new Builder(); flower.tube(0, 0.14, 0, 0.008, 0.012, 0.28, "#4c9a3a", 4); for (let i = 0; i < 5; i++) flower.ball(Math.cos(i * 1.257) * 0.05, 0.3, Math.sin(i * 1.257) * 0.05, 0.034, "#ffffff", "solid", 0.6); flower.ball(0, 0.315, 0, 0.03, "#ffc928");
  const fg = (flower.meshes({ solid: plaster, glow, cloth }).children[0] as THREE.Mesh).geometry;
  const scatter = (geo: THREE.BufferGeometry, n: number, amount: number, colours: string[], s0: number, s1: number) => {
    const inst = new THREE.InstancedMesh(geo, swayMat(amount, amount > 0.3), n);
    let i = 0;
    for (let t = 0; t < n * 12 && i < n; t++) {
      const x = -58 + r() * 108, z = -30 + r() * 74;
      const clump = Math.sin(x * 0.9) * Math.cos(z * 0.8) + Math.sin(x * 0.31 + z * 0.4);
      if ((colours.length > 1 && clump < 0.35) || Math.abs(z) < 3.6 || Math.hypot(x + 64, z) < 9.8 || (x > 1 && x < 27 && z > 8 && z < 24) || (x > -42.4 && x < -29.6 && z > -19 && z < -4.7) || SOLIDS.some((s) => Math.abs(x - s.x) < s.hx + 0.2 && Math.abs(z - s.z) < s.hz + 0.2)) continue;
      const s = s0 + r() * (s1 - s0);
      m4.compose(new THREE.Vector3(x, groundY(x, z) - 0.02, z), q.setFromAxisAngle(up, r() * 6.3), new THREE.Vector3(s, s, s));
      inst.setMatrixAt(i, m4); inst.setColorAt(i++, tint.set(colours[Math.floor(r() * colours.length)]));
    }
    inst.count = i; inst.receiveShadow = true; inst.frustumCulled = false;
    group.add(inst);
  };
  scatter(tuft, low ? 9000 : 30000, 0.35, ["#ffffff"], 0.8, 1.7);
  scatter(fg, low ? 500 : 1300, 0.12, ["#ff7a9c", "#ffd23f", "#ffffff", "#b48cf2", "#ff8f4a", "#6fb7ff"], 0.8, 1.5);

  // Far hills in paler and paler layers
  [["#6fae7a", 150, 15], ["#7fb8b4", 195, 27], ["#9cc7dc", 240, 40]].forEach(([c, d, h], layer) => {
    const g = new THREE.CylinderGeometry(d as number, d as number, 1, 90, 1, true), a = g.attributes.position;
    for (let i = 0; i < a.count; i++) { const t = Math.atan2(a.getZ(i), a.getX(i)); a.setY(i, a.getY(i) > 0 ? (h as number) * (0.62 + 0.24 * Math.sin(t * 5 + layer * 2) + 0.16 * Math.sin(t * 13 + layer) + 0.07 * Math.sin(t * 29)) : -8); }
    const m = new THREE.Mesh(g, new THREE.MeshLambertMaterial({ color: c as string, side: THREE.DoubleSide, emissive: c as string, emissiveIntensity: 0.12 }));
    group.add(m);
  });

  const lights = ([[-37, 2.7, -6.6, 16], [14, 3.2, 9.8, 22], [36, 2.8, 7.6, 16], [-28, 3.4, 3, 12]] as const).map(([x, y, z, k]) => { const l = new THREE.PointLight("#ffb65c", 0, k, 1.6); l.position.set(x, y, z); l.userData.k = k; group.add(l); return l; });
  return { group, glow, lights, wind };
}
