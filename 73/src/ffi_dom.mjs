// ゲートページの DOM を触る橋渡し。id で要素を指す。
// 絵は classic script の art/dotp_engine.js / dotp_defs.js / dotp_char.js(DP・drawGirl)を使う。
// build.sh が dist/*/ の直下にコピーする。

import { is_extension } from "./ffi_chrome.mjs";

const $ = (id) => document.getElementById(id);

export const search = () => location.search;
export const set_text = (id, text) => void ($(id) && ($(id).textContent = text));
export const set_hidden = (id, hidden) => void ($(id) && ($(id).hidden = hidden));
export const set_disabled = (id, disabled) => void ($(id) && ($(id).disabled = disabled));
export const set_value = (id, v) => void ($(id) && ($(id).value = v));
export const get_value = (id) => $(id)?.value ?? "";
export const set_title = (text) => void (document.title = text);
export const after = (ms, cb) => void setTimeout(() => cb(), ms);

// 同じ要素に何度つなぎ直しても重ならないよう、addEventListener ではなく代入で
export const on_click = (id, cb) => void ($(id).onclick = () => cb());
export const on_input = (id, cb) => void ($(id).oninput = () => cb());
export const on_blur = (id, cb) => void ($(id).onblur = () => cb());
export const clock = () =>
  new Date().toLocaleTimeString("ja-JP", { hour: "2-digit", minute: "2-digit" });

// key ごとに、最後の呼び出しから ms 経ったら1回だけ cb(打ち終わりの保存用)
const timers = new Map();
export function debounce(key, ms, cb) {
  clearTimeout(timers.get(key));
  timers.set(key, setTimeout(() => cb(), ms));
}

export const on_submit = (id, cb) =>
  void ($(id).onsubmit = (e) => {
    e.preventDefault();
    cb();
  });

// 「何分?」のボタン。選んだ分は dataset に持つ(作り直しても残る)
export function set_choices(id, choicesJson, onPick) {
  const box = $(id);
  const picked = Number(box.dataset.picked || 0);
  box.replaceChildren(
    ...JSON.parse(choicesJson).map((m) => {
      const b = document.createElement("button");
      b.type = "button";
      b.textContent = `${m}分`;
      b.className = m === picked ? "pick on" : "pick";
      b.onclick = () => {
        box.dataset.picked = String(m);
        for (const c of box.children) c.classList.toggle("on", c === b);
        onPick(m);
      };
      return b;
    }),
  );
}
export const picked_minutes = (id) => Number($(id).dataset.picked || 0);

// 娘を描く。ドット絵(64×114)を整数倍に拡大して canvas へ
// 拡大率(--girl-scale)とポーズ(--girl-pose)はテーマの CSS が決める。無ければ引数の値
export function render_girl(id, hair, outfit, face, pose, fallback) {
  if (typeof drawGirl === "undefined" || typeof DP === "undefined") return;
  const cv = $(id);
  const cssPose = getComputedStyle(cv).getPropertyValue("--girl-pose").trim();
  const src = DP.toCanvas(drawGirl(hair, outfit, face, cssPose || pose));
  const scale = parseInt(getComputedStyle(cv).getPropertyValue("--girl-scale"), 10) || fallback;
  cv.width = src.width * scale;
  cv.height = src.height * scale;
  const g = cv.getContext("2d");
  g.imageSmoothingEnabled = false;
  g.drawImage(src, 0, 0, cv.width, cv.height);
  cv.dataset.face = face;
}

// 元の行き先へ。拡張の外(開発モード)では移動せず、行き先を画面に出すだけ
export function go(url) {
  if (is_extension()) {
    location.replace(url);
  } else {
    const el = $("dev-nav");
    if (el) {
      el.hidden = false;
      el.textContent = `[dev] 拡張の中ならここで移動: ${url}`;
    }
  }
}
