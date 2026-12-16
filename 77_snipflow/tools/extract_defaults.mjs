// Latex Suite の既定スニペットを main.js から取り出し、JSON の辞書 data/snippets.json を作る(76 の同名ツールを 77 用に改造)。
// 使い方: node tools/extract_defaults.mjs [main.js のパス] > data/snippets.json
// 関数の replacement(match を受け取る形)は engine が扱えないので落とし、先頭のコメントに一覧を残す。
import fs from "node:fs";
import vm from "node:vm";
import os from "node:os";

const path = process.argv[2] ?? `${os.homedir()}/obVault/.obsidian/plugins/obsidian-latex-suite/main.js`;
const src = fs.readFileSync(path, "utf8");

// main.js 内の `export default ...` のテンプレートリテラルを取り出して評価する
function grabTemplate(marker) {
  const start = src.indexOf(marker);
  if (start < 0) throw new Error("marker not found: " + marker);
  let i = start + marker.length - "export default".length - 1; // 開きのバッククォート位置
  const open = src.indexOf("`", start - 1);
  let j = open + 1;
  while (j < src.length) {
    if (src[j] === "\\") { j += 2; continue; }
    if (src[j] === "`") break;
    j++;
  }
  return vm.runInNewContext("`" + src.slice(open + 1, j) + "`");
}
const snippetsSrc = grabTemplate("var tc=`export default");
const varsSrc = grabTemplate("var rc=`export default");

const sandbox = { require: () => ({}), console };
const snippets = vm.runInNewContext("(" + snippetsSrc.replace(/^export default /, "").replace(/function addRawConcealMaps[\s\S]*$/, "") + ")", sandbox);
const vars = vm.runInNewContext("(" + varsSrc.replace(/^export default /, "") + ")", sandbox);

const skipped = [];
const rows = [];
for (const sn of snippets) {
  const isRe = Object.prototype.toString.call(sn.trigger) === "[object RegExp]";
  const trig = isRe ? sn.trigger.source : sn.trigger;
  if (typeof sn.replacement !== "string") {
    skipped.push(`${isRe ? "/" + trig + "/" : trig}(${sn.options}) ${sn.description ?? ""}`.trim());
    continue;
  }
  rows.push({ trigger: trig, regex: isRe, replacement: sn.replacement, options: sn.options ?? "", priority: sn.priority ?? 0, desc: sn.description ?? "" });
}
const out = { source: "Latex Suite 1.14.7 の既定スニペット(tools/extract_defaults.mjs が生成。手で編集しない)", skipped, variables: vars, snippets: rows };
process.stdout.write(JSON.stringify(out, null, 1) + "\n");
console.error(`ok: ${rows.length} snippets, ${skipped.length} skipped, ${Object.keys(vars).length} vars`);
