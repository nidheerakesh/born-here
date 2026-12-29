import * as THREE from "three";
import { GLTFLoader, type GLTF } from "three/examples/jsm/loaders/GLTFLoader.js";
import { MeshoptDecoder } from "three/examples/jsm/libs/meshopt_decoder.module.js";
import type { Tex } from "./people";

/** Gives back a function that fetches one model by name. */
export async function opener(base: string, onBytes: (got: number) => void) {
  let got = 0;
  const loader = new GLTFLoader();
  // Some hosts forbid WebAssembly. The plain script decoder is slower and gives the same result.
  const decoder = await MeshoptDecoder.ready.then(() => MeshoptDecoder, async () => (await import("../../node_modules/meshoptimizer/meshopt_decoder_reference.js")).MeshoptDecoder);
  loader.setMeshoptDecoder(decoder as unknown as typeof MeshoptDecoder);
  return async (n: string): Promise<GLTF> => {
    const res = await fetch(`${base}/${n}.glb`);
    if (!res.ok) throw new Error(`${n}: ${res.status}`);
    let buf = await res.arrayBuffer();
    // Packed for hosts that only serve text: a quoted base64 string.
    if (new Uint8Array(buf, 0, 1)[0] === 34) buf = Uint8Array.from(atob(JSON.parse(new TextDecoder().decode(buf))), (c) => c.charCodeAt(0)).buffer;
    got += buf.byteLength; onBytes(got);
    return loader.parseAsync(buf, "");
  };
}

export async function textures(base: string): Promise<Tex> {
  const texs = new THREE.TextureLoader();
  const tex = async (n: string, srgb = false) => { const t = await texs.loadAsync(`${base}/${n}.webp`); t.flipY = false; t.anisotropy = 4; if (srgb) t.colorSpace = THREE.SRGBColorSpace; return t; };
  const [detail, brows, hair, eyes] = await Promise.all([tex("skin_detail"), tex("skin_hair"), tex("hair"), tex("eyes", true)]);
  return { detail, brows, hair, eyes };
}
