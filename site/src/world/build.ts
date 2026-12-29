import * as THREE from "three";

/** Collects coloured shapes and turns them into a few big meshes, so the town draws fast. */
type Bucket = { pos: number[]; nor: number[]; col: number[]; idx: number[] };
export type Mat = "solid" | "glow" | "cloth";

const c = new THREE.Color();
const v = new THREE.Vector3();
const n3 = new THREE.Matrix3();

export class Builder {
  private buckets: Record<string, Bucket> = {};
  private at = new THREE.Matrix4();

  /** Everything added next is placed relative to this spot. */
  place(x: number, z: number, turn = 0, y = 0) {
    this.at.makeRotationY(turn).setPosition(x, y, z);
    return this;
  }

  add(g: THREE.BufferGeometry, colour: THREE.ColorRepresentation, m: THREE.Matrix4, mat: Mat = "solid", shade = 0) {
    const b = (this.buckets[mat] ??= { pos: [], nor: [], col: [], idx: [] });
    const full = new THREE.Matrix4().multiplyMatrices(this.at, m);
    n3.getNormalMatrix(full);
    const p = g.attributes.position, n = g.attributes.normal, start = b.pos.length / 3;
    c.set(colour);
    g.computeBoundingBox();
    const lo = g.boundingBox!.min.y, h = Math.max(g.boundingBox!.max.y - lo, 1e-4);
    for (let i = 0; i < p.count; i++) {
      const k = 1 - shade * (1 - (p.getY(i) - lo) / h);
      v.fromBufferAttribute(p as THREE.BufferAttribute, i).applyMatrix4(full);
      b.pos.push(v.x, v.y, v.z);
      v.fromBufferAttribute(n as THREE.BufferAttribute, i).applyMatrix3(n3).normalize();
      b.nor.push(v.x, v.y, v.z);
      b.col.push(c.r * k, c.g * k, c.b * k);
    }
    if (g.index) for (let i = 0; i < g.index.count; i++) b.idx.push(start + g.index.getX(i));
    else for (let i = 0; i < p.count; i++) b.idx.push(start + i);
    return this;
  }

  box(x: number, y: number, z: number, w: number, h: number, d: number, colour: THREE.ColorRepresentation, mat: Mat = "solid", rot: [number, number, number] = [0, 0, 0], shade = 0) {
    const m = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(...rot)).setPosition(x, y, z);
    return this.add(new THREE.BoxGeometry(w, h, d), colour, m, mat, shade);
  }

  tube(x: number, y: number, z: number, top: number, bottom: number, h: number, colour: THREE.ColorRepresentation, sides = 14, mat: Mat = "solid", rot: [number, number, number] = [0, 0, 0]) {
    const m = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(...rot)).setPosition(x, y, z);
    return this.add(new THREE.CylinderGeometry(top, bottom, h, sides), colour, m, mat);
  }

  ball(x: number, y: number, z: number, r: number, colour: THREE.ColorRepresentation, mat: Mat = "solid", squash = 1) {
    const m = new THREE.Matrix4().makeScale(1, squash, 1).setPosition(x, y, z);
    return this.add(new THREE.SphereGeometry(r, 14, 10), colour, m, mat);
  }

  /** A pitched roof with tile rows. The ridge runs along x. */
  roof(x: number, y: number, z: number, w: number, d: number, rise: number, colour: THREE.ColorRepresentation) {
    const len = Math.hypot(d / 2, rise), tilt = Math.atan2(rise, d / 2), rows = Math.round(len / 0.34);
    const a = new THREE.Color(colour), dark = a.clone().multiplyScalar(0.82), light = a.clone().lerp(new THREE.Color("#fff"), 0.07);
    for (const side of [1, -1]) for (let r = 0; r < rows; r++) {
      const t = (r + 0.5) / rows;
      const row = [a, light, dark, a, light][(r * 7 + (side > 0 ? 2 : 0)) % 5];
      this.box(x, y + rise * (1 - t) + 0.02, z + side * (d / 2) * t, w, 0.07, len / rows + 0.05, row, "solid", [side * (tilt + 0.09), 0, 0]);
    }
    this.box(x, y + rise + 0.05, z, w + 0.1, 0.14, 0.3, dark);
    return this;
  }

  /** The triangle of wall under a pitched roof. */
  gable(x: number, y: number, z: number, d: number, rise: number, thick: number, colour: THREE.ColorRepresentation) {
    const s = new THREE.Shape([new THREE.Vector2(-d / 2, 0), new THREE.Vector2(d / 2, 0), new THREE.Vector2(0, rise)]);
    const g = new THREE.ExtrudeGeometry(s, { depth: thick, bevelEnabled: false });
    return this.add(g, colour, new THREE.Matrix4().makeRotationY(Math.PI / 2).setPosition(x - thick / 2, y, z));
  }

  /** An awning of coloured stripes, sloping down towards +z. */
  awning(x: number, y: number, z: number, w: number, d: number, drop: number, a: string, b: string) {
    const count = Math.round(w / 0.42), s = w / count, tilt = Math.atan2(drop, d);
    for (let i = 0; i < count; i++) {
      const at = x - w / 2 + s * (i + 0.5), col = i % 2 ? a : b;
      this.box(at, y - drop / 2, z + d / 2, s, 0.035, Math.hypot(d, drop), col, "cloth", [tilt, 0, 0]);
      this.box(at, y - drop - 0.1, z + d, s, 0.24, 0.03, col, "cloth");
    }
    return this;
  }

  meshes(mats: Record<Mat, THREE.Material>) {
    const g = new THREE.Group();
    for (const [k, b] of Object.entries(this.buckets)) {
      const geo = new THREE.BufferGeometry();
      geo.setAttribute("position", new THREE.Float32BufferAttribute(b.pos, 3));
      geo.setAttribute("normal", new THREE.Float32BufferAttribute(b.nor, 3));
      geo.setAttribute("color", new THREE.Float32BufferAttribute(b.col, 3));
      geo.setIndex(b.idx);
      const m = new THREE.Mesh(geo, mats[k as Mat]);
      m.castShadow = k !== "glow";
      m.receiveShadow = true;
      g.add(m);
    }
    return g;
  }
}

/** Same numbers every time, so the town looks the same on every visit. */
export function random(seed: number) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
