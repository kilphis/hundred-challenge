// 拡張の外(ふつうのタブ)でゲートページを開いたときの、仮の chrome。開発モードの土台。
// 背景の中身(background.gleam)もこのページの中で動くので、状態機械は本物がそのまま走る。
//   storage → localStorage / alarms → setTimeout / メッセージ → ページ内の受け手へ直送
//   DNR・タブ・バッジ → 何もしない(画面下の #dev-info に出すだけ)
//
// URL のつまみ(拡張の中では効かない):
//   ?mock=idle|open|locked|review  … 状態(と記録)を作り直してから始める。review=待機+前回の振り返りが未記入
//   ?fast=1 / ?fast=0       … 1分=1秒 にする / 戻す(storage の "dev" に書く)

const PREFIX = "x_gate_dev:";
const ID = "x-gate-dev-shim";

export function makeShim() {
  const listeners = { message: [], alarm: [], storage: [] };
  const read = (k) => {
    const raw = localStorage.getItem(PREFIX + k);
    return raw === null ? undefined : JSON.parse(raw);
  };
  const write = (k, v) => localStorage.setItem(PREFIX + k, JSON.stringify(v));
  const info = { badge: "", rule: "?", alarm: "-" };
  const show = () => {
    const el = document.getElementById("dev-info");
    if (el) el.textContent = `[dev] バッジ「${info.badge}」 / 横取り: ${info.rule} / 次の起床: ${info.alarm}`;
  };

  applyMock(read, write);

  let alarmTimer = null;
  return {
    runtime: {
      id: ID,
      lastError: undefined,
      getURL: (path) => new URL(path, location.href).href,
      sendMessage(msg, cb) {
        setTimeout(() => {
          for (const listener of listeners.message) {
            if (listener(msg, { id: ID }, (reply) => cb(reply)) === true) return;
          }
          cb(undefined);
        }, 0);
      },
      onMessage: { addListener: (f) => listeners.message.push(f) },
      onStartup: { addListener() {} },
      onInstalled: { addListener() {} },
    },
    storage: {
      local: {
        get(keys, cb) {
          const out = {};
          for (const k of keys) if (read(k) !== undefined) out[k] = read(k);
          setTimeout(() => cb(out), 0);
        },
        set(obj, cb) {
          for (const [k, v] of Object.entries(obj)) write(k, v);
          setTimeout(() => {
            cb?.();
            listeners.storage.forEach((f) => f({}, "local"));
          }, 0);
        },
      },
      onChanged: { addListener: (f) => listeners.storage.push(f) },
    },
    alarms: {
      create(_name, { when }) {
        clearTimeout(alarmTimer);
        info.alarm = new Date(when).toLocaleTimeString();
        show();
        alarmTimer = setTimeout(() => listeners.alarm.forEach((f) => f()), Math.max(0, when - Date.now()));
      },
      clear() {
        clearTimeout(alarmTimer);
        info.alarm = "-";
        show();
      },
      onAlarm: { addListener: (f) => listeners.alarm.push(f) },
    },
    action: {
      setBadgeText({ text }) {
        info.badge = text;
        show();
      },
      setBadgeBackgroundColor() {},
    },
    declarativeNetRequest: {
      updateDynamicRules({ addRules }, cb) {
        info.rule = addRules?.length ? "ブロック中(x.com はゲートへ)" : "なし(素通し)";
        show();
        setTimeout(() => cb?.(), 0);
      },
    },
    tabs: { query: (_q, cb) => setTimeout(() => cb([]), 0), update: () => {} },
  };
}

function applyMock(read, write) {
  const q = new URLSearchParams(location.search);
  const fast = q.get("fast");
  if (fast === "1") write("dev", { minute_ms: 1000 });
  if (fast === "0") localStorage.removeItem(PREFIX + "dev");
  const minute = read("dev")?.minute_ms ?? 60_000;
  const now = Date.now();
  switch (q.get("mock")) {
    case "idle":
      localStorage.removeItem(PREFIX + "state");
      localStorage.removeItem(PREFIX + "log");
      break;
    case "review": // 待機だが、前回のふり返りが未記入
      localStorage.removeItem(PREFIX + "state");
      write("log", [{ at: now - 40 * minute, purpose: "調べもの", minutes: 5 }]);
      break;
    case "open":
      write("state", { kind: "allowed", until: now + 7 * minute, purpose: "調べもの" });
      write("log", [{ at: now, purpose: "調べもの", minutes: 7 }]);
      break;
    case "locked":
      write("state", { kind: "locked", until: now + 20 * minute });
      write("log", [{ at: now - 15 * minute, purpose: "調べもの", minutes: 5 }]);
      break;
  }
}
