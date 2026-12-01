// MOC.md と README.md の表から src/data/days.generated.json を作り、サムネを public/thumbs/ に縮小コピーする。
// 使い方: node tools/gen_days.mjs   (手で直す文言は src/data/days.ts の OVERRIDES に書く)
import fs from "node:fs"; import path from "node:path"; import { execFileSync } from "node:child_process";
const root = path.resolve(import.meta.dirname, "../../.."); // 70_hundred_challenge
const out = path.resolve(import.meta.dirname, "..");
const moc = fs.readFileSync(path.join(root, "MOC.md"), "utf8");
const readme = fs.readFileSync(path.join(root, "README.md"), "utf8");
const links = {}, runs = {};
for (const l of readme.split("\n")) {
  const m = l.match(/^\| (\d+) \|(.*)\|(.*)\|\s*$/); if (!m) continue;
  const url = m[3].match(/\((https:\/\/kilphis[^)]+)\)/); if (url) links[+m[1]] = url[1];
  const cmd = m[3].match(/`([^`]+)`/g); if (cmd && !url) runs[+m[1]] = cmd.map(s => s.slice(1, -1)).join(" / ");
}
fs.mkdirSync(path.join(out, "public/thumbs"), { recursive: true });
fs.mkdirSync(path.join(out, "public/videos"), { recursive: true });
const VIDEO_SRC = { 1: "shooting_20261105_145141.mov", 5: "game_20261106_155854.mov", 27: "demo.mov", 45: "ppap_apple_real.mp4" }; // demo.* が無い日の既存録画
const days = [];
for (const l of moc.split("\n")) {
  const m = l.match(/Day (\d+) \[\[[^|]+\|([^\]]+)\]\] — (.*)$/); if (!m) continue;
  const n = +m[1], dir = m[2], title = m[3];
  const tech = (title.match(/[((]([^))]*)[))]\s*$/) || [])[1] || "";
  let shot = null;
  const sd = path.join(root, dir, "shots");
  if (fs.existsSync(sd)) { const f = fs.readdirSync(sd).filter(x => /\.(png|jpe?g)$/i.test(x)).sort()[0]; if (f) shot = path.join(sd, f); }
  let thumb = null;
  if (shot) { thumb = `${String(n).padStart(2, "0")}.jpg`;
    execFileSync("sips", ["-s", "format", "jpeg", "-Z", "720", shot, "--out", path.join(out, "public/thumbs", thumb)], { stdio: "ignore" }); }
  // プレイ動画: 日のフォルダの demo.mp4/.mov/.webm(無い日は下の VIDEO_SRC)。720px・無音・最長30秒の mp4 にして public/videos/NN.mp4 へ。
  let video = null;
  const vsrc = [VIDEO_SRC[n], ...["mp4", "mov", "webm"].map(e => `demo.${e}`)].filter(Boolean).map(f => path.join(root, dir, f)).find(f => fs.existsSync(f));
  if (vsrc) { video = `${String(n).padStart(2, "0")}.mp4`; const vo = path.join(out, "public/videos", video);
    if (!fs.existsSync(vo) || fs.statSync(vo).mtimeMs < fs.statSync(vsrc).mtimeMs)
      execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", vsrc, "-t", "30", "-an", "-vf", "scale=720:-2,fps=24", "-c:v", "libx264", "-crf", "30", "-preset", "slow", "-pix_fmt", "yuv420p", "-movflags", "+faststart", vo]); }
  let okimochi = "";
  const op = path.join(root, dir, "okimochi.md");
  if (fs.existsSync(op)) { okimochi = fs.readFileSync(op, "utf8").replace(/^---[\s\S]*?---\n/, "").replace(/<!--[\s\S]*?-->/g, "").trim();
    if (!okimochi.replace(/^- (思い|困難|学び):?\s*$/gm, "").trim()) okimochi = ""; }
  days.push({ n, dir, okimochi, title: tech ? title.replace(/[((][^))]*[))]\s*$/, "").trim() : title, tech, thumb, video, url: links[n] || null, run: runs[n] || null });
}
fs.writeFileSync(path.join(out, "src/data/days.generated.json"), JSON.stringify(days, null, 1));
console.log(days.length, "days;", days.filter(d => d.thumb).length, "thumbs;", days.filter(d => d.video).length, "videos;", days.filter(d => d.url).length, "playable");
