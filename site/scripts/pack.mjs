// Copies the built page to a folder where every path is relative, so it can be served from anywhere.
// node scripts/pack.mjs <to>
import fs from "node:fs";
import path from "node:path";
const to = process.argv[2];
fs.rmSync(to, { recursive: true, force: true });
fs.cpSync("out", to, { recursive: true, filter: (f) => !/(_not-found|404|\.txt$|__next)/.test(path.relative("out", f)) });
fs.renameSync(`${to}/_next`, `${to}/app`);
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(`${d}/${e.name}`) : [`${d}/${e.name}`]));
for (const f of walk(to).filter((f) => /\.(html|js|css)$/.test(f))) fs.writeFileSync(f, fs.readFileSync(f, "utf8").replaceAll("/_next/", "app/"));
for (const f of walk(to)) console.log(path.relative(to, f), fs.statSync(f).size);
