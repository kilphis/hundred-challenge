// 効果音(WebAudio で合成。音声ファイルは持たない)と振動。最初の操作で unlock() する。
import { D } from "./defs.js";
import { settings } from "./settings.js";

let ac = null, out = null;
export function unlock() {
  if (!ac) {
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    ac = new AC(); out = ac.createGain(); out.gain.value = D.sfx.master; out.connect(ac.destination);
  }
  if (ac.state === "suspended") ac.resume();
}
const T0 = () => ac.currentTime;
function tone({ f, to, dur = 0.12, type = "sine", vol = 0.3, at = 0, atk = 0.005 }) {
  const t = T0() + at, o = ac.createOscillator(), g = ac.createGain();
  o.type = type; o.frequency.setValueAtTime(f, t);
  if (to) o.frequency.exponentialRampToValueAtTime(to, t + dur);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + atk); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  o.connect(g); g.connect(out); o.start(t); o.stop(t + dur + 0.03);
}
function noise({ dur = 0.15, f0 = 800, f1 = f0, q = 1, vol = 0.25, at = 0 }) {
  const t = T0() + at, n = Math.floor(ac.sampleRate * dur), buf = ac.createBuffer(1, n, ac.sampleRate), d = buf.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1;
  const s = ac.createBufferSource(), flt = ac.createBiquadFilter(), g = ac.createGain();
  s.buffer = buf; flt.type = "bandpass"; flt.Q.value = q;
  flt.frequency.setValueAtTime(f0, t); flt.frequency.exponentialRampToValueAtTime(f1, t + dur);
  g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  s.connect(flt); flt.connect(g); g.connect(out); s.start(t);
}
const notes = (arr, step = 0.09, o = {}) => arr.forEach((f, i) => tone({ f, at: i * step, dur: 0.22, type: "triangle", vol: 0.28, ...o }));
const C5 = 523.25, E5 = 659.25, G5 = 783.99, C6 = 1046.5;

const recipes = {
  join: () => tone({ f: 700, to: 1100, dur: 0.1, vol: 0.2 }),
  drop: () => { tone({ f: 320, to: 120, dur: 0.16, type: "triangle", vol: 0.35 }); noise({ dur: 0.05, f0: 2400, vol: 0.12 }); },
  pick: () => tone({ f: 620, dur: 0.06, type: "triangle", vol: 0.2 }),
  lock: () => { tone({ f: 500, dur: 0.08, type: "square", vol: 0.12 }); tone({ f: 750, dur: 0.12, type: "square", vol: 0.12, at: 0.07 }); },
  tick: () => tone({ f: 1000, dur: 0.04, type: "square", vol: 0.08 }),
  start: () => { tone({ f: 150, to: 70, dur: 0.18, vol: 0.5 }); tone({ f: 150, to: 70, dur: 0.18, vol: 0.5, at: 0.14 }); noise({ dur: 0.1, f0: 3000, vol: 0.08, at: 0.14 }); },
  reveal: () => { tone({ f: 130, to: 50, dur: 0.28, vol: 0.55 }); noise({ dur: 0.18, f0: 1800, f1: 400, vol: 0.28 }); },
  win: () => notes([C5, E5, G5, C6], 0.08),
  lose: () => tone({ f: 420, to: 130, dur: 0.45, type: "sawtooth", vol: 0.14 }),
  drawgame: () => { tone({ f: 440, dur: 0.1, type: "triangle", vol: 0.22 }); tone({ f: 440, dur: 0.1, type: "triangle", vol: 0.22, at: 0.14 }); },
  advance: () => { noise({ dur: 0.34, f0: 300, f1: 2400, q: 2, vol: 0.2 }); tone({ f: 880, to: 1320, dur: 0.14, vol: 0.22, at: 0.4 }); },
  bye: () => tone({ f: 380, to: 520, dur: 0.18, vol: 0.18 }),
  round: () => { notes([C5, G5, C6], 0.1, { dur: 0.4, vol: 0.25 }); tone({ f: 130, dur: 0.5, vol: 0.3 }); },
  champion: () => { notes([C5, E5, G5, C6, G5, C6, E5 * 2], 0.13, { dur: 0.42 }); tone({ f: 196, dur: 1.1, vol: 0.28 }); },
  warn: () => tone({ f: 1200, dur: 0.07, type: "square", vol: 0.1 }),
};

export const sfx = {
  unlock,
  play(name) {
    if (!settings.sound || !ac || ac.state !== "running") return;
    try { recipes[name]?.(); } catch { /* 音が鳴らなくても進行は止めない */ }
  },
  /** スマホの振動。音と同じ設定に従う */
  buzz(pattern) { if (settings.sound && settings.motion && navigator.userActivation?.hasBeenActive) navigator.vibrate?.(pattern); },
};
export const sfxNames = Object.keys(recipes);
document.addEventListener("pointerdown", unlock, { once: true, capture: true });
document.addEventListener("keydown", unlock, { once: true, capture: true });
