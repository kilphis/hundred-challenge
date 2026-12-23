// 場面の絵(SVG の文字列)。day39 の SceneArt.swift(背景・魔法使い)と SceneParts.swift(玉・HP)の写し。
// 純関数: テーマ名などを受け取って SVG の断片を返すだけで、DOM もサーバーも知らない。色・座標は make10_scene_defs.js。
import { SD } from "./make10_scene_defs.js";

const { LX, RX, footY, w: W, bgH: H } = SD;
const circle = (cx, cy, r, fill, extra = "") => `<circle cx="${cx}" cy="${cy}" r="${r}" fill="${fill}" ${extra}/>`;
const ellipse = (cx, cy, rx, ry, fill, extra = "") => `<ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="${fill}" ${extra}/>`;
const path = (d, fill, extra = "") => `<path d="${d}" fill="${fill}" ${extra}/>`;

const SHADOW_PAPER = `style="filter:drop-shadow(0 4px 3px rgba(90,58,26,.35))"`;

function night() {
  let seed = 7;
  const rnd = () => { seed = (seed * 9301 + 49297) % 233280; return seed / 233280; };
  let stars = "";
  for (let i = 0; i < 70; i++) { const x = rnd() * W, y = rnd() * 330, r = 0.6 + rnd() * 1.6, o = 0.3 + rnd() * 0.7; stars += circle(x.toFixed(1), y.toFixed(1), r.toFixed(2), "#fff", `opacity="${o.toFixed(2)}"`); }
  const stands = [LX, RX].map((x) => ellipse(x, footY + 14, 130, 22, "#3a3460") + ellipse(x, footY + 8, 130, 20, "#5b5490")).join("");
  return `<defs><linearGradient id="m10g-night" x1="0" y1="0" x2="0" y2="${H}" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#070b24"/><stop offset=".6" stop-color="#26185e"/><stop offset="1" stop-color="#5a2a7a"/></linearGradient></defs>
    <rect width="${W}" height="${H}" fill="url(#m10g-night)"/>${stars}${circle(450, 90, 38, "#f4efd0", 'opacity=".9"')}${circle(465, 82, 34, "#26185e")}${stands}`;
}

function paper() {
  const far = "M0 330 Q150 250 300 320 Q450 390 600 300 Q750 210 900 320 L900 560 L0 560 Z";
  const near = "M0 400 Q200 340 400 395 Q600 450 900 380 L900 560 L0 560 Z";
  const stands = [LX, RX].map((x) => ellipse(x, footY + 12, 105, 16, "#6e9a6a", SHADOW_PAPER)).join("");
  return `<rect width="${W}" height="${H}" fill="#f6e7c4"/>${circle(450, 150, 90, "#fbd27a", SHADOW_PAPER)}${path(far, "#cfd9a0", SHADOW_PAPER)}${path(near, "#9fc18a", SHADOW_PAPER)}${stands}`;
}

function neon() {
  let grid = "";
  for (let x = 0; x <= W; x += 45) grid += `M${x} 0V${H}`;
  for (let y = 0; y <= H; y += 45) grid += `M0 ${y}H${W}`;
  return `<rect width="${W}" height="${H}" fill="#07070f"/><path d="${grid}" stroke="#1a1a3a" stroke-width="1" fill="none"/>
    <path d="M0 ${footY + 12}H${W}" stroke="#2a2a5a" stroke-width="1.5"/><path d="M450 60V${footY + 12}" stroke="#2a2a5a" stroke-width="1" stroke-dasharray="4 8"/>`;
}

function ink() {
  const far = "M0 360 Q120 230 240 330 Q330 270 420 340 Q540 230 660 330 Q780 260 900 340 L900 470 L0 470 Z";
  const near = "M0 400 Q200 340 380 400 Q600 330 900 400 L900 470 L0 470 Z";
  return `<defs><linearGradient id="m10g-ink" x1="0" y1="0" x2="0" y2="${H}" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#f3ecdc"/><stop offset="1" stop-color="#e4dac4"/></linearGradient>
    <linearGradient id="m10g-ink-far" x1="0" y1="250" x2="0" y2="470" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#1d1b1a" stop-opacity=".35"/><stop offset="1" stop-color="#1d1b1a" stop-opacity="0"/></linearGradient></defs>
    <rect width="${W}" height="${H}" fill="url(#m10g-ink)"/>${circle(450, 170, 75, "#c8352b", 'opacity=".85"')}${path(far, "url(#m10g-ink-far)")}${path(near, "#1d1b1a", 'opacity=".12"')}`;
}

export const background = (theme) => ({ night, paper, neon, ink })[theme]();

/** 魔法使い1人(右向きを描いて、flip=-1 で左右反転)。st = defs の wiz.me / wiz.foe */
export function wizard(theme, st, cx, flip) {
  const nf = !!st.noFill, lw = st.sw ?? 0;
  const line = st.stroke ? `stroke="${st.stroke}" stroke-width="${lw}" stroke-linecap="round" stroke-linejoin="round"` : "";
  const paint = (el, fill) => el.replace("/>", ` fill="${nf ? "none" : fill}" ${line}/>`);
  const P = (d, fill) => paint(`<path d="${d}"/>`, fill);
  const E = (cx_, cy, rx, ry, fill) => paint(`<ellipse cx="${cx_}" cy="${cy}" rx="${rx}" ry="${ry}"/>`, fill);
  const seg = (a, b, c, wd) => `<path d="M${a} L${b}" stroke="${c}" stroke-width="${wd}" stroke-linecap="round" fill="none"/>`;
  const eyes = [6, 14].map((x) => circle(x, 226, 1.8, st.eye)).join("");
  const tip = nf ? `<circle cx="71" cy="190" r="9" fill="none" stroke="${st.orb}" stroke-width="2.5"/>` : circle(71, 190, 9, st.orb);
  const glow = theme === "neon" ? `drop-shadow(0 0 5px ${st.orb})` : theme === "paper" ? "drop-shadow(0 4px 3px rgba(0,0,0,.3))" : "none";
  return `<g class="wiz" transform="translate(${cx} 0) scale(${flip} 1)" style="filter:${glow}">
    ${P(`M-58 ${footY} L-34 262 Q0 244 34 262 L58 ${footY} Q0 ${footY + 12} -58 ${footY} Z`, st.robe)}
    ${P("M-34 262 Q0 244 34 262 L30 276 Q0 262 -30 276 Z", st.trim)}
    <path d="M-16 246 Q0 330 6 ${footY - 20}" stroke="${st.trim}" stroke-opacity=".7" stroke-width="${nf ? 1.5 : 3}" fill="none"/>
    ${P("M-16 244 Q-4 300 0 318 Q4 300 16 244 Z", st.beard)}${E(0, 228, 19, 19, st.skin)}${eyes}${E(0, 214, 46, 9, st.hat)}
    ${P("M-27 212 Q-12 160 14 116 Q24 130 20 150 Q27 180 27 212 Z", st.hat)}
    <path d="M-27 206 Q0 214 27 206" stroke="${st.trim}" stroke-width="${nf ? 1.5 : 4}" fill="none"/>
    ${seg("28 276", "72 248", st.stroke ?? st.robe, nf ? 2 : 9)}${seg("72 196", `80 ${footY + 4}`, st.staff, nf ? 2.5 : 5)}${tip}</g>`;
}

/** 数の玉(原点が中心。80×80 の枠)。side は "me"(左の魔法使い)か "foe"。text は "7" "7/3" "10" */
export function orb(theme, side, text, st) {
  const me = side === "me", c = me ? st.me : st.foe, t = text.length;
  const k = SD.textScale[Math.min(t, SD.textScale.length - 1)];
  const txt = (size, weight, fill) => `<text y="0" dy=".36em" text-anchor="middle" font-size="${(size * k).toFixed(1)}" font-weight="${weight}" fill="${fill}">${text}</text>`;
  if (theme === "night") {
    const g = me ? ["#fff6c8", "#ffd35a", "#e0a020"] : ["#e6fffb", "#8be8dc", "#3fb5a8"];
    return `<defs><radialGradient id="m10o-${side}"><stop offset="0" stop-color="${g[0]}"/><stop offset=".55" stop-color="${g[1]}"/><stop offset="1" stop-color="${g[2]}"/></radialGradient></defs>
      ${circle(0, 0, 36, c, 'opacity=".25"')}${circle(0, 0, 27, `url(#m10o-${side})`, `stroke="${me ? "#fff2b0" : "#e6fffb"}" stroke-width="2"`)}${txt(32, 700, "#2a1d00")}`;
  }
  if (theme === "paper") return `<g style="filter:drop-shadow(0 4px 3px rgba(0,0,0,.3))">${circle(0, 0, 31, c)}${circle(0, 0, 24, "#fff8e6")}</g>${txt(36, 900, "#4a2a1a")}`;
  if (theme === "neon") return `<g style="filter:drop-shadow(0 0 5px ${c})">${circle(0, 0, 29, "none", `stroke="${c}" stroke-width="2.5"`)}${circle(0, 0, 35, "none", `stroke="${c}" stroke-opacity=".7" stroke-dasharray="3 7"`)}${txt(32, 700, c)}</g>`;
  return `${circle(0, 0, 30, "#f6efe0", 'opacity=".85"')}<circle r="30" fill="none" stroke="#1d1b1a" stroke-opacity=".88" stroke-width="5" stroke-linecap="round" pathLength="100" stroke-dasharray="89 100" transform="rotate(-75.6)"/>${txt(34, 800, me ? "#1d1b1a" : "#5a5550")}`;
}

/** HP の1つ(26×26 の枠、原点が左上。ネオンは 44×9)。off と on を重ね、on の不透明度で切り替える */
export function pip(theme, side, st) {
  const c = side === "me" ? st.me : st.foe;
  if (theme === "night") {
    const h = (fill, stroke) => `<path d="M13 24 C-3 12 3 -1 13 7 C23 -1 29 12 13 24 Z" fill="${fill}" stroke="${stroke}" stroke-width="2"/>`;
    return { w: 26, off: h("none", "#ffb3c4"), on: h("#ff6b8a", "#ff6b8a") };
  }
  if (theme === "paper") return { w: 26, off: `<rect width="26" height="26" rx="8" fill="#d8c9a8"/>`, on: `<rect width="26" height="26" rx="8" fill="#e8493a" style="filter:drop-shadow(0 3px 3px rgba(0,0,0,.3))"/>` };
  if (theme === "neon") return { w: 44, off: `<rect width="44" height="9" fill="none" stroke="${c}" stroke-width="1.5" opacity=".5"/>`, on: `<rect width="44" height="9" fill="${c}" stroke="${c}" stroke-width="1.5" style="filter:drop-shadow(0 0 4px ${c})"/>` };
  return { w: 26, off: `<rect width="26" height="26" rx="3" fill="none" stroke="#c8352b" stroke-width="2" opacity=".3"/>`, on: `<rect width="26" height="26" rx="3" fill="#c8352b" stroke="#c8352b" stroke-width="2"/><path d="M13 7V19M7 13H19" stroke="#f6efe0" stroke-width="3" stroke-linecap="round"/>` };
}
