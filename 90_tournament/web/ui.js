// 画面部品の小さな道具(HTML 文字列を作る・コピー)。
import { colorOf, initialOf } from "./defs.js";

export const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

/** 色つきの丸+頭文字(札のミニ版) */
export const dot = (p, cls = "") => `<span class="dot ${cls}" style="background:${colorOf(p)}">${esc(initialOf(p?.name))}</span>`;
export const chip = (p, cls = "") => `<span class="pchip ${cls}">${dot(p)}<span>${esc(p?.name ?? "?")}</span></span>`;

export async function copyText(text) {
  try { await navigator.clipboard.writeText(text); return true; } catch {
    const t = document.createElement("textarea"); t.value = text; document.body.appendChild(t); t.select();
    let ok = false; try { ok = document.execCommand("copy"); } catch { /* 失敗 */ }
    t.remove(); return ok;
  }
}

export const byPid = (people) => new Map((people ?? []).map((p) => [p.pid, p]));
export const countBy = (people, f) => (people ?? []).filter(f).length;
