"""鼻歌と曲の聴き比べ(DearPyGui)。

  uv run gui.py

左右にペア A / B。各ペアで録音と曲調を選ぶと、その録音から作った曲(out/songs/)と並ぶ。
生の声と曲は同じ時間軸に並べてあるので、再生中に切り替えると同じ瞬間から続く。
キー: 1 = A 生の声 / 2 = A 曲 / 3 = B 生の声 / 4 = B 曲 / Space = 止める
"""
import queue
import sys
import threading
import time
from pathlib import Path

import dearpygui.dearpygui as dpg
import numpy as np
import sounddevice as sd

import library as lib
from styles import STYLES
from synth import SR

ENV_HOP = 512                     # 波形を描くときに何サンプルを1点にまとめるか
COLORS = {"hum": (255, 170, 90), "song": (110, 190, 255)}
LABELS = {"hum": "生の声", "song": "曲"}
PAIR_W, PLOT_H = 560, 230


class Pair:
    def __init__(self, name):
        self.name = name
        self.rec = None
        self.style = "standard"
        self.info = None
        self.audio = {}            # "hum"/"song" → 同じ時間軸の float32
        self.pos = 0.0             # 再生位置(秒、録音の頭が 0)

    @property
    def length(self):
        return max((len(a) for a in self.audio.values()), default=0) / SR


class Player:
    """音は1つだけ鳴らす。どのペアのどちらを鳴らしているかを持つ。"""

    def __init__(self):
        self.pair = None
        self.src = None
        self.t_start = 0.0
        self.pos_start = 0.0

    def play(self, pair, src, pos):
        sd.stop()
        buf = pair.audio[src]
        i = int(pos * SR)
        if i >= len(buf):
            i, pos = 0, 0.0
        sd.play(buf[i:], SR)
        self.pair, self.src = pair, src
        self.t_start, self.pos_start = time.monotonic(), pos

    def now(self):
        return self.pos_start + time.monotonic() - self.t_start

    def stop(self):
        if self.pair:
            self.pair.pos = min(self.now(), self.pair.length)
        sd.stop()
        self.pair = self.src = None


pairs = {"A": Pair("A"), "B": Pair("B")}
player = Player()
jobs = queue.Queue()               # 曲づくりのスレッド → 画面


# ---------- 読み込み ----------

def stems():
    return [p.stem for p in lib.recordings()]


def select(pair, stem):
    if player.pair is pair:
        player.stop()
    pair.rec, pair.pos = lib.REC / f"{stem}.wav", 0.0
    prepare(pair)


def select_style(pair, label):
    if player.pair is pair:
        player.stop()                       # 位置は残るので、同じ所から聴き比べられる
    pair.style = next(k for k, s in STYLES.items() if s.label == label)
    if pair.rec:
        prepare(pair)


def prepare(pair):
    """選ばれた録音と曲調の曲を読む。無ければ作る。"""
    pair.audio, pair.info = {}, None
    redraw(pair)
    if lib.has_song(pair.rec, pair.style):
        load(pair)
    else:
        set_status(pair, "曲を作っています…")
        want = (pair.rec, pair.style)
        threading.Thread(target=lambda: jobs.put((pair, want, safe_build(*want))), daemon=True).start()


def safe_build(rec, style):
    try:
        return lib.build(rec, style)
    except Exception as e:     # 画面に出して続ける
        return e


def load(pair):
    pair.info = lib.load_info(pair.rec, pair.style)
    hum = lib.load_audio(pair.rec)
    song = lib.load_audio(lib.song_path(pair.rec, pair.style))
    pad = np.zeros(int(pair.info["t0"] * SR), np.float32)   # 曲の頭を録音の t0 に合わせる
    pair.audio = {"hum": hum, "song": np.concatenate([pad, song])}
    set_status(pair, "")
    redraw(pair)


# ---------- 画面 ----------

def envelope(buf):
    n = len(buf) // ENV_HOP
    env = np.abs(buf[: n * ENV_HOP]).reshape(n, ENV_HOP).max(axis=1)
    x = (np.arange(n) * ENV_HOP / SR).tolist()
    return x, env


def redraw(pair):
    p = pair.name
    for src, offset in (("hum", 1.1), ("song", -1.1)):
        buf = pair.audio.get(src)
        x, env = envelope(buf) if buf is not None else ([0.0], np.zeros(1))
        dpg.configure_item(f"{p}_{src}_wave", x=x, y1=(offset + env).tolist(), y2=(offset - env).tolist())
    dpg.set_value(f"{p}_head", pair.pos)
    if pair.audio:
        dpg.set_axis_limits(f"{p}_x", 0.0, pair.length)
    i = pair.info
    if i:
        dpg.set_value(f"{p}_info",
                      f"テンポ {i['bpm']:.0f} BPM / 調 {i['key']} / {i['bars']} 小節 / ずれ {i['tuning_cent']:+d} セント")
        dpg.set_value(f"{p}_chords", "コード: " + " | ".join(i["chords"]))
        dpg.set_value(f"{p}_melody", "メロディ: " + " ".join(i["melody"]))
    else:
        for k in ("info", "chords", "melody"):
            dpg.set_value(f"{p}_{k}", "")


def set_status(pair, text):
    dpg.set_value(f"{pair.name}_status", text)


def on_play(pair, src):
    if not pair.audio:
        return
    if player.pair is pair and player.src == src:
        player.stop()                       # 同じボタンでもう一度押すと止める
        return
    pos = player.now() if player.pair is pair else pair.pos
    if player.pair and player.pair is not pair:
        player.stop()
    player.play(pair, src, pos)


def on_seek(pair):
    pair.pos = max(0.0, dpg.get_value(f"{pair.name}_head"))
    if player.pair is pair:
        player.play(pair, player.src, pair.pos)


def on_key(_, key):
    table = {dpg.mvKey_1: ("A", "hum"), dpg.mvKey_2: ("A", "song"),
             dpg.mvKey_3: ("B", "hum"), dpg.mvKey_4: ("B", "song")}
    if key in table:
        p, src = table[key]
        on_play(pairs[p], src)
    elif key == dpg.mvKey_Spacebar:
        player.stop()


def refresh_list():
    names = stems()
    for p in pairs:
        dpg.configure_item(f"{p}_combo", items=names)


def pair_panel(pair, default):
    p = pair.name
    with dpg.child_window(width=PAIR_W, height=-1):
        with dpg.group(horizontal=True):
            dpg.add_text(f"ペア {p}", color=(240, 240, 240))
            dpg.add_combo(stems(), tag=f"{p}_combo", width=220, default_value=default or "",
                          callback=lambda s, v: select(pair, v))
            dpg.add_combo([s.label for s in STYLES.values()], width=110,
                          default_value=STYLES[pair.style].label, callback=lambda s, v: select_style(pair, v))
            dpg.add_text("", tag=f"{p}_status", color=(255, 210, 120))
        dpg.add_text("", tag=f"{p}_info")
        with dpg.plot(height=PLOT_H, width=-1, no_menus=True, no_box_select=True, no_mouse_pos=True):
            dpg.add_plot_axis(dpg.mvXAxis, label="秒", tag=f"{p}_x")
            with dpg.plot_axis(dpg.mvYAxis, no_tick_labels=True, tag=f"{p}_y"):
                for src in ("hum", "song"):
                    dpg.add_shade_series([0.0], [0.0], y2=[0.0], tag=f"{p}_{src}_wave")
                    with dpg.theme() as th, dpg.theme_component(dpg.mvShadeSeries):
                        dpg.add_theme_color(dpg.mvPlotCol_Fill, (*COLORS[src], 150), category=dpg.mvThemeCat_Plots)
                    dpg.bind_item_theme(f"{p}_{src}_wave", th)
            dpg.set_axis_limits(f"{p}_y", -2.2, 2.2)
            dpg.add_drag_line(tag=f"{p}_head", color=(255, 255, 255, 220), thickness=2,
                              callback=lambda: on_seek(pair))
        with dpg.group(horizontal=True):
            keys = {"A": ("1", "2"), "B": ("3", "4")}[p]
            for src, k in zip(("hum", "song"), keys):
                b = dpg.add_button(label=f"▶ {LABELS[src]} [{k}]", width=170, height=40,
                                   callback=lambda s, a, u: on_play(*u), user_data=(pair, src))
                with dpg.theme() as th, dpg.theme_component(dpg.mvButton):
                    dpg.add_theme_color(dpg.mvThemeCol_Button, tuple(c // 2 for c in COLORS[src]))
                    dpg.add_theme_color(dpg.mvThemeCol_ButtonHovered, tuple(int(c * 0.7) for c in COLORS[src]))
                dpg.bind_item_theme(b, th)
            dpg.add_button(label="■ 止める [Space]", height=40, callback=player.stop)
        dpg.add_text("", tag=f"{p}_now", color=(200, 200, 200))
        dpg.add_spacer(height=6)
        dpg.add_text("", tag=f"{p}_chords", wrap=PAIR_W - 30)
        dpg.add_text("", tag=f"{p}_melody", wrap=PAIR_W - 30, color=(170, 170, 170))


def japanese_font():
    hits = [f for f in Path("/System/Library/Fonts").glob("*W4.ttc") if "シック" in f.name or "ｼｯｸ" in f.name]
    path = hits[0] if hits else next(Path("/System/Library/Fonts").glob("*W4.ttc"))
    with dpg.font_registry():
        f = dpg.add_font(str(path), 36)     # 倍の大きさで読んで半分に縮める(Retina でにじまない)
    dpg.bind_font(f)
    dpg.set_global_font_scale(0.5)


def build_ui():
    japanese_font()
    names = stems()
    with dpg.window(tag="main"):
        with dpg.group(horizontal=True):
            dpg.add_text("鼻歌 → 曲  聴き比べ")
            dpg.add_button(label="録音一覧を読み直す", callback=refresh_list)
            dpg.add_text("橙 = 生の声 / 青 = 曲。白い線をドラッグで頭出し。再生中に 1⇄2 で同じ瞬間から切り替え",
                         color=(160, 160, 160))
        with dpg.group(horizontal=True):
            pair_panel(pairs["A"], names[-2] if len(names) > 1 else (names[-1] if names else None))
            pair_panel(pairs["B"], names[-1] if names else None)
    with dpg.handler_registry():
        dpg.add_key_press_handler(callback=on_key)
    for p, default in (("A", names[-2:-1]), ("B", names[-1:])):
        if default:
            select(pairs[p], default[0])


def tick():
    while not jobs.empty():
        pair, want, result = jobs.get()
        if (pair.rec, pair.style) != want:
            continue                       # 作っている間に別の録音・曲調が選ばれた
        if isinstance(result, Exception):
            set_status(pair, f"失敗: {result}")
        else:
            load(pair)
    if player.pair and player.now() >= player.pair.length:
        player.stop()
    for pair in pairs.values():
        playing = player.pair is pair
        t = player.now() if playing else pair.pos
        if playing:
            dpg.set_value(f"{pair.name}_head", t)
        label = f"♪ {LABELS[player.src]}を再生中" if playing else "停止中"
        dpg.set_value(f"{pair.name}_now", f"{label}  {t:5.1f} / {pair.length:5.1f} 秒")


def main():
    dpg.create_context()
    build_ui()
    if "--check" in sys.argv:              # 画面を開かずに組み立てと読み込みだけ確かめる
        while any(p.rec and not p.audio for p in pairs.values()):
            time.sleep(0.5)
            tick()
        for p in pairs.values():
            print(p.name, p.rec.name if p.rec else "-", f"{p.length:.1f}s", p.info and p.info["chords"])
        dpg.destroy_context()
        return
    dpg.create_viewport(title="鼻歌 聴き比べ", width=2 * PAIR_W + 40, height=640)
    dpg.setup_dearpygui()
    dpg.show_viewport()
    dpg.set_primary_window("main", True)
    while dpg.is_dearpygui_running():
        tick()
        dpg.render_dearpygui_frame()
    sd.stop()
    dpg.destroy_context()


if __name__ == "__main__":
    main()
