import * as THREE from "three";

/** Starts 3D, asking for less each time the browser says no. */
export function makeRenderer(canvas: HTMLCanvasElement, more: THREE.WebGLRendererParameters = {}) {
  const tries: THREE.WebGLRendererParameters[] = [{ antialias: true, powerPreference: "high-performance" }, { antialias: false, powerPreference: "default" }, { antialias: false, powerPreference: "low-power", precision: "mediump" }];
  let why: unknown;
  for (const t of tries) { try { return new THREE.WebGLRenderer({ canvas, ...t, ...more }); } catch (e) { why = e; } }
  throw why;
}

/** Whether this browser can draw 3D at all. */
export function has3d() {
  try { const gl = document.createElement("canvas").getContext("webgl2"); gl?.getExtension("WEBGL_lose_context")?.loseContext(); return !!gl; } catch { return false; }
}
