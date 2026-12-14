// chrome.* を呼ぶのはこのファイルだけ(Gleam からは chrome.gleam 経由)。
// 値は文字列・数・真偽・関数だけで受け渡す(Gleam の List や Result を JS に持ち込まない)。
// 拡張の外(開発モード)では ffi_shim.mjs の仮の chrome に差し替わる。

import { makeShim } from "./ffi_shim.mjs";

const real = globalThis.chrome?.runtime?.id ? globalThis.chrome : null;
const api = real ?? makeShim();

export const is_extension = () => real !== null;
export const now = () => Date.now();
export const hour_of_day = () => new Date().getHours();

// chrome.runtime.lastError を読んで「未確認エラー」の警告を出さない
const settle = (next) => (...args) => {
  const err = api.runtime.lastError;
  if (err) console.warn("[x_gate]", err.message);
  next(...args);
};

// ---- 直列化: 背景の仕事は1つずつ。起動時の tick とメッセージが入れ違いにならないように ----
let queue = Promise.resolve();
export function serial(job) {
  queue = queue.then(
    () =>
      new Promise((resolve) => {
        try {
          job(() => resolve());
        } catch (e) {
          console.error("[x_gate]", e);
          resolve();
        }
      }),
  );
}

// ---- storage.local(Gleam には JSON 文字列で渡す) ----
const asText = (v) => (typeof v === "string" ? v : v == null ? "" : JSON.stringify(v));

export function storage_get(key, next) {
  api.storage.local.get([key], settle((r) => next(asText(r?.[key]))));
}

export function storage_set(key, value, next) {
  api.storage.local.set({ [key]: value }, settle(() => next()));
}

export function log_append(entry, limit, next) {
  api.storage.local.get(["log"], settle((r) => {
    const log = Array.isArray(r?.log) ? r.log : [];
    log.push(JSON.parse(entry));
    api.storage.local.set({ log: log.slice(-limit) }, settle(() => next()));
  }));
}

// ログのうち at が一致する1件に、振り返りを書く(なければ何もしない)
export function log_reflect(at, text, next) {
  api.storage.local.get(["log"], settle((r) => {
    const log = Array.isArray(r?.log) ? r.log : [];
    const entry = log.find((e) => e.at === at);
    if (!entry) return next();
    entry.reflection = text;
    api.storage.local.set({ log }, settle(() => next()));
  }));
}

export function on_storage_change(cb) {
  api.storage.onChanged.addListener(() => cb());
}

// ---- 横取りルール(declarativeNetRequest の動的ルール1本) ----
const gateUrl = () => api.runtime.getURL("gate.html");

export function block_on(domainsCsv, ruleId, next) {
  api.declarativeNetRequest.updateDynamicRules(
    {
      removeRuleIds: [ruleId],
      addRules: [
        {
          id: ruleId,
          priority: 1,
          action: {
            type: "redirect",
            redirect: { regexSubstitution: gateUrl() + "?to=\\1" },
          },
          condition: {
            regexFilter: "^(https?://.*)$",
            requestDomains: domainsCsv.split(","),
            resourceTypes: ["main_frame"],
          },
        },
      ],
    },
    settle(() => next()),
  );
}

export function block_off(ruleId, next) {
  api.declarativeNetRequest.updateDynamicRules({ removeRuleIds: [ruleId] }, settle(() => next()));
}

// ---- アラーム・バッジ・タブ ----
export function set_alarm(at) {
  api.alarms.create("gate", { when: at });
}
export function clear_alarm() {
  api.alarms.clear("gate");
}
export function on_alarm(cb) {
  api.alarms.onAlarm.addListener(() => cb());
}

export function set_badge(text, alert) {
  api.action.setBadgeText({ text });
  api.action.setBadgeBackgroundColor({ color: alert ? "#b8372c" : "#2c7a4f" });
}

// 開いている対象ドメインのタブを、全部ゲートへ飛ばす
export function kick_tabs(domainsCsv, next) {
  const patterns = domainsCsv.split(",").flatMap((d) => [`*://${d}/*`, `*://*.${d}/*`]);
  api.tabs.query({ url: patterns }, settle((tabs) => {
    for (const tab of tabs ?? []) {
      api.tabs.update(tab.id, { url: gateUrl() + "?to=" + tab.url }, settle(() => {}));
    }
    next();
  }));
}

// 保険: 横取りルールを通らずに対象ドメインへ入ろうとしたタブをゲートへ飛ばす。
// ルールは「ネットワークに出る要求」にだけ効くので、Service Worker が返すページ(x.com は自前の SW を持つ)や
// アドレスバーの先読みは素通りする。webNavigation はそれでも発火する。
export function on_navigate(cb) {
  api.webNavigation?.onBeforeNavigate.addListener((d) => {
    if (d.frameId === 0) cb(d.tabId, d.url);
  });
}
export function kick_url(tabId, url, domainsCsv, next) {
  let host = "";
  try { host = new URL(url).hostname; } catch { return next(); }
  const hit = domainsCsv.split(",").some((d) => host === d || host.endsWith("." + d));
  if (!hit) return next();
  api.tabs.update(tabId, { url: gateUrl() + "?to=" + url }, settle(() => next()));
}

// ---- メッセージ(中身は JSON 文字列。同じ拡張の中からだけ受ける) ----
export function on_message(handler) {
  api.runtime.onMessage.addListener((msg, sender, sendResponse) => {
    if (typeof msg !== "string" || sender?.id !== api.runtime.id) return false;
    handler(msg, (reply) => sendResponse(reply));
    return true; // 非同期で答える
  });
}

export function send_message(raw, next) {
  api.runtime.sendMessage(raw, settle((reply) => next(typeof reply === "string" ? reply : "")));
}

// ブラウザ起動・拡張の導入/更新のとき
export function on_wake(cb) {
  api.runtime.onStartup?.addListener(() => cb());
  api.runtime.onInstalled?.addListener(() => cb());
}

// 拡張の中のファイルを文字列で読む(セリフなど)
export function fetch_text(path, next) {
  fetch(api.runtime.getURL(path))
    .then((r) => (r.ok ? r.text() : ""))
    .catch(() => "")
    .then((text) => next(text));
}
