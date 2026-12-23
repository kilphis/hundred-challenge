// 通信。JSON テキストフレーム {t:...}。自動再接続・hb・token・未送信の入力の再送。通信の約束は PROTOCOL.md。
// mock_net.js は同じ口(createNet と、返す net の形)を持つ。切り替えは import 先の1行。
import { D } from "./defs.js";

const store = {
  get: (k) => { try { return localStorage.getItem(k); } catch { return null; } },
  set: (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch { /* 保存できなくても動く */ } },
};
export { store };
export const tokenKey = (code) => `kachi.token.${code}`;

const secure = () => location.protocol === "https:";
/** server: "" | "host:port" | "http(s)://…" | "ws(s)://…" → { ws: "ws://…", http: "http://…" }(末尾の / なし) */
export function bases(server) {
  if (!server) return { ws: `${secure() ? "wss" : "ws"}://${location.host}`, http: "" };
  if (/^wss?:\/\//.test(server)) return { ws: server.replace(/\/$/, ""), http: server.replace(/^ws/, "http").replace(/\/$/, "") };
  if (/^https?:\/\//.test(server)) return { ws: server.replace(/^http/, "ws").replace(/\/$/, ""), http: server.replace(/\/$/, "") };
  return { ws: `${secure() ? "wss" : "ws"}://${server}`, http: `${secure() ? "https" : "http"}://${server}` };
}

/**
 * o: { server, code, name }
 * net: on(type, fn) / info() / createRoom(name) / connect({name,code}) / sendIn(match, data) / host(op, extra) / claim(pid) / follow(match) / send(生のメッセージ) / close()
 *      status: "idle"|"connecting"|"open"|"reconnecting"|"closed"   now(): サーバー時刻(ms)
 * 受信の type: hello state cue err status anon replaced claim_pending claim_denied kicked gone(部屋が無い)
 */
export function createNet(o = {}) {
  const handlers = {};
  const net = {
    status: "idle", offset: 0, pid: null, token: null, code: o.code ?? null, isHost: false, role: null, lastSeq: 0, name: o.name ?? null,
    on(t, f) { (handlers[t] ||= []).push(f); return net; },
    now: () => Date.now() + net.offset,
  };
  const emit = (t, ...a) => (handlers[t] || []).forEach((f) => f(...a));
  const B = () => bases(o.server ?? window.CONFIG?.server);
  let ws = null, tries = 0, hb = null, retryT = null, closedByUs = false, outbox = [], opened = false, lastDrop = null;

  const setStatus = (s) => { if (net.status !== s) { net.status = s; emit("status", s); } };
  const raw = (m) => { if (ws && ws.readyState === 1) { ws.send(JSON.stringify(m)); return true; } return false; };
  /** 画面の状態(裏に回っているか・回線があるか)。ホストが接続待ちの原因を見分ける材料 */
  const beat = () => raw({ t: "hb", vis: document.hidden ? "hidden" : "visible", on: navigator.onLine });
  const sync = (now) => { if (Number.isFinite(now)) { const off = now - Date.now(); if (net.offset === 0 || off > net.offset) net.offset = off; } };

  net.info = async () => { try { return await (await fetch(`${B().http}/api/info`)).json(); } catch { return { isHost: false }; } };
  net.room = async (code) => { try { const r = await fetch(`${B().http}/api/rooms/${encodeURIComponent(code)}`); return r.ok ? await r.json() : null; } catch { return null; } };
  /** 部屋を作る(ホストの PC のブラウザだけ)。token を保存し、code を返す */
  net.createRoom = async (name, play = true) => {
    const r = await fetch(`${B().http}/api/rooms`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ name, play }) });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error(j.err === "host_only" ? "部屋を作れるのは、ホストの PC のブラウザだけです" : "部屋を作れませんでした");
    store.set(tokenKey(j.code), j.token); net.code = j.code; net.token = j.token;
    return j.code;
  };

  function open() {
    clearTimeout(retryT);
    if (ws) { ws.onclose = ws.onmessage = ws.onopen = ws.onerror = null; try { ws.close(); } catch { /* 閉じ済み */ } }
    const sock = (ws = new WebSocket(`${B().ws}/ws?code=${encodeURIComponent(net.code)}`));
    sock.onopen = () => {
      tries = 0;
      opened = true;
      // token があるときは名前を送らない(古い token なら anon が返り、「これは私」か新規参加を選べる)
      const tok = net.token || store.get(tokenKey(net.code)) || undefined;
      raw({ t: "hi", token: tok, name: tok ? undefined : net.name || undefined, role: tok ? undefined : net.wishRole || undefined });
      clearInterval(hb);
      hb = setInterval(beat, D.net.hbMs);
    };
    sock.onmessage = (e) => { try { onMsg(JSON.parse(e.data)); } catch { /* 壊れた枠は捨てる */ } };
    sock.onclose = (e) => {
      clearInterval(hb);
      if (opened && !closedByUs && !lastDrop) lastDrop = { code: e?.code ?? -1, hidden: document.hidden, on: navigator.onLine, at: Date.now() };
      if (closedByUs) return setStatus("closed");
      setStatus("reconnecting");
      const again = () => { retryT = setTimeout(open, D.net.retryMs[Math.min(tries++, D.net.retryMs.length - 1)]); };
      // 一度もつながらないまま切れた: 部屋が無いなら、待たずに知らせる
      if (!opened) net.room(net.code).then((r) => (r || net.status === "closed" ? again() : (closedByUs = true, setStatus("closed"), emit("gone"))));
      else again();
    };
    sock.onerror = () => { /* onclose が続く */ };
  }

  function onMsg(m) {
    if (m.t === "hello") {
      net.pid = m.pid; net.role = m.role; net.isHost = !!m.isHost; net.lastSeq = 0;
      sync(m.now);
      if (m.token) { net.token = m.token; store.set(tokenKey(net.code), m.token); }
      setStatus("open");
      beat();
      // つなぎ直せたら、切れていたときの様子を教える(切れた瞬間の画面は送れないので、戻ってから)
      if (lastDrop) { raw({ t: "diag", code: lastDrop.code, hidden: lastDrop.hidden, on: lastDrop.on, ms: Date.now() - lastDrop.at }); lastDrop = null; }
      outbox.forEach((x) => raw(x)); // 再送(冪等。古い n はサーバーが無視する)
      emit("hello", m);
    } else if (m.t === "state") {
      sync(m.now);
      net.lastSeq = m.seq ?? net.lastSeq;
      if (m.you) { net.role = m.you.role; net.isHost = !!m.you.isHost; }
      pruneOutbox(m);
      emit("state", m);
    } else emit(m.t, m);
  }
  // 入力は、試合が終わった・n が進んだら捨てる
  function pruneOutbox(st) {
    if (!outbox.length) return;
    const games = new Map((st.bracket?.matches ?? []).filter((x) => x.game).map((x) => [x.id, x.game]));
    outbox = outbox.filter((x) => games.get(x.match)?.n === x.data.n);
  }

  net.connect = (patch = {}) => {
    if (patch.name) net.name = patch.name;
    if (patch.code) net.code = patch.code;
    if (patch.role) net.wishRole = patch.role; // 入室のときの希望("player" | "spectator")。token があれば使わない
    closedByUs = false; opened = false; setStatus("connecting"); open();
  };
  /** data に n(何回目の出し直しか)を入れて渡す */
  net.sendIn = (match, data) => { const m = { t: "in", match, data }; outbox.push(m); raw(m); };
  net.host = (op, extra = {}) => { if (!raw({ t: "host", op, ...extra })) emit("err", { code: "offline", msg: "つながっていません" }); };
  /** ロビーで参加者 ⇄ 観戦者を切り替える(抽選のあとはサーバーが断る) */
  net.setRole = (role) => raw({ t: "setrole", role });
  net.claim = (pid) => raw({ t: "claim", pid });
  net.follow = (match) => raw({ t: "follow", match });
  net.send = (m) => raw(m); // 生の1メッセージ(待機中の学習の {"t":"study"} など。返事は net.on("study", fn))
  net.close = () => { closedByUs = true; clearInterval(hb); clearTimeout(retryT); if (ws) ws.close(); setStatus("closed"); };
  window.addEventListener("online", beat); window.addEventListener("offline", beat);
  document.addEventListener("visibilitychange", () => {
    beat();
    if (!document.hidden && net.status === "reconnecting") { clearTimeout(retryT); tries = 0; open(); }
  });
  return net;
}
