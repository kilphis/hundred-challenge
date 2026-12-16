// Latex Suite の既定スニペットを main.js から取り出し、OCaml の定義ファイル core/defs_default.ml を作る。
// 使い方: node tools/extract_defaults.mjs [main.js のパス] > core/defs_default.ml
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

const q = (s) => "{xx|" + s + "|xx}";
const skipped = [];
const rows = [];
for (const sn of snippets) {
  const isRe = Object.prototype.toString.call(sn.trigger) === "[object RegExp]";
  const trig = isRe ? sn.trigger.source : sn.trigger;
  if (typeof sn.replacement !== "string") {
    skipped.push(`${isRe ? "/" + trig + "/" : trig}(${sn.options}) ${sn.description ?? ""}`.trim());
    continue;
  }
  rows.push(
    `  { Snippet.trigger = ${q(trig)}; re_literal = ${isRe}; replacement = ${q(sn.replacement)}; options = ${q(sn.options)}; priority = ${sn.priority ?? 0}; desc = ${q(sn.description ?? "")} };`
  );
}

let out = `(* tools/extract_defaults.mjs が Latex Suite 1.14.7 の既定スニペットから生成した。手で編集しない。 *)\n`;
out += `(* 取り込んだ ${rows.length} 件。関数の replacement で落とした ${skipped.length} 件:\n`;
for (const s of skipped) out += `   - ${s.replace(/\*\)/g, "* )")}\n`;
out += `*)\n\n`;
out += `let variables = [\n`;
for (const [k, v] of Object.entries(vars)) out += `  (${q(k)}, ${q(v)});\n`;
out += `]\n\n`;
out += `let snippets : Snippet.raw list = [\n${rows.join("\n")}\n]\n`;
process.stdout.write(out);
console.error(`ok: ${rows.length} snippets, ${skipped.length} skipped, ${Object.keys(vars).length} vars`);
