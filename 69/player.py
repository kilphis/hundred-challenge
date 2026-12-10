"""再生位置を Python に返す音の再生器(anywidget)。

ブラウザの <audio> が鳴らし、いま何歩目の何回目を歌っているか(pos)を Python 側へ送る。
marimo では mo.ui.anywidget(Player(...)) で包むと、pos が変わるたびに
player.value を読んでいるセル(図)が描き直る。
"""

import base64
import io
import wave

import anywidget
import numpy as np
import traitlets

_ESM = r"""
function render({ model, el }) {
  const marks = model.get("marks");   // [[歩, 何回目, 始まりの秒], ...]
  const total = model.get("total");
  const ticks = model.get("ticks");   // 図を描き直したい時刻(出来事の命令・実行)

  const audio = document.createElement("audio");
  audio.controls = true;
  audio.src = model.get("src");
  audio.style.width = "100%";

  const prev = document.createElement("button");
  const next = document.createElement("button");
  prev.textContent = "◀ 前の歩";
  next.textContent = "次の歩 ▶";
  const info = document.createElement("span");
  info.style.marginLeft = "0.8em";
  info.style.fontFamily = "monospace";

  // 「引く」: 鳴らしながら押した時刻を貯める(スペースキーでも)。Python 側で台本に入れて判定する
  const pull = document.createElement("button");
  pull.textContent = "引く (Space)";
  pull.style.marginLeft = "0.8em";
  const pulls = document.createElement("span");
  pulls.style.marginLeft = "0.5em";
  let presses = [];
  function press() {
    if (audio.paused) return;
    presses = [...presses, Math.round(audio.currentTime * 1000) / 1000];
    pulls.textContent = `押した ${presses.length} 回`;
    model.set("presses", presses);
    model.save_changes();
  }
  pull.onmousedown = (e) => { e.preventDefault(); press(); };
  const onKey = (e) => {
    if (e.code !== "Space" || audio.paused || e.repeat) return;
    e.preventDefault();
    press();
  };
  document.addEventListener("keydown", onKey);

  const bar = document.createElement("div");
  bar.append(prev, next, info, pull, pulls);
  bar.style.marginTop = "0.3em";
  el.append(audio, bar);

  // 再生位置 → [歩, 何回目]。最後まで鳴ったら [total, 0](= 終わり)
  function pos() {
    const t = audio.currentTime;
    if (audio.ended || (audio.duration && t >= audio.duration - 0.02)) return [total, 0];
    let i = 0;
    while (i + 1 < marks.length && marks[i + 1][2] <= t + 1e-4) i++;
    return [marks[i][0], marks[i][1]];
  }

  function show(p) {
    info.textContent = p[0] >= total
      ? `終わり / ${audio.currentTime.toFixed(1)} 秒`
      : `${p[0] + 1} 歩目の ${p[1] + 1} 回目 / ${audio.currentTime.toFixed(1)} 秒`;
  }

  // 歩か回が変わったとき・出来事の時刻を越えたときだけ Python へ送る(毎フレーム送るとセルが回りっぱなしになる)
  // 止めた・飛ばしたときは必ず送る(ボタンで出来事を入れる時刻になる)
  let last = "";
  function push(force) {
    const p = pos();
    show(p);
    const t = audio.currentTime;
    const key = p.join(",") + "," + ticks.filter((x) => x <= t + 1e-4).length;
    if (key === last && !force) return;
    last = key;
    model.set("pos", p);
    model.set("t", t);
    model.save_changes();
  }

  let raf = 0;
  function loop() {
    push();
    if (!audio.paused) raf = requestAnimationFrame(loop);
  }
  audio.addEventListener("play", () => { cancelAnimationFrame(raf); loop(); });
  for (const ev of ["pause", "seeked", "ended"]) audio.addEventListener(ev, () => push(true));
  // 台本を変えて作り直したときは、前の時刻から再開できるようにそこへ置く
  const start = model.get("start");
  if (start > 0) audio.addEventListener("loadedmetadata", () => { audio.currentTime = Math.min(start, audio.duration); }, { once: true });

  // 歩の頭へ飛ぶ。total は曲の終わり
  function jump(step) {
    step = Math.max(0, Math.min(total, step));
    const m = marks.find((m) => m[0] === step && m[1] === 0);
    audio.currentTime = m ? m[2] : audio.duration;
  }
  prev.onclick = () => {
    const [s, k] = pos();
    // 歩の途中なら、その歩の頭へ。頭にいるなら1つ前の歩へ
    const head = marks.find((m) => m[0] === s && m[1] === 0);
    const intoStep = head ? audio.currentTime - head[2] : 0;
    if (s >= total) jump(total - 1);
    else jump(intoStep > 0.3 ? s : s - 1);
  };
  next.onclick = () => jump(pos()[0] + 1);

  push(true);
  return () => { cancelAnimationFrame(raf); document.removeEventListener("keydown", onKey); };
}
export default { render };
"""


def wav_data_url(samples, rate):
    """float の波形(-1〜1 程度)を 16bit モノラル WAV の data URL にする。"""
    peak = float(np.max(np.abs(samples))) or 1.0
    pcm = (samples / peak * 0.9 * 32767).astype("<i2")
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm.tobytes())
    return "data:audio/wav;base64," + base64.b64encode(buf.getvalue()).decode()


class Player(anywidget.AnyWidget):
    _esm = _ESM
    src = traitlets.Unicode("").tag(sync=True)
    marks = traitlets.List([]).tag(sync=True)  # [[歩, 何回目, 始まりの秒], ...]
    total = traitlets.Int(0).tag(sync=True)
    ticks = traitlets.List([]).tag(sync=True)  # 図を描き直したい時刻(秒)
    start = traitlets.Float(0.0).tag(sync=True)  # 最初に置く再生位置(秒)
    pos = traitlets.List([0, 0]).tag(sync=True)  # いまの [歩, 何回目](ブラウザが書く)
    t = traitlets.Float(0.0).tag(sync=True)  # いまの再生位置(秒)(ブラウザが書く)
    presses = traitlets.List([]).tag(sync=True)  # 「引く」を押した再生位置(秒)の並び(ブラウザが書く)

    def __init__(self, samples, rate, marks, total, ticks=(), start=0.0):
        super().__init__(src=wav_data_url(samples, rate), marks=marks, total=total, ticks=list(ticks), start=float(start), t=float(start))
