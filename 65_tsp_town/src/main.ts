// 画面のつなぎ: 街を作る → 選んだアルゴリズムを少しずつ進める → 描く → セールスマンを歩かせる
// URL で初期値を指定できる: ?seed=7&n=40&algo=aco&speed=6
import { ALGOS } from "./algos";
import { Chart } from "./chart";
import { ALGO_NAMES, ALGO_NOTES, FRAME_SKIP, HUE, STEPS_PER_FRAME, TOWN, type AlgoId } from "./defs";
import { type Algo, distMatrix, fmt, type Snap } from "./geo";
import { drawSnap, drawTown, type Layers } from "./render";
import { makeTown, type Town } from "./town";
import { Walker } from "./walker";

const $ = <T extends HTMLElement>(id: string) => document.getElementById(id) as T;
const q = new URLSearchParams(location.search);
document.documentElement.style.setProperty("--h", String(HUE));

const st = {
  seed: Number(q.get("seed") ?? Math.floor(Math.random() * 1e6)),
  n: Number(q.get("n") ?? TOWN.cities),
  algo: (q.get("algo") ?? "nn2opt") as AlgoId,
  speed: Number(q.get("speed") ?? 5),
};
let town: Town, D: Float64Array, layers: Layers, walker: Walker;
let gen: Algo | null = null, snap: Snap | null = null, done = false, steps = 0, frame = 0;
let results: Partial<Record<AlgoId, number>> = {};
const chart = new Chart(document.getElementById("chart") as unknown as SVGSVGElement);

// ---- 操作パネル ----
const algosEl = $("algos");
for (const id of Object.keys(ALGO_NAMES) as AlgoId[]) {
  const b = document.createElement("button");
  b.textContent = ALGO_NAMES[id];
  b.dataset.id = id;
  b.onclick = () => { st.algo = id; solve(); };
  algosEl.append(b);
}
const nIn = $<HTMLInputElement>("n"), spIn = $<HTMLInputElement>("speed");
nIn.min = String(TOWN.minCities); nIn.max = String(TOWN.maxCities);
nIn.value = String(st.n); spIn.value = String(st.speed);
nIn.oninput = () => ($("nVal").textContent = nIn.value);
nIn.onchange = () => { st.n = +nIn.value; build(); };
spIn.oninput = () => { st.speed = +spIn.value; $("spVal").textContent = spIn.value; };
$("newTown").onclick = () => { st.seed = Math.floor(Math.random() * 1e6); build(); };
$("again").onclick = () => solve();

function build() {
  town = makeTown(st.seed, st.n);
  D = distMatrix(town.houses);
  layers = drawTown(document.getElementById("map") as unknown as SVGSVGElement, town);
  walker = new Walker(layers.walker, town.houses);
  results = {};
  $("nVal").textContent = String(st.n);
  $("spVal").textContent = String(st.speed);
  solve();
}

function solve() {
  gen = ALGOS[st.algo](D, town.houses.length);
  snap = null; done = false; steps = 0;
  chart.reset();
  algosEl.querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.id === st.algo));
  $("note").textContent = ALGO_NOTES[st.algo];
}

/** 1フレーム分だけアルゴリズムを進める(12ms を超えたら次のフレームへ) */
function advance() {
  if (!gen || done) return;
  frame++;
  if (frame % FRAME_SKIP[st.speed - 1] !== 0) return;
  const k = STEPS_PER_FRAME[st.algo][st.speed - 1];
  const t0 = performance.now();
  for (let i = 0; i < k; i++) {
    const r = gen.next();
    snap = r.value;
    steps++;
    if (r.done) { done = true; results[st.algo] = snap.bestLen; break; }
    if ((i & 63) === 63 && performance.now() - t0 > 12) break;
  }
  if (snap) chart.push(steps, snap.bestLen);
}

function showStats() {
  $("best").textContent = fmt(snap?.bestLen ?? NaN);
  $("phase").textContent = snap?.phase ?? "準備";
  const info: [string, string][] = [...(snap?.info ?? []), ["進めた手数", steps.toLocaleString()], ["セールスマンの訪問", walker.visits.toLocaleString()]];
  $("info").innerHTML = info.map(([a, b]) => `<dt>${a}</dt><dd>${b}</dd>`).join("");

  const vals = Object.values(results) as number[];
  const lo = Math.min(...vals), hi = Math.max(...vals);
  $("results").innerHTML = (Object.keys(ALGO_NAMES) as AlgoId[]).map((id) => {
    const v = results[id];
    if (v === undefined) return `<li class="none"><span>${ALGO_NAMES[id]}</span><span>未</span></li>`;
    const w = hi > lo ? 40 + 60 * (1 - (v - lo) / (hi - lo)) : 100; // 短いほど長い棒
    return `<li class="${v === lo ? "top" : ""}"><span>${ALGO_NAMES[id]}</span><span class="len">${fmt(v)}</span><span class="bar"><i style="width:${w}%"></i></span></li>`;
  }).join("");
}

let last = performance.now();
function loop(now: number) {
  const dt = Math.min(50, now - last);
  last = now;
  advance();
  drawSnap(layers, town, snap);
  if (snap?.best.length) walker.setTour(snap.best);
  walker.update(dt);
  if (frame % 6 === 0 || done) { showStats(); chart.draw(); }
  requestAnimationFrame(loop);
}

build();
requestAnimationFrame(loop);
