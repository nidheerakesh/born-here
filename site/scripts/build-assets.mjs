// Makes the light models this page loads from the game's own ones.
// node scripts/build-assets.mjs <people export folder> <town export folder>
import { NodeIO } from "@gltf-transform/core";
import { ALL_EXTENSIONS } from "@gltf-transform/extensions";
import { dedup, prune, weld, simplify, quantize, resample, meshopt, mergeDocuments } from "@gltf-transform/functions";
import { MeshoptEncoder, MeshoptDecoder, MeshoptSimplifier } from "meshoptimizer";
import sharp from "sharp";
import fs from "node:fs";

// Materials that look alike must stay apart: the page dresses people by material name.
const apart = (doc) => doc.getRoot().listMaterials().forEach((m, i) => m.setExtras({ n: i }));
const SAME = { propertyTypes: ["Accessor", "Mesh", "Texture", "Skin"] };

const [people, town] = process.argv.slice(2);
const out = "public/3d";
await MeshoptEncoder.ready;
await MeshoptSimplifier.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ "meshopt.encoder": MeshoptEncoder, "meshopt.decoder": MeshoptDecoder });

// Who is in the town, and what they wear. Colours are chosen in src/world/people.ts.
const CAST = {
  you: ["woman", ["hair_bun", "top_tshirt", "low_jeans", "shoe_trainer"]],
  rosa: ["old_woman", ["hair_bun", "whole_dress", "shoe_sandal"]],
  omar: ["man_broad", ["hair_short", "top_shirt", "low_trousers", "shoe_shoe", "extra_apron"]],
  kofi: ["man", ["hair_crop", "top_tshirt", "low_shorts", "shoe_boot"]],
  yuki: ["old_woman", ["hair_bob", "top_cardigan", "low_trousers", "shoe_trainer"]],
  lena: ["woman_broad", ["hair_long", "whole_shirtdress", "shoe_sandal"]],
  sam: ["old_man", ["hair_swept", "top_jumper", "low_trousers", "shoe_shoe"]],
  mia: ["girl", ["hair_plait", "whole_dress", "shoe_trainer"]],
  leo: ["boy", ["hair_curls", "top_tshirt", "low_shorts", "shoe_trainer"]],
};
const CLIPS = ["idle", "idle_shift", "walk", "run", "walk_happy", "walk_old", "walk_carry", "carry", "cough", "sit", "stir", "chop", "feed", "eat", "wave", "talk_hands", "talk_calm", "laugh", "hug", "hug_back", "work_farm", "work_shop", "sleep"];
const KEEP = ["blink", "smile", "sad", "open"];

let total = 0;
async function save(doc, name) {
  await io.write(`${out}/${name}.glb`, doc);
  const kb = fs.statSync(`${out}/${name}.glb`).size / 1024;
  total += kb;
  console.log(name.padEnd(8), kb.toFixed(0), "KB");
}

for (const [name, [body, wear]] of Object.entries(CAST)) {
  const doc = await io.read(`${people}/${body}.glb`);
  const root = doc.getRoot();
  const have = root.listNodes().filter((n) => n.getMesh()).map((n) => n.getName());
  const keep = new Set(["face", "eyes", "hands"]);
  for (const w of wear) {
    let id = w;
    if (!have.includes(id)) {
      id = have.find((h) => h.startsWith(w.split("_")[0] + "_") && !h.endsWith("_skin"));
      console.log(`  ${body} has no ${w}, using ${id}`);
    }
    keep.add(id).add(id + "_skin");
  }
  for (const n of root.listNodes()) if (n.getMesh() && !keep.has(n.getMesh().getName())) n.dispose();
  for (const m of root.listMeshes()) {
    if (!keep.has(m.getName())) { m.dispose(); continue; }
    const names = m.getExtras().targetNames ?? [];
    for (const p of m.listPrimitives()) p.listTargets().forEach((t, i) => { if (!KEEP.includes(names[i])) { p.removeTarget(t); t.dispose(); } });
    const left = names.filter((x) => KEEP.includes(x));
    m.setExtras(left.length ? { targetNames: left } : {});
    m.setWeights(left.map(() => 0));
    if (m.getName().startsWith("hair")) for (const p of m.listPrimitives()) p.listTargets().forEach((t) => { p.removeTarget(t); t.dispose(); });
  }
  apart(doc);
  await doc.transform(prune({ keepAttributes: true, keepLeaves: true }), weld(), simplify({ simplifier: MeshoptSimplifier, ratio: 0.42, error: 0.0012 }), dedup(SAME), prune({ keepAttributes: true, keepLeaves: true }), meshopt({ encoder: MeshoptEncoder, level: "medium" }));
  await save(doc, name);
}

{
  const doc = await io.read(`${people}/people_clips.glb`);
  for (const a of doc.getRoot().listAnimations()) if (!CLIPS.includes(a.getName())) {
    a.listChannels().forEach((c) => c.dispose()); a.listSamplers().forEach((s) => s.dispose()); a.dispose();
  }
  await doc.transform(resample({ tolerance: 2e-4 }), prune({ keepLeaves: true }), dedup(SAME), meshopt({ encoder: MeshoptEncoder, level: "high" }));
  await save(doc, "clips");
}

for (const [t, w] of [["skin_detail", 1024], ["skin_hair", 1024], ["hair", 512], ["eyes", 512]]) {
  const from = ["png", "jpg"].map((e) => `${people}/${t}.${e}`).find((f) => fs.existsSync(f));
  await sharp(from).resize(w).webp({ quality: 82 }).toFile(`${out}/${t}.webp`);
  total += fs.statSync(`${out}/${t}.webp`).size / 1024;
}

const PROPS = { props: ["pot", "pan", "bowl", "plate", "ladle", "spoon", "kettle", "basket", "guitar", "ball", "hoe", "cup", "crate", "stool", "fishing_rod", "bucket"], food: ["onion", "tomato", "potato", "egg", "banana", "fish", "bun", "garlic", "coconut", "chilli", "milk", "oil", "egg_white", "egg_yolk"] };
let all = null;
for (const [dir, list] of Object.entries(PROPS)) for (const p of list) {
  const f = `${town}/${dir}/${p}.glb`;
  if (!fs.existsSync(f)) { console.log("missing", p); continue; }
  const d = await io.read(f);
  const s = d.getRoot().listScenes()[0];
  const holder = d.createNode("prop_" + p);
  for (const c of s.listChildren()) holder.addChild(c);
  s.addChild(holder);
  if (!all) all = d; else mergeDocuments(all, d);
}
const root = all.getRoot();
const [first, ...rest] = root.listScenes();
for (const s of rest) { s.listChildren().forEach((c) => first.addChild(c)); s.dispose(); }
const buf = root.listBuffers()[0];
root.listAccessors().forEach((a) => a.setBuffer(buf));
root.listBuffers().forEach((b) => b !== buf && b.dispose());
for (const t of root.listTextures()) t.setImage(new Uint8Array(await sharp(t.getImage()).resize(256, 256, { fit: "inside", withoutEnlargement: true }).webp({ quality: 80 }).toBuffer())).setMimeType("image/webp");
apart(all);
await all.transform(dedup(SAME), prune(), meshopt({ encoder: MeshoptEncoder, level: "medium" }));
await save(all, "props");
console.log("all", (total / 1024).toFixed(1), "MB");
