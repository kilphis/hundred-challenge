import marimo

__generated_with = "0.26.1"
app = marimo.App(width="medium", app_title="酔いどれ水夫の状態機械")


@app.cell
def _():
    import marimo as mo
    return (mo,)


@app.cell(hide_code=True)
def _(mo):
    mo.md(r"""
    # 酔いどれ水夫の状態機械

    紙(`IMG_0570.JPG`)の Node / Hub / Machine をそのまま打ったもの。
    歌の1行が1つの状態、**Early in the morning** が hub。
    hub は `switch` で「サビ(Way hay)」と「次の替え詞」を交互に選ぶ。

    **サイコロ**にすると、hub からの分かれ道を矢印の重み(確率)で選ぶ。
    出来事は行き先を命令せず、重みを掛け算で傾けるだけ。矢印の太さと数字が重み。
    オレンジの矢印 = いまの点から次に行きうる矢印。

    下のコードを書き換えると、図と歌詞の列がその場で描き直る。
    """)
    return


@app.cell
def _():
    # hub からの矢印の重み(調整はここだけ)。キーは行き先の番号、"終" は歌を終える
    WEIGHTS = {"3": 2.0, "5": 1.0, "6": 1.0, "4": 1.0, "終": 0.5}
    # 出来事 → 重みに掛ける倍率。行き先は命令しない、傾けるだけ
    EVENTS = {
        "嵐": {"3": 4.0},  # サビ(Way hay)へ寄る
        "到着が近い": {"4": 3.0, "終": 4.0},  # 締めの行と終わりへ寄る
    }
    MAX_STEPS = 40  # サイコロで終わらないときの打ち切り
    return EVENTS, MAX_STEPS, WEIGHTS


@app.cell(hide_code=True)
def _(EVENTS, mo):
    mode = mo.ui.radio(["紙(交互)", "サイコロ"], value="サイコロ", label="hub の選び方", inline=True)
    events = mo.ui.multiselect(list(EVENTS), label="出来事(重みを傾ける)")
    seed = mo.ui.number(start=0, stop=9999, value=0, label="サイコロの種")
    mo.hstack([mode, events, seed], justify="start", gap=2)
    return events, mode, seed


@app.cell(hide_code=True)
def _(RATE, marks, mo, song, total):
    from player import Player  # anywidget。鳴らしながら、いま何歩目の何回目かを返す

    player = mo.ui.anywidget(Player(song, RATE, marks, total))
    mo.vstack([mo.md(f"**全部を歌う**({total} 歩・{len(song) / RATE:.0f} 秒)。再生すると図の光が音について進む"), player])
    return (player,)


@app.cell(hide_code=True)
def _(Hub, cut, full_log, make_song, mo, nodes_from, player, weights):
    def label(n, k=None):
        rep = f" ×{n.repeat}" if n.repeat > 1 else ""
        if k is not None and n.repeat > 1:
            rep += f" ▶{k + 1}/{n.repeat}"  # いま何回目を歌っているか
        return f'{n.name}["{n.name}. {n.line}{rep}"]'

    def diagram(start, now, done, step, k):
        nodes = nodes_from(start)
        out = ["flowchart LR"]
        styles = []  # 矢印ごとの (出どころ, 太さ)。linkStyle は矢印を書いた順の番号で指す

        def edge(src, text, width=2):
            out.append(text)
            styles.append((src, width))

        for n in nodes:
            out.append(f"  s{label(n, k if n is now else None)}")
        for n in nodes:
            if n.repeat > 1:
                edge(n, f"  s{n.name} -- ×{n.repeat} --> s{n.name}")
            if hasattr(n, "odds"):  # サイコロの hub: 太さと数字が重み
                for to, p in n.odds().items():
                    dst = "END((終))" if to == "終" else f"s{to}"
                    edge(n, f'  s{n.name} -->|"{n.weights[to]:g} · {p:.0%}"| {dst}', 1 + 10 * p)
            elif isinstance(n, Hub):
                edge(n, f"  s{n.name} -- switch=True --> s{n.chorus.name}")
                for i, v in enumerate(n.verses, 1):
                    edge(n, f"  s{n.name} -. switch=False 替え詞{i} .-> s{v.name}")
                edge(n, f"  s{n.name} -. 替え詞が尽きた .-> END((終))")
            elif n.hub is not None:
                edge(n, f"  s{n.name} --> s{n.hub.name}")
        for i, (src, w) in enumerate(styles):
            color = "#e67e22" if src is now else "#999"
            out.append(f"  linkStyle {i} stroke-width:{w:.1f}px,stroke:{color}")
        out.append("  classDef now fill:#f5b041,stroke:#b9770e,stroke-width:3px,color:#000")
        out.append("  classDef done fill:#d6eaf8,stroke:#5d8aa8")
        for n in nodes:
            if n is now:
                out.append(f"  class s{n.name} now")
            elif n in done:
                out.append(f"  class s{n.name} done")
        if now is None and step > 0 and not cut:
            out.append("  class END now")
        return "\n".join(out)

    _step, _k = player.value["pos"]  # 再生器が送ってくる [歩, 何回目]
    _shown = full_log[:_step]
    _now = full_log[_step][0] if _step < len(full_log) else None
    _done = [n for n, _ in _shown]
    _start = make_song(weights)  # 図は作り直した機械から描く(同じ形・同じ重み)
    # full_log の状態と図の状態は別物なので、番号で照らし合わせる
    _by = {n.name: n for n in nodes_from(_start)}
    _now2 = _by[_now.name] if _now is not None else None
    _done2 = [_by[n.name] for n in _done]

    _lines = []
    for _i, (_n, _sung) in enumerate(_shown, 1):
        _lines.append(f"**{_i}.** `{_n.name}`  " + " / ".join(_sung))
    _next = f"次に歌う: **{_now.name}. {_now.line}**" if _now else ("**上限で打ち切り**" if cut else "**終わり**")
    _path = "通った道: " + " → ".join(n.name for n, _ in full_log) + (" → …" if cut else " → 終")

    mo.vstack(
        [
            mo.mermaid(diagram(_start, _now2, _done2, _step, _k)),
            mo.md(_next),
            mo.md(_path),
            mo.md("\n\n".join(_lines) if _lines else "_(まだ何も歌っていない。再生するか「次の歩 ▶」を押す)_"),
        ]
    )
    return


@app.cell
def _(再生):
    class Node:
        def __init__(self, line, repeat=1, name="", tune="verse"):
            self.line = line
            self.repeat = repeat
            self.hub = None
            self.name = name  # 図に出す番号(紙の丸数字)。紙には無い
            self.tune = tune  # どの節で歌うか(TUNES の名前)。紙には無い

        def sing(self):
            for k in range(self.repeat):
                再生(self.tune, k)  # 紙では print(self.line)
            return [self.line] * self.repeat  # 図の横に並べるため、歌った行も返す

        def go(self):
            return self.hub

    class Hub(Node):
        def __init__(self, line, chorus, verses, name=""):
            super().__init__(line, name=name, tune="hub")
            self.chorus = chorus
            self.verses = verses
            self.switch = True  # 直し1: 紙では「:」で省略。無いと最初の go で AttributeError
            self._left = iter(verses)  # 直し2: next() はリストに使えない(TypeError)。iter を通す

        def go(self):
            if self.switch:
                self.switch = False
                return self.chorus
            self.switch = True
            return next(self._left, None)

    class DiceHub(Hub):
        # 紙の Hub の switch(交互)を、重みつきのサイコロに替えたもの。紙には無い
        def __init__(self, line, chorus, verses, weights, rng=None, name=""):
            super().__init__(line, chorus, verses, name=name)
            self.weights = weights  # {行き先の番号: 重み}
            self.rng = rng

        def odds(self):
            # 行き先の番号 → 確率。図の太さと数字にも使う
            total = sum(self.weights.values())
            return {k: w / total for k, w in self.weights.items() if w > 0}

        def go(self):
            odds = self.odds()
            pick = self.rng.choices(list(odds), weights=list(odds.values()))[0]
            by = {n.name: n for n in (self.chorus, *self.verses)}
            return by.get(pick)  # "終" は None = 歌い終わり

    class Machine:
        def __init__(self, start):
            self.current = start
            self.log = []  # (歌った状態, 歌った行) の列。紙には無い

        def step(self):
            self.log.append((self.current, self.current.sing()))
            self.current = self.current.go()
            return self.current is not None
    return DiceHub, Hub, Machine, Node


@app.cell
def _(DiceHub, Hub, Node):
    def make_song(weights=None, rng=None):
        # weights が None なら紙どおり(交互)、あればサイコロの hub
        n1 = Node("What will we do with a drunken sailor?", repeat=3, name="1", tune="sailor")  # 歌声
        n3 = Node("Way hay and up she rises", repeat=3, name="3", tune="chorus")  # 歌声
        n4 = Node("That's what we do with a drunken sailor", repeat=3, name="4", tune="thats")  # 歌声
        n5 = Node("Shave his belly with a rusty razor", repeat=3, name="5", tune="shave")  # 歌声
        n6 = Node("Put him in a long boat till he's sober", repeat=3, name="6", tune="longboat")  # 歌声
        if weights is None:
            hub = Hub("Early in the morning", chorus=n3, verses=[n5, n6, n4], name="2")
        else:
            hub = DiceHub("Early in the morning", chorus=n3, verses=[n5, n6, n4], weights=weights, rng=rng, name="2")
        for n in (n1, n3, n4, n5, n6):
            n.hub = hub
        return n1

    return (make_song,)


@app.cell
def _(EVENTS, Hub, MAX_STEPS, Machine, RATE, WEIGHTS, events, make_song, mode, np, seed, テープ):
    import random

    def tilted(names):
        # 出来事ごとの倍率を重みに掛ける
        w = dict(WEIGHTS)
        for e in names:
            for k, f in EVENTS[e].items():
                w[k] *= f
        return w

    weights = tilted(events.value) if mode.value == "サイコロ" else None
    # 最後まで走らせる。各状態の sing が 再生 を呼ぶので、回し終えるとテープに全曲が入っている
    テープ.clear()
    _m = Machine(make_song(weights, random.Random(seed.value)))
    while _m.step() and len(_m.log) < MAX_STEPS:
        pass
    cut = _m.current is not None  # 上限で打ち切ったか
    full_log = _m.log
    total = len(full_log)
    song = np.concatenate(テープ)

    # 各行の始まりの秒(再生器が再生位置 → 歩を引くための表)。sing は repeat 回 再生 を呼ぶので、テープと順に対応する
    marks, _t, _i = [], 0.0, 0
    for _step, (_n, _sung) in enumerate(full_log):
        for _k in range(len(_sung)):
            marks.append([_step, _k, round(_t, 4)])
            _t += len(テープ[_i]) / RATE
            _i += 1


    def nodes_from(start):
        # start から go の行き先をたどって、全部の状態を集める(図はコードから作る)
        seen, todo = [], [start]
        while todo:
            n = todo.pop(0)
            if n is None or n in seen:
                continue
            seen.append(n)
            if isinstance(n, Hub):
                todo += [n.chorus, *n.verses]
            else:
                todo.append(n.hub)
        return seen
    return cut, full_log, marks, nodes_from, song, total, weights


@app.cell
def _():
    # 旋律の定義(調整はここだけ)。D ドリアン、1拍 = 4分音符。(音名, 拍)
    # 1行を3回歌うとき、1回目・2回目・3回目で節が変わる(A → G → A で上がって終わる)
    TEMPO = 104  # 1分あたりの4分音符の数。day67 の歌声(踏み鳴らしの持ち場 bpm=104)に合わせる
    KEY = -5  # 合成の音を何半音動かすか。day67 の歌声は D ドリアンを5半音下げた A ドリアン(transpose=-5)
    TUNES = {
        "verse": [  # What shall we do with the drun-ken sai-lor
            [("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("D4", .5), ("F4", .5), ("A4", .5)],
            [("G4", .5), ("G4", .25), ("G4", .25), ("G4", .5), ("G4", .25), ("G4", .25), ("G4", .5), ("C4", .5), ("E4", .5), ("G4", .5)],
            [("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("B4", .5), ("C5", .5), ("D5", .5)],
        ],
        "chorus": [  # Way hay and up she ri-ses
            [("A4", 1), ("A4", 1), ("A4", .5), ("D4", .5), ("F4", .5), ("A4", .5)],
            [("G4", 1), ("G4", 1), ("G4", .5), ("C4", .5), ("E4", .5), ("G4", .5)],
            [("A4", 1), ("A4", 1), ("A4", .5), ("B4", .5), ("C5", .5), ("D5", .5)],
        ],
        "hub": [  # Ear-ly in the mor-ning
            [("C5", .5), ("A4", .5), ("G4", .5), ("E4", .5), ("D4", 1), ("D4", 1)],
        ],
    }
    # 伴奏の根音(行ごと)。1回目 D、2回目 C、3回目 D、hub は C → D
    BASS = {"verse": ["D3", "C3", "D3"], "chorus": ["D3", "C3", "D3"], "hub": ["D3"]}
    for _t in ("sailor", "longboat", "thats", "shave"):
        BASS[_t] = BASS["verse"]

    # 歌声(VOICEVOX)。VOCALS にある tune の状態は、合成の代わりに wav から行を切り出して鳴らす(いまは全部の状態)
    # wav の中身: 32拍のループ。前半16拍 = 音頭取り(1行4拍 ×3 + Early in the morning)、後半16拍 = 大勢が同じ節で応える
    # (wav, 何行目から)。1・6・hub は day67 の録音、3・4・5 は tools/gen_lines.py で作ったもの
    SINGER = "青山龍星"  # 音頭取りの声。ほか 玄野武宏 / 麒ヶ島宗麟 / 剣崎雌雄、"crowd" で大勢(後半を使う)
    VOCALS = {
        "sailor": ("from67/vocal/en/{who}_stomp.wav", 0),  # 状態1
        "hub": ("from67/vocal/en/{who}_stomp.wav", 3),  # 状態2 = 4行目の Early in the morning
        "chorus": ("vocal/wayhay_{who}.wav", 0),  # 状態3
        "thats": ("vocal/thats_{who}.wav", 0),  # 状態4
        "shave": ("vocal/shave_{who}.wav", 0),  # 状態5
        "longboat": ("from67/vocal/en/verses/longboat_{who}.wav", 0),  # 状態6
    }
    VOCAL_GAIN = 4.0  # 合成の音量に揃える倍率(歌は息継ぎで隙間があるので、RMS を揃えると大きめになる)
    return BASS, KEY, SINGER, TEMPO, TUNES, VOCALS, VOCAL_GAIN


@app.cell
def _(BASS, KEY, SINGER, TEMPO, TUNES, VOCALS, VOCAL_GAIN, mo):
    import wave

    import numpy as np

    RATE = 22050
    _semi = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}

    def hz(name):
        return 440.0 * 2 ** ((_semi[name[0]] + 12 * (int(name[1]) - 4) + KEY) / 12)

    def tone(f, sec, amps):
        # 倍音を足した音(手回しオルガン風)。頭は速く立ち上がり、尻は少し減衰
        t = np.arange(round(RATE * sec)) / RATE
        w = sum(a * np.sin(2 * np.pi * f * (k + 1) * t) for k, a in enumerate(amps))
        env = np.minimum(1, t / 0.01) * np.exp(-1.5 * t) * np.minimum(1, (sec - t) / 0.03)
        return w * env

    def bass_audio(kind, k, n):
        b = tone(hz(BASS[kind][k % len(BASS[kind])]), n / RATE, [1, .3])[:n]
        return 0.6 * np.pad(b, (0, n - len(b)))

    def line_audio(kind, k):
        notes = TUNES[kind][k % len(TUNES[kind])]
        beat = 60 / TEMPO
        mel = np.concatenate([tone(hz(n), d * beat, [1, .5, .3, .15]) for n, d in notes])
        return mel + bass_audio(kind, k, len(mel))

    def load_wav(path):
        # 44.1kHz の16bitモノラルを読み、隣り合う2つを平均して RATE(22.05kHz)に落とす
        with wave.open(str(path)) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768
        return (x[0::2] + x[1::2])[: len(x) // 2] / 2

    _PRE = 0.04  # 行の頭の子音が拍より少し前に出ているので、その分だけ手前から切る(秒)

    def vocal_audio(kind, k):
        # wav の (first + k) 行目を4拍ぶん切り出す。大勢なら後半16拍から
        path, first = VOCALS[kind]
        x = load_wav(mo.notebook_dir() / path.format(who=SINGER))
        beat = 60 / TEMPO
        n = round(4 * beat * RATE)
        start = round(((16 if SINGER == "crowd" else 0) + 4 * (first + k % 3)) * beat * RATE - _PRE * RATE)
        voice = np.take(x, np.arange(start, start + n), mode="wrap")  # 1行目の手前はループの末尾に回り込んでいる
        return VOCAL_GAIN * voice + bass_audio(kind, k, n)

    テープ = []  # 再生 した音をここに貯める(ノートブックは音をサーバで鳴らせないので、録って最後にまとめて渡す)

    def 再生(tune, k):
        テープ.append(vocal_audio(tune, k) if tune in VOCALS else line_audio(tune, k))
    return RATE, np, テープ, 再生


if __name__ == "__main__":
    app.run()
