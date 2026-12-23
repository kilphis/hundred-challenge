// 入口。画面の切り替え・state の保管・演出キューの配線。net.js か mock_net.js の createNet を受け取る。
import { D } from "./defs.js";
import { settings, apply } from "./settings.js";
import { store, tokenKey } from "./net.js";
import { adaptState } from "./proto.js";
import { createCuePlayer, createBanner } from "./cues.js";
import { scenes } from "./cue_scenes.js";
import { createEntry } from "./screens/entry.js";
import { createAnon } from "./screens/anon.js";
import { createLobby } from "./screens/lobby.js";
import { createBoard } from "./screens/board.js";
import { esc } from "./ui.js";
import { audible, isInMatch } from "./audible.js";

/** 道: /screen/<コード>(本番)、?screen&code=XXXX(開発の静的配信でも使える)、?code=XXXX(招待)、?k=<token>#<コード>(ホストの秘密 URL) */
export function parseRoute(loc = location) {
  const q = new URLSearchParams(loc.search), m = loc.pathname.match(/^\/screen\/([A-Za-z0-9]+)/);
  const hash = loc.hash.replace(/^#/, "").toUpperCase();
  const code = (m?.[1] ?? q.get("code") ?? (q.get("k") ? hash : "")).toUpperCase() || null;
  return { screen: !!m || q.has("screen"), code, server: q.get("server"), k: q.get("k") };
}

export function start({ createNet, root = document.getElementById("app"), autoConnect }) {
  apply();
  const route = parseRoute();
  if (route.k && route.code) { store.set(tokenKey(route.code), route.k); history.replaceState(null, "", `?code=${route.code}${route.server ? `&server=${route.server}` : ""}`); }
  root.innerHTML = `<header class="topbar"></header><main class="stage"></main><div class="fxlayer"></div><div class="conn" hidden>${D.text.reconnecting}</div><div class="toast" hidden></div>`;
  const $ = (s) => root.querySelector(s);
  const stage = $(".stage"), top = $(".topbar");
  const A = { route, net: null, st: null, pend: null, name: store.get("kachi.name") || "", root, screens: {}, cur: null, info: null };

  A.toast = (msg) => { const t = $(".toast"); t.textContent = msg; t.hidden = false; clearTimeout(A.toastT); A.toastT = setTimeout(() => (t.hidden = true), 2800); };
  const banner = createBanner($(".fxlayer"));

  // ---- 演出キューと state の保管 ----
  let waiters = [];
  const player = createCuePlayer({
    scenes: Object.fromEntries(Object.entries(scenes).map(([k, f]) => [k, (c, cx) => (k === "draw" || cx.bv ? f(c, cx) : cx.flush())])),
    now: () => A.net?.now() ?? Date.now(),
    ctx: () => ({
      get bv() { return A.screens.board?.bv; }, flush, showBoard: () => show("board"), banner, waitState,
      cur: () => A.st, pend: () => A.pend, me: A.net?.pid,
      mine: (id) => { const m = (A.pend ?? A.st)?.bracket?.matches.find((x) => x.id === id); return !!m && (m.a.pid === A.net.pid || m.b.pid === A.net.pid); },
      // 試合の音を鳴らしてよいか(規則は audible.js)。場面は flush のあとに呼ぶ
      audible(id) {
        const st = A.pend ?? A.st, m = st?.bracket?.matches.find((x) => x.id === id), pid = A.net?.pid;
        return audible({ target: id, mine: !!m && !!pid && (m.a.pid === pid || m.b.pid === pid), inMatch: isInMatch(st?.bracket?.matches, pid), viewing: A.screens.board?.viewing?.() ?? null });
      },
    }),
    onIdle: () => { flush(); A.screens.board?.bv.unmaskAll(); },
    onSkip: () => { A.screens.board?.bv.gFx.replaceChildren(); },
  });
  A.player = player;
  function flush() { if (A.pend) { const st = A.pend; A.pend = null; applyState(st); } }
  /** cue が state より先に着く(サーバーの決まり)ので、場面が「その cue の state」を待てるようにする */
  function waitState(seq = 0, ms = 350) {
    const have = () => (A.pend?.seq ?? A.st?.seq ?? -1) >= seq;
    return have() ? Promise.resolve(A.pend ?? A.st) : new Promise((r) => { const t = setTimeout(() => r(A.pend ?? A.st), ms); waiters.push(() => { if (have()) { clearTimeout(t); r(A.pend ?? A.st); return true; } }); });
  }
  let graceT = 0;
  function onState(raw) {
    const st = adaptState(raw);
    if (A.fresh) { A.fresh = false; player.floor = st.seq ?? 0; player.clear(); A.pend = null; return applyState(st); }
    if (st.phase === "lobby" && A.st?.phase !== "lobby") { player.skip(); A.pend = null; return applyState(st); } // 「もう一度」は演出を待たない
    A.pend = st;
    A.screens.board?.live(st); // 試合の中のゲーム表示は止めずにすぐ描く
    waiters = waiters.filter((f) => !f());
    clearTimeout(graceT);
    graceT = setTimeout(() => { if (!player.busy) flush(); }, D.cue.graceMs); // 同じ瞬間の cue を少し待つ
  }

  // ---- 画面 ----
  const makers = { entry: createEntry, anon: createAnon, lobby: createLobby, board: createBoard };
  function show(name) {
    if (A.cur === name) return A.screens[name];
    if (A.cur) { A.screens[A.cur]?.destroy?.(); delete A.screens[A.cur]; stage.replaceChildren(); }
    A.cur = name;
    const el = document.createElement("section");
    el.className = `screen s-${name}`;
    stage.appendChild(el);
    return (A.screens[name] = makers[name](el, A));
  }
  A.show = show;
  function applyState(st) {
    A.st = st;
    show(st.phase === "lobby" ? "lobby" : "board").update(st);
    renderTop();
  }
  A.message = (text) => { if (A.cur) { A.screens[A.cur]?.destroy?.(); delete A.screens[A.cur]; } A.cur = "msg"; stage.innerHTML = `<div class="entry"><p class="tag">${esc(text)}</p><a href="${location.pathname.startsWith("/screen/") ? "/" : location.pathname}${route.server ? `?server=${esc(route.server)}` : ""}">はじめに戻る</a></div>`; };

  function ensureNet() {
    if (A.net) return A.net;
    const net = (A.net = createNet({ code: route.code, server: route.server ?? undefined, name: A.name }));
    net.on("hello", () => { A.fresh = true; if (net.code) store.set("kachi.last", net.code); });
    net.on("state", onState);
    net.on("cue", (c) => player.push(c));
    net.on("err", (e) => A.toast(e.msg ?? e.code ?? "エラー"));
    net.on("status", (s) => { $(".conn").hidden = s !== "reconnecting"; });
    net.on("anon", (m) => { show("anon").update(m); renderTop(); });
    net.on("claim_pending", () => A.toast("ホストの承認を待っています"));
    net.on("claim_denied", () => A.toast("ホストに断られました"));
    net.on("kicked", () => { net.close(); store.set(tokenKey(net.code), null); A.message("ホストに外されました"); });
    net.on("gone", () => { store.set("kachi.last", null); store.set(tokenKey(net.code), null); A.message("この部屋は見つかりません(終わったか、コードがちがいます)"); $(".conn").hidden = true; });
    net.on("replaced", () => { net.close(); root.classList.add("replaced"); A.toast("別のタブで開かれました。このタブでは操作できません"); });
    return net;
  }
  A.connect = (patch = {}) => {
    if (patch.name) { A.name = patch.name; store.set("kachi.name", patch.name); }
    ensureNet().connect(patch);
  };
  /** 部屋を作る(ホストの PC のブラウザだけ) */
  A.createRoom = async (name, role) => {
    A.name = name; store.set("kachi.name", name);
    const code = await ensureNet().createRoom(name, role !== "spectator");
    route.code = code; history.replaceState(null, "", `?code=${code}${route.server ? `&server=${route.server}` : ""}`);
    A.connect({ code, name, role });
  };
  /** 大画面: 部屋が始まるまでは名前を持たない接続だと state が来ないので、ロビーの間は HTTP で見守る */
  async function bootScreen() {
    const net = ensureNet();
    for (;;) {
      const r = await net.room(route.code);
      if (!r) return A.message("この部屋は見つかりません");
      if (r.phase !== "lobby") break;
      A.message(`ロビー中(${r.count}人)。始まるとこの画面に表が出ます`);
      await new Promise((ok) => setTimeout(ok, 2000));
    }
    A.connect({ code: route.code, name: "大画面" });
  }

  // ---- 上の帯 ----
  function renderTop() {
    const st = A.st, you = st?.you;
    const spec = (st?.people ?? []).filter((p) => p.role === "out" || p.role === "spectator").length;
    const roleText = route.screen ? "大画面" : you?.isHost ? "ホスト" : you?.role === "out" ? "敗退" : you?.role === "spectator" ? "観戦中" : "";
    top.classList.toggle("inroom", !!st);
    top.innerHTML = `
      <div class="brand">${D.text.appName}</div>
      ${st ? `<button class="code" data-a="code" title="コードをコピー">${esc(st.code)}</button><span class="cnt">${st.people.filter((p) => p.role !== "spectator").length}人</span>${spec ? `<span class="cnt spec">${D.text.spectating(spec)}</span>` : ""}` : ""}
      ${roleText ? `<span class="role">${roleText}</span>` : ""}
      <span class="sp"></span>
      <button data-a="menu" aria-label="設定">⚙</button>`;
  }
  top.addEventListener("click", (e) => {
    const a = e.target.closest("[data-a]")?.dataset.a;
    if (a === "menu") toggleMenu();
    if (a === "code" && A.st) navigator.clipboard?.writeText(A.st.code).then(() => A.toast("コードをコピーしました"));
  });
  function toggleMenu() {
    let m = $(".menu");
    if (m) return m.remove();
    m = document.createElement("div");
    m.className = "menu";
    const host = A.st?.you?.isHost && A.st.phase === "running";
    m.innerHTML = `
      <label><input type="checkbox" data-s="sound" ${settings.sound ? "checked" : ""}> 音</label>
      <label><input type="checkbox" data-s="motion" ${settings.motion ? "checked" : ""}> 動き(オフで控えめ)</label>
      <label><input type="checkbox" data-s="dark" ${settings.dark ? "checked" : ""}> 暗い配色</label>
      <button data-s="skip">${host ? "演出をスキップ(全員の分は止まりません)" : "演出をスキップ"}</button>`;
    m.addEventListener("change", (e) => { const k = e.target.dataset.s; if (k) settings.set(k, e.target.checked); });
    m.addEventListener("click", (e) => { if (e.target.dataset.s === "skip") { player.skip(); m.remove(); } });
    root.appendChild(m);
  }
  renderTop();

  // ---- 開始 ----
  (async () => {
    A.info = await ensureNet().info();
    const saved = route.code && store.get(tokenKey(route.code));
    if (route.screen && route.code) bootScreen();
    else if (autoConnect || (route.code && saved && A.name)) A.connect({ code: route.code ?? undefined, name: A.name || undefined });
    else show("entry").update?.(null);
  })();
  return A;
}
