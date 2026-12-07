// 手元の csound(7.0)で全楽器を1音ずつ書き出し、無音・音割れ・エラーを調べる。
//   node tools/check.mjs            … つまみ 初期値 / 全部最小 / 全部最大 の3通り
//   node tools/check.mjs 20 30      … その instr 番号だけ
// 結果: 楽器ごとに 最大振幅(peak) と 音の量(rms)。peak > 1 は音割れ、rms ≈ 0 は無音
//   (本番は instr 100 の tanh で頭を抑えるが、ここでは外して素の大きさを測る)
//   初期値の行のあとに、つまみを1つずつ最小・最大にしたときの問題だけを出す
import { execFileSync } from "node:child_process"
import { readFileSync, writeFileSync, mkdtempSync } from "node:fs"
import { tmpdir } from "node:os"
import { join, dirname } from "node:path"
import { fileURLToPath } from "node:url"
import { CATEGORIES, ORC_FILES } from "../defs.js"

const here = dirname(fileURLToPath(import.meta.url))
const orc = ORC_FILES.map((f) => readFileSync(join(here, "..", "orc", f + ".orc"), "utf8")).join("\n").replaceAll("tanh(", "(")
const only = process.argv.slice(2).map(Number)
const tmp = mkdtempSync(join(tmpdir(), "csck"))

function render(it, vals) {
  const chn = vals.map((v, i) => `chnset ${v}, "${it.id}_p${i + 1}"`).join("\n")
  const score = it.hold
    ? `i ${it.id}.1 0 -1 220 0.8\ni -${it.id}.1 1.2 0\ne 2.5`
    : `i ${it.id} 0 ${it.dur} 220 0.8\ne ${it.dur + 0.5}`
  const csd = `<CsoundSynthesizer>\n<CsOptions>\n-d -m0\n</CsOptions>\n<CsInstruments>\n${orc}\n${chn}\n</CsInstruments>\n<CsScore>\n${score}\n</CsScore>\n</CsoundSynthesizer>\n`
  const f = join(tmp, "t.csd"), out = join(tmp, "t.raw")
  writeFileSync(f, csd)
  let log = ""
  try {
    log = execFileSync("csound", [f, "-h", "-f", "-o", out], { stdio: ["ignore", "pipe", "pipe"], cwd: join(here, "..", "samples") }).toString()   // cwd: 録音の音源をここから読む
  } catch (e) {
    const lines = (e.stderr || "").toString().split("\n")
    const hit = lines.filter((l) => /error|ERROR|INIT/.test(l))
    return { err: (hit.length ? hit : lines.filter(Boolean).slice(-3)).slice(0, 3).join(" / ") }
  }
  const b = readFileSync(out)
  const x = new Float32Array(b.buffer, b.byteOffset, b.length / 4)
  let peak = 0, sum = 0, nan = false
  for (const v of x) { if (!Number.isFinite(v)) nan = true; else { peak = Math.max(peak, Math.abs(v)); sum += v * v } }
  return { peak, rms: Math.sqrt(sum / x.length), nan }
}

const judge = (r) => r.err !== undefined ? `エラー ${r.err}`
  : r.nan ? "NaN!" : r.peak > 1.2 ? `割れ! peak ${r.peak.toFixed(1)}` : r.rms < 2e-4 ? "無音?" : ""
for (const cat of CATEGORIES) for (const it of cat.items) {
  if (only.length && !only.includes(it.id)) continue
  const base = it.knobs.map((k) => k[3])
  const r0 = render(it, base)
  const bad = []
  it.knobs.forEach((k, i) => [1, 2].forEach((j) => {
    const v = [...base]; v[i] = k[j]
    const m = judge(render(it, v))
    if (m) bad.push(`${k[0]}=${k[j]} ${m}`)
  }))
  const head = r0.err !== undefined ? judge(r0) : `peak ${r0.peak.toFixed(2)} rms ${r0.rms.toFixed(3)} ${judge(r0)}`
  console.log(`${String(it.id).padEnd(3)} ${it.op.padEnd(11)} ${head}${bad.length ? "  ⚠ " + bad.join(" / ") : ""}`)
}
