// 表(SVG)。札・線・節の描画と、カメラ(拡大率と中心。ピンチ・ドラッグ・「全体」「自分」)。
// 演出(飛ぶ・落ちる・揺れる)は bracket_fx.js。ここは「状態から絵を作る」ことだけ。
import { D, colorOf, initialOf } from "./defs.js";
import { layout, skeleton, nextMatchOf } from "./layout.js";
import { store } from "./net.js";

const NS = "http://www.w3.org/2000/svg";
export const svgEl = (tag, attrs = {}, parent) => {
  const e = document.createElementNS(NS, tag);
  for (const k in attrs) e.setAttribute(k, attrs[k]);
  if (parent) parent.appendChild(e);
  return e;
};
const other = (s) => (s === "a" ? "b" : "a");
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const nameSize = (n) => (n <= D.card.nameMaxFull ? 12 : n <= D.card.nameMaxLong ? 10.5 : 9);

/** opts: { onPick(matchId), motion(): bool } */
export function createBracketView(root, opts = {}) {
  root.classList.add("bv");
  const svg = svgEl("svg", { class: "bv-svg" });
  const world = svgEl("g", { class: "world" }, svg);
  const gLines = svgEl("g", { class: "lines" }, world), gNodes = svgEl("g", { class: "nodes" }, world);
  const gCards = svgEl("g", { class: "cards" }, world), gFx = svgEl("g", { class: "fx" }, world);
  root.appendChild(svg);
  const ctl = document.createElement("div");
  ctl.className = "bv-ctl";
  ctl.innerHTML = `<button data-a="fit">全体</button><button data-a="me">自分</button><button data-a="orient" title="向き">⇅</button>`;
  root.appendChild(ctl);

  let br = null, L = null, me = null, orient = "btt", vw = 300, vh = 300, userMoved = false, lastHome = null, anim = 0;
  let orientPref = store.get("kachi.orient") || "auto";
  const people = new Map(), mById = new Map(), masked = new Set(), cards = new Map(), lines = new Map(), nodes = new Map();
  const cam = { z: 1, cx: 0, cy: 0 };
  let layoutKey = "";
  const motion = () => (opts.motion ? opts.motion() : true);
  const postPaint = [];

  const bv = { root, gFx, gCards, svg, cam, people, cards, nodes };
  bv.layout = () => L;
  bv.pos = (key) => {
    if (!L) return null;
    const [t, id] = key.split(":");
    return t === "leaf" ? L.leaves[+id] : t === "champ" ? L.champion : L.nodeById[id];
  };
  bv.cardEl = (key) => cards.get(key)?.g ?? null;
  bv.match = (id) => mById.get(id);
  bv.afterPaint = (f) => postPaint.push(f);
  /** 演出用の札(本物の札とは別。fx の層に置く) */
  bv.ghost = (pid, pos) => { const g = makeCard(pid, pos, "ghost"); gFx.appendChild(g); return g; };
  bv.person = (pid) => people.get(pid);

  // ---- 状態から絵を作る ----
  const leafPid = (k) => { const m = mById.get(`r0m${k >> 1}`); return m ? m[k % 2 ? "b" : "a"].pid : null; };
  const nodePid = (id) => { const m = mById.get(id); return m && m.winner ? m[m.winner].pid : null; };
  const finalId = () => `r${L.rounds - 1}m0`;
  const champPid = () => nodePid(finalId());
  /** 試合 id の勝者の札が座る場所のキー(決勝だけ優勝の枠) */
  bv.keyOf = (id) => (id === finalId() ? "champ" : `node:${id}`);

  /** 勝者(pid)がどの子(葉または下の節)から上がってきたか → 飛び出す元のキー */
  bv.sourceKey = (matchId, pid) => {
    const n = L.nodeById[matchId];
    for (const kid of n.kids) {
      const key = kid.type === "leaf" ? `leaf:${kid.k}` : `node:${kid.id}`;
      if ((kid.type === "leaf" ? leafPid(kid.k) : nodePid(kid.id)) === pid) return key;
    }
    return `node:${matchId}`;
  };

  function rebuildStatic() {
    gLines.replaceChildren(); gNodes.replaceChildren(); gCards.replaceChildren();
    lines.clear(); nodes.clear(); cards.clear();
    for (const ln of L.lines) lines.set(ln.id, { p: svgEl("path", { d: ln.d, class: "ln", pathLength: 1 }, gLines), cls: "" });
    lines.set("champ", { p: svgEl("path", { d: L.champLine.d, class: "ln", pathLength: 1 }, gLines), cls: "" });
    for (const l of L.leaves) {
      const g = svgEl("g", { class: `seat ${l.bye ? "bye" : ""}`, transform: `translate(${l.x} ${l.y})` }, gNodes);
      svgEl("circle", { class: "ring", r: D.card.r - 3 }, g);
      if (l.bye) svgEl("text", { class: "tag", y: 4 }, g).textContent = D.text.bye;
    }
    for (const nd of L.nodes) {
      const g = svgEl("g", { class: "nd", transform: `translate(${nd.x} ${nd.y})`, "data-node": nd.id }, gNodes);
      svgEl("circle", { class: "ring", r: D.card.r - 5 }, g);
      svgEl("circle", { class: "hit", r: 30 }, g);
      const tag = svgEl("text", { class: "tag", y: -D.card.r - 4 }, g);
      nodes.set(nd.id, { g, tag });
    }
    const cg = svgEl("g", { class: "nd champ-nd", transform: `translate(${L.champion.x} ${L.champion.y})` }, gNodes);
    svgEl("circle", { class: "ring", r: D.card.r + 2 }, cg);
    svgEl("text", { class: "trophy", y: 6 }, cg).textContent = "🏆";
    nodes.set("champ", { g: cg });
  }

  function lineClass(ln, m) {
    if (!m) return "";
    if (m.state === "done" && !masked.has(bv.keyOf(m.id))) return m.winner === ln.side ? "win" : "lose";
    if (m.state === "playing") return "live";
    return "";
  }
  function paint(quiet) {
    const losers = new Set();
    for (const m of br.matches) if (m.state === "done" && m.winner) { const p = m[other(m.winner)].pid; if (p) losers.add(p); }
    // 線
    for (const ln of L.lines) {
      const m = mById.get(ln.matchId), cls = lineClass(ln, m), o = lines.get(ln.id);
      if (o.cls !== cls) {
        o.p.setAttribute("class", `ln ${cls}`);
        const pid = m && m[ln.side].pid;
        o.p.style.stroke = cls === "win" ? colorOf(people.get(pid)) : "";
        if (cls === "win" && !quiet && motion()) { o.p.classList.add("grow"); }
        o.cls = cls;
      }
    }
    const fin = mById.get(`r${L.rounds - 1}m0`), cl = lines.get("champ");
    const ccls = fin?.state === "done" && !masked.has("champ") ? "win" : "";
    if (cl.cls !== ccls) { cl.p.setAttribute("class", `ln ${ccls}`); cl.p.style.stroke = ccls ? colorOf(people.get(champPid())) : ""; if (ccls && !quiet && motion()) cl.p.classList.add("grow"); cl.cls = ccls; }
    // 節
    for (const nd of L.nodes) {
      const m = mById.get(nd.id), o = nodes.get(nd.id);
      o.g.setAttribute("class", `nd ${m ? m.state : "waiting"} ${m?.paused ? "paused" : ""}`);
      o.tag.textContent = m && m.reason === "bye" ? D.text.bye : "";
    }
    nodes.get("champ").g.classList.toggle("done", !!champPid());
    // 札
    const want = [];
    L.leaves.forEach((l) => want.push([`leaf:${l.k}`, leafPid(l.k), l]));
    L.nodes.forEach((n) => want.push([`node:${n.id}`, n.id === finalId() ? null : nodePid(n.id), n]));
    want.push(["champ", champPid(), L.champion]);
    for (const [key, pid, pos] of want) {
      const cur = cards.get(key);
      if (!pid) { if (cur) { cur.g.remove(); cards.delete(key); } continue; }
      if (cur && cur.pid === pid) { styleCard(cur.g, pid, losers, key); continue; }
      if (cur) cur.g.remove();
      const g = makeCard(pid, pos, key);
      if (!quiet && !key.startsWith("leaf") && motion() && !masked.has(key)) g.firstChild.classList.add("appear");
      cards.set(key, { g, pid });
      styleCard(g, pid, losers, key);
    }
  }
  function makeCard(pid, pos, key) {
    const p = people.get(pid) ?? { name: "?", color: 0 };
    const g = svgEl("g", { class: "card", transform: `translate(${pos.x} ${pos.y})`, "data-pid": pid, "data-key": key }, gCards);
    const pop = svgEl("g", { class: "pop" }, g);
    const bob = svgEl("g", { class: "bob", style: `animation-delay:${-((key.length * 137 + pid.length * 53) % 1700)}ms` }, pop);
    svgEl("circle", { class: "disc", r: key === "champ" ? D.card.r * 1.35 : D.card.r, fill: colorOf(p) }, bob);
    svgEl("text", { class: "ini", y: 1 }, bob).textContent = initialOf(p.name);
    const nm = svgEl("text", { class: "nm", y: D.card.r + 14, "font-size": nameSize(Array.from(p.name).length) }, pop);
    nm.textContent = p.name;
    if (key === "champ") svgEl("text", { class: "crown", y: -D.card.r - 8 }, pop).textContent = "👑";
    return g;
  }
  function styleCard(g, pid, losers, key) {
    g.classList.toggle("me", pid === me);
    g.classList.toggle("out", losers.has(pid) && key !== "champ");
    const p = people.get(pid);
    g.classList.toggle("away", p?.conn === "away");
    if (masked.has(key)) g.style.opacity = "0"; else g.style.opacity = "";
  }

  // ---- 外から呼ぶ ----
  bv.update = ({ bracket, people: list, me: pid, quiet }) => {
    me = pid ?? me;
    people.clear(); (list ?? []).forEach((p) => people.set(p.pid, p));
    br = bracket; mById.clear(); (br?.matches ?? []).forEach((m) => mById.set(m.id, m));
    if (!br) return;
    ensureLayout();
    paint(quiet ?? !L.__shown);
    L.__shown = true;
    if (!userMoved) home(lastHome !== null);
    postPaint.splice(0).forEach((f) => f());
  };
  /** 抽選の下絵: 空の席だけの表。札は bv.drop で1枚ずつ入れる */
  bv.showSkeleton = (size, list, order) => {
    people.clear(); (list ?? []).forEach((p) => people.set(p.pid, p));
    br = skeleton(size);
    (order ?? []).forEach((pid, k) => { if (pid == null) br.matches[k >> 1][k % 2 ? "b" : "a"].from = "bye"; });
    mById.clear(); br.matches.forEach((m) => mById.set(m.id, m));
    ensureLayout(true); paint(true); L.__shown = true; userMoved = false; fit(false);
  };
  bv.mask = (key) => { masked.add(key); const c = cards.get(key); if (c) c.g.style.opacity = "0"; };
  bv.unmask = (key) => { masked.delete(key); if (br) paint(false); const c = cards.get(key); if (c) { c.g.style.opacity = ""; if (motion()) { c.g.firstChild.classList.remove("appear"); void c.g.getBoundingClientRect(); c.g.firstChild.classList.add("appear"); } } };
  bv.unmaskAll = () => { if (!masked.size) return; const ks = [...masked]; masked.clear(); if (br) paint(true); ks.forEach((k) => { const c = cards.get(k); if (c) c.g.style.opacity = ""; }); };
  /** 席 k に札 pid を置く(抽選の演出用)。置いた札の要素を返す */
  bv.putLeaf = (k, pid) => {
    const key = `leaf:${k}`, cur = cards.get(key);
    if (cur) cur.g.remove();
    const g = makeCard(pid, L.leaves[k], key);
    cards.set(key, { g, pid });
    return g;
  };

  // ---- 座標とカメラ ----
  function pickOrient() { return orientPref === "auto" ? (innerWidth >= innerHeight * 1.15 ? "ltr" : "btt") : orientPref; } // 端末が縦なら下から上
  function ensureLayout(force) {
    const o = pickOrient(), key = `${br.size}:${o}`;
    if (!L || key !== layoutKey || force) {
      orient = o; layoutKey = key; L = layout(br, orient); rebuildStatic();
      lastHome = null; userMoved = false;
    }
  }
  const fitZoom = () => (L ? Math.min((vw - 2 * D.camera.fitPad) / L.width, (vh - 2 * D.camera.fitPad) / L.height) : 1);
  function applyCam() {
    world.setAttribute("transform", `translate(${vw / 2 - cam.cx * cam.z} ${vh / 2 - cam.cy * cam.z}) scale(${cam.z})`);
    root.classList.toggle("names", cam.z >= D.card.nameShowZoom);
  }
  function goTo(t, ms = D.camera.easeMs) {
    const id = ++anim, from = { ...cam };
    if (!ms || !motion()) { Object.assign(cam, t); applyCam(); return; }
    const t0 = performance.now();
    const step = (now) => {
      if (id !== anim) return;
      const k = Math.min(1, (now - t0) / ms), e = 1 - (1 - k) ** 3;
      cam.z = from.z + (t.z - from.z) * e; cam.cx = from.cx + (t.cx - from.cx) * e; cam.cy = from.cy + (t.cy - from.cy) * e;
      applyCam();
      if (k < 1) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  }
  const fit = (animate = true) => { if (!L) return; goTo({ z: fitZoom(), cx: L.width / 2, cy: L.height / 2 }, animate ? D.camera.easeMs : 0); };
  bv.fit = () => { userMoved = false; fit(true); };
  bv.focusMatch = (id, animate = true) => {
    const n = L?.nodeById[id]; if (!n) return fit(animate);
    const pts = [n, ...n.kids.map((k) => (k.type === "leaf" ? L.leaves[k.k] : L.nodeById[k.id]))];
    const xs = pts.map((p) => p.x), ys = pts.map((p) => p.y), m = 70;
    const bw = Math.max(...xs) - Math.min(...xs) + 2 * m, bh = Math.max(...ys) - Math.min(...ys) + 2 * m;
    const f = fitZoom(), z = clamp(Math.min(vw / bw, vh / bh), f, Math.max(f, D.camera.focusZoom));
    goTo({ z, cx: (Math.max(...xs) + Math.min(...xs)) / 2, cy: (Math.max(...ys) + Math.min(...ys)) / 2 }, animate ? D.camera.easeMs : 0);
  };
  function home(animate) {
    const m = nextMatchOf(br, me);
    const id = m ? `${m.id}:${m.state}` : "all";
    if (id === lastHome && animate) return;
    lastHome = id;
    if (m) bv.focusMatch(m.id, animate); else fit(animate);
  }
  bv.home = () => { userMoved = false; lastHome = null; if (br) home(true); };

  // ---- ドラッグ・ピンチ・ホイール・ボタン ----
  const ptrs = new Map();
  let tapNode = null, travel = 0, pinch0 = null;
  svg.addEventListener("pointerdown", (e) => {
    svg.setPointerCapture(e.pointerId);
    ptrs.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (ptrs.size === 1) { tapNode = e.target.closest?.("[data-node]")?.dataset.node ?? null; travel = 0; }
    else { tapNode = null; const [a, b] = [...ptrs.values()]; pinch0 = { d: Math.hypot(a.x - b.x, a.y - b.y), z: cam.z }; }
    anim++;
  });
  svg.addEventListener("pointermove", (e) => {
    const p = ptrs.get(e.pointerId); if (!p) return;
    const dx = e.clientX - p.x, dy = e.clientY - p.y;
    p.x = e.clientX; p.y = e.clientY; travel += Math.abs(dx) + Math.abs(dy);
    if (ptrs.size === 1 && travel > 6) { cam.cx -= dx / cam.z; cam.cy -= dy / cam.z; userMoved = true; applyCam(); }
    else if (ptrs.size === 2 && pinch0) {
      const [a, b] = [...ptrs.values()], d = Math.hypot(a.x - b.x, a.y - b.y);
      cam.z = clamp(pinch0.z * d / pinch0.d, fitZoom() * 0.9, Math.max(D.camera.maxZoom, fitZoom()));
      userMoved = true; applyCam();
    }
  });
  const up = (e) => {
    if (ptrs.size === 1 && tapNode && travel <= 6) opts.onPick?.(tapNode);
    ptrs.delete(e.pointerId); pinch0 = null;
  };
  svg.addEventListener("pointerup", up);
  svg.addEventListener("pointercancel", (e) => { ptrs.delete(e.pointerId); pinch0 = null; });
  svg.addEventListener("wheel", (e) => {
    e.preventDefault();
    const r = svg.getBoundingClientRect(), px = e.clientX - r.left, py = e.clientY - r.top;
    const wx = cam.cx + (px - vw / 2) / cam.z, wy = cam.cy + (py - vh / 2) / cam.z;
    cam.z = clamp(cam.z * Math.exp(-e.deltaY * 0.0016), fitZoom() * 0.9, Math.max(D.camera.maxZoom, fitZoom()));
    cam.cx = wx - (px - vw / 2) / cam.z; cam.cy = wy - (py - vh / 2) / cam.z;
    userMoved = true; anim++; applyCam();
  }, { passive: false });
  ctl.addEventListener("click", (e) => {
    const a = e.target.dataset.a;
    if (a === "fit") bv.fit();
    else if (a === "me") bv.home();
    else if (a === "orient") {
      orientPref = orient === "btt" ? "ltr" : "btt"; store.set("kachi.orient", orientPref);
      if (br) { layoutKey = ""; bv.update({ bracket: br, people: [...people.values()], me, quiet: true }); fit(false); }
    }
  });

  const ro = new ResizeObserver(() => {
    const r = root.getBoundingClientRect();
    vw = Math.max(50, r.width); vh = Math.max(50, r.height);
    svg.setAttribute("viewBox", `0 0 ${vw} ${vh}`);
    if (br) { const k = `${br.size}:${pickOrient()}`; if (k !== layoutKey) { layoutKey = ""; bv.update({ bracket: br, people: [...people.values()], me, quiet: true }); } else if (!userMoved) { home(false); } else applyCam(); }
  });
  ro.observe(root);
  bv.destroy = () => { ro.disconnect(); root.replaceChildren(); root.classList.remove("bv"); };
  return bv;
}
