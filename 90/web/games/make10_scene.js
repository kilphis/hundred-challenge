// メイクテン対戦の場面(魔法使い)。day39 の DuelView の移植。表示専用: 操作は持たない。
// 使い方: const scene = createScene(el, { theme?, themeSwitch? });
//   scene.update(view, info?)   サーバーの match.game(make10)をそのまま渡す。info = { names:[a,b] } か { players:{a,b} }(名前)
//   scene.attack(cue)           reveal cue({n, result:"a"|"b"|"timeout"})。result が a|b のとき、その側の 10 が相手へ飛ぶ。
//                               update の遷移(playing → revealing|done)でも同じ演出が出る。同じ n は1度だけ
//   scene.setTheme(name)        paper(既定) | night | ink | neon。localStorage に覚える
//   scene.destroy()
// 自分(選手)が左、相手が右。観戦者は a が左。HP・玉は view の hp / orbs から。飛ぶ 10 が当たるまで、当たった側の HP は古い値を見せる。
import { SD } from "./make10_scene_defs.js";
import { background, wizard, orb, pip } from "./make10_scene_art.js";

const SVGNS = "http://www.w3.org/2000/svg";
let cssLoaded = false;
function loadCss() {
  if (cssLoaded) return;
  cssLoaded = true;
  const l = document.createElement("link");
  l.rel = "stylesheet";
  l.href = new URL("./make10_scene.css", import.meta.url).href;
  document.head.appendChild(l);
}
const rate = () => (document.documentElement.classList.contains("calm") ? SD.calmRate : 1);
const esc = (x) => String(x).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
const clamp01 = (x) => Math.min(1, Math.max(0, x));

export function createScene(el, opts = {}) {
  loadCss();
  const saved = (() => { try { return localStorage.getItem(SD.themeKey); } catch { return null; } })();
  let theme = [opts.theme, saved, SD.defaultTheme].find((t) => SD.themes[t]);
  let root, svg, view = null, info = {}, need = 0, leftIdx = 0;
  let orbs = { L: [], R: [] }, attacked = new Set(), hold = null, fx = null, raf = 0, dimPos = null, timers = [];

  const $ = (s) => root.querySelector(s);
  const actor = (pos) => svg.querySelector(`.actor[data-pos="${pos}"]`);
  const after = (ms, f) => { const t = setTimeout(f, ms); timers.push(t); };
  const st = () => SD.themes[theme];
  const mk = (tag, attrs = {}) => { const e = document.createElementNS(SVGNS, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); return e; };

  // ---- 骨組み(テーマごとに作り直す) ----
  function build() {
    const t = st();
    el.innerHTML = `<div class="m10s" data-theme="${theme}">
      <svg class="m10s-svg" viewBox="0 0 ${SD.w} ${SD.h}" preserveAspectRatio="xMidYMid meet" style="font-family:${t.font}" role="img" aria-label="メイクテンの対戦の場面">
        <g class="bg">${background(theme)}</g>
        <g class="actor" data-pos="L">${wizard(theme, t.wiz.me, SD.LX, 1)}<g class="orbs"></g></g>
        <g class="actor" data-pos="R">${wizard(theme, t.wiz.foe, SD.RX, -1)}<g class="orbs"></g></g>
        <g class="hud"></g><g class="fx"></g>
      </svg>${opts.themeSwitch === false ? "" : `<button class="m10s-theme" type="button">${esc(t.label)}</button>`}</div>`;
    root = el.firstElementChild; svg = $(".m10s-svg");
    orbs = { L: [], R: [] }; fx = null; dimPos = null;
    $(".m10s-theme")?.addEventListener("click", cycleTheme);
    buildHud();
  }

  function buildHud() {
    const t = st(), hud = $(".hud");
    if (!need) { hud.innerHTML = ""; return; }
    const text = (cls, x, anchor, size, extra = "") => `<text class="${cls}" x="${x}" y="${SD.labelY}" text-anchor="${anchor}" font-size="${size}" font-weight="700" fill="${t.text}" ${extra}></text>`;
    const pipsOf = (pos) => {
      const side = pos === "L" ? "me" : "foe", p = pip(theme, side, t), g = theme === "neon" ? SD.pip.gapNeon : SD.pip.gap;
      const x0 = pos === "L" ? SD.pip.x : SD.w - SD.pip.x - need * p.w - (need - 1) * g, top = SD.pip.y + 4 - (theme === "neon" ? 4.5 : 13);
      return Array.from({ length: need }, (_, i) => `<g class="pip" data-pos="${pos}" data-i="${i}" transform="translate(${x0 + i * (p.w + g)} ${top})"><g class="off">${p.off}</g><g class="on">${p.on}</g></g>`).join("");
    };
    hud.innerHTML = text("lbL", SD.pip.x, "start", SD.labelSize) + text("lbR", SD.w - SD.pip.x, "end", SD.labelSize) + text("inf", 450, "middle", SD.infoSize, 'opacity=".8"') + pipsOf("L") + pipsOf("R");
  }

  function renderHud() {
    if (!view || !need) return;
    const t = st(), hp = [...(view.hp ?? [need - view.wins[1], need - view.wins[0]])];
    if (hold && performance.now() < hold.until) hp[hold.idx] = Math.min(need, hp[hold.idx] + 1); // 10 が当たるまで古い値
    for (const pos of ["L", "R"]) {
      const h = pos === "L" ? hp[leftIdx] : hp[1 - leftIdx];
      svg.querySelectorAll(`.pip[data-pos="${pos}"]`).forEach((p) => p.classList.toggle("on", pos === "L" ? +p.dataset.i < h : need - 1 - +p.dataset.i < h));
    }
    const names = info.names ?? (info.players ? [info.players.a?.name, info.players.b?.name] : null);
    const nm = (idx, fallback) => (names?.[idx] ? [...String(names[idx])].slice(0, 8).join("") : fallback);
    const playing = !!view.side;
    $(".lbL").textContent = nm(leftIdx, playing ? t.you : "A");
    $(".lbR").textContent = nm(1 - leftIdx, playing ? t.foe_ : "B");
    $(".inf").textContent = view.tier != null ? `${view.n}問目 · ${SD.tierNames[view.tier]} ${SD.tierMark[view.tier]}` : "";
  }

  // ---- 玉 ----
  function makeOrb(text, pos, i, fresh) {
    const side = pos === "L" ? "me" : "foe", g = mk("g", { class: "orb" });
    g.innerHTML = `<g class="pop" style="animation-delay:${fresh ? i * 70 : 0}ms"><g class="bob" style="animation-delay:-${((i * 1.3 + (pos === "R" ? 2.1 : 0)) % 4).toFixed(2)}s">${orb(theme, side, text, st())}</g></g>`;
    return { text, el: g, isNew: true };
  }
  function place(o, pos, i, count) {
    const [dx, dy] = SD.orbOffsets[Math.min(Math.max(count, 1), 4)][i];
    const x = pos === "L" ? SD.LX + dx : SD.RX - dx, y = SD.headY + dy + (i % 2) * 6;
    o.el.style.transform = `translate(${x}px,${y}px)`;
    if (o.isNew) { o.isNew = false; requestAnimationFrame(() => o.el.classList.add("t")); }
  }
  /** texts を同じ文字の玉に割り当てて(動く)、余った玉は消え、足りない分は新しく「ぽん」と出る */
  function syncOrbs(pos, texts, fresh) {
    const layer = actor(pos).querySelector(".orbs");
    let pool = fresh ? [] : orbs[pos].slice();
    if (fresh) layer.replaceChildren();
    const next = texts.map((tx) => { const k = pool.findIndex((o) => o.text === tx); return k >= 0 ? pool.splice(k, 1)[0] : null; });
    pool.forEach((o) => { o.el.classList.add("gone"); after(SD.goneMs / rate(), () => o.el.remove()); });
    orbs[pos] = next.map((o, i) => {
      const n = o ?? makeOrb(texts[i], pos, i, fresh);
      if (!o) layer.appendChild(n.el);
      place(n, pos, i, texts.length);
      return n;
    });
  }

  // ---- 攻撃: 10 が杖の先から相手へ飛び、当たって揺れる ----
  function startAttack(idx, n) {
    attacked.add(n);
    const pos = idx === leftIdx ? "L" : "R", r = rate();
    hold = { idx: 1 - idx, until: performance.now() + SD.flightMs * r };
    dimPos = pos; actor(pos).querySelector(".orbs").classList.add("dim");
    after(SD.flightMs * r + 30, renderHud);
    if (r < 1) return; // 動きを減らす: 飛ばさず、HP だけ遅れて減る
    const t = st(), c = pos === "L" ? t.me : t.foe, layer = $(".fx");
    layer.replaceChildren();
    const trail = Array.from({ length: SD.fly.trail }, (_, k) => layer.appendChild(mk("circle", { r: (30 - (k + 1) * 3) / 2, fill: c, opacity: 0.4 - (k + 1) * 0.055 })));
    const big = layer.appendChild(mk("g")); big.innerHTML = orb(theme, pos === "L" ? "me" : "foe", "10", t);
    fx = { pos, t0: performance.now(), trail, big, c, ring: null, glow: null };
    cancelAnimationFrame(raf); raf = requestAnimationFrame(frame);
  }
  function flightPoint(pos, t) {
    const f = SD.fly, fx0 = pos === "L" ? SD.LX + f.fromDx : SD.RX - f.fromDx, tx = pos === "L" ? SD.RX : SD.LX;
    return [fx0 + (tx - fx0) * t, f.fromY + (f.toY - f.fromY) * t - f.arc * Math.sin(Math.PI * t)];
  }
  function frame() {
    if (!fx) return;
    const dt = performance.now() - fx.t0, p = clamp01(dt / SD.flightMs), h = dt - SD.flightMs, f = SD.fly;
    if (p < 1) {
      fx.trail.forEach((c, k) => { const [x, y] = flightPoint(fx.pos, Math.max(0, p - (k + 1) * 0.05)); c.setAttribute("cx", x); c.setAttribute("cy", y); });
      const [x, y] = flightPoint(fx.pos, p);
      fx.big.setAttribute("transform", `translate(${x} ${y}) scale(${f.scale * Math.min(1, 0.4 + p * 3)})`);
    } else if (!fx.ring) {
      $(".fx").replaceChildren();
      const [x, y] = flightPoint(fx.pos, 1), a = st().accent;
      fx.glow = $(".fx").appendChild(mk("circle", { cx: x, cy: y, fill: a }));
      fx.ring = $(".fx").appendChild(mk("circle", { cx: x, cy: y, fill: "none", stroke: a }));
      renderHud();
    }
    if (fx.ring) {
      const q = clamp01(h / SD.burstMs), s = clamp01(h / SD.shakeMs);
      fx.ring.setAttribute("r", 20 * (1 + 4 * q)); fx.ring.setAttribute("stroke-width", 8 * (1 - q)); fx.ring.setAttribute("opacity", 1 - q);
      fx.glow.setAttribute("r", 30 * (1 + q)); fx.glow.setAttribute("opacity", 0.5 * (1 - q));
      actor(fx.pos === "L" ? "R" : "L").style.transform = s < 1 ? `translateX(${Math.sin(s * 28) * 10 * (1 - s)}px)` : "";
      if (q >= 1 && s >= 1) { $(".fx").replaceChildren(); fx = null; return; }
    }
    raf = requestAnimationFrame(frame);
  }

  // ---- 公開 API ----
  function update(v, inf) {
    if (!v) return;
    if (inf) info = inf;
    const first = !view, side = v.side === "b" ? 1 : 0;
    if (view && v.n < view.n) attacked.clear(); // 新しい試合
    const fresh = first || v.n !== view.n || side !== leftIdx;
    leftIdx = side; view = v;
    if (need !== v.need) { need = v.need; buildHud(); }
    if (fresh && dimPos) { actor(dimPos).querySelector(".orbs").classList.remove("dim"); dimPos = null; }
    const ob = v.orbs ?? [(v.nums ?? []).map(String), (v.nums ?? []).map(String)]; // orbs が無い古い view でも、最初の4つは出す
    syncOrbs("L", ob[leftIdx], fresh);
    syncOrbs("R", ob[1 - leftIdx], fresh);
    const idx = v.result === "a" ? 0 : v.result === "b" ? 1 : -1;
    if (v.status !== "playing" && idx >= 0 && !attacked.has(v.n)) {
      if (first) { attacked.add(v.n); dimPos = idx === leftIdx ? "L" : "R"; actor(dimPos).querySelector(".orbs").classList.add("dim"); } // 再接続: 演出はしない
      else startAttack(idx, v.n);
    }
    renderHud();
  }
  function attack(cue) {
    const idx = cue?.result === "a" ? 0 : cue?.result === "b" ? 1 : -1;
    if (idx < 0 || attacked.has(cue.n)) return;
    startAttack(idx, cue.n);
    renderHud();
  }
  function setTheme(name) {
    if (!SD.themes[name] || name === theme) return;
    theme = name;
    try { localStorage.setItem(SD.themeKey, name); } catch { /* 保存できなくてもよい */ }
    const v = view; view = null; need = 0; build();
    if (v) { const keep = new Set(attacked); update(v, info); attacked = keep; }
  }
  const cycleTheme = () => setTheme(SD.order[(SD.order.indexOf(theme) + 1) % SD.order.length]);
  function destroy() { cancelAnimationFrame(raf); timers.forEach(clearTimeout); el.replaceChildren(); view = null; }

  build();
  return { update, attack, setTheme, destroy };
}
