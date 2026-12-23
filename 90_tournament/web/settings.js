// 画面側の設定(音・動き・暗い配色)。localStorage に保存。prefers-reduced-motion も見る。
import { store } from "./net.js";

const KEY = "kachi.settings";
const reduced = () => typeof matchMedia === "function" && matchMedia("(prefers-reduced-motion: reduce)").matches;
let s = { sound: true, motion: !reduced(), dark: false };
try { s = { ...s, ...JSON.parse(store.get(KEY) || "{}") }; } catch { /* 初期値のまま */ }
const subs = [];

export const settings = {
  get sound() { return s.sound; },
  get motion() { return s.motion; },
  get dark() { return s.dark; },
  set(k, v) { s[k] = v; store.set(KEY, JSON.stringify(s)); apply(); subs.forEach((f) => f(k, v)); },
  on(f) { subs.push(f); },
};
export function apply() {
  document.documentElement.dataset.theme = s.dark ? "dark" : "light";
  document.documentElement.classList.toggle("calm", !settings.motion);
}
