// Copies the game's reference cooking rules for the page, with plain dish names.
import fs from "node:fs";
let s = fs.readFileSync("../reference/cook.js", "utf8");
for (const [a, b] of [["Rice payasam", "Rice pudding"], ["Egg bhurji", "Spiced scrambled egg"], ["Roti", "Flatbread"], ["Sweet kanji", "Sweet rice porridge"], ["Kanji", "Rice porridge"], ["kanji", "rice porridge"]]) s = s.replaceAll(a, b);
s = s.replace("if(typeof module!=='undefined') module.exports=Cook;", "export default Cook;");
fs.writeFileSync("src/world/cook.js", "// Made by scripts/copy-rules.mjs from reference/cook.js. Do not edit.\n" + s);
