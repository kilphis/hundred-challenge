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

    下のコードを書き換えると、図と歌詞の列がその場で描き直る。
    """)
    return


@app.cell(hide_code=True)
def _(RATE, mo, song, total):
    mo.vstack([mo.md(f"**全部を歌う**({total} 歩・{len(song) / RATE:.0f} 秒)"), mo.audio(song, rate=RATE)])
    return


@app.cell(hide_code=True)
def _(mo, total):
    at = mo.ui.slider(0, total, value=0, step=1, label="歩数", show_value=True, full_width=True)
    at
    return (at,)


@app.cell(hide_code=True)
def _(Hub, at, full_log, make_song, mo, nodes_from):
    def label(n):
        rep = f" ×{n.repeat}" if n.repeat > 1 else ""
        return f'{n.name}["{n.name}. {n.line}{rep}"]'

    def diagram(start, now, done):
        nodes = nodes_from(start)
        out = ["flowchart LR"]
        for n in nodes:
            out.append(f"  s{label(n)}")
        for n in nodes:
            if n.repeat > 1:
                out.append(f"  s{n.name} -- ×{n.repeat} --> s{n.name}")
            if isinstance(n, Hub):
                out.append(f"  s{n.name} -- switch=True --> s{n.chorus.name}")
                for i, v in enumerate(n.verses, 1):
                    out.append(f"  s{n.name} -. switch=False 替え詞{i} .-> s{v.name}")
                out.append(f"  s{n.name} -. 替え詞が尽きた .-> END((終))")
            elif n.hub is not None:
                out.append(f"  s{n.name} --> s{n.hub.name}")
        out.append("  classDef now fill:#f5b041,stroke:#b9770e,stroke-width:3px,color:#000")
        out.append("  classDef done fill:#d6eaf8,stroke:#5d8aa8")
        for n in nodes:
            if n is now:
                out.append(f"  class s{n.name} now")
            elif n in done:
                out.append(f"  class s{n.name} done")
        if now is None and at.value > 0:
            out.append("  class END now")
        return "\n".join(out)

    _shown = full_log[: at.value]
    _now = full_log[at.value][0] if at.value < len(full_log) else None
    _done = [n for n, _ in _shown]
    _start = make_song()  # 図は作り直した機械から描く(同じ形)
    # full_log の状態と図の状態は別物なので、番号で照らし合わせる
    _by = {n.name: n for n in nodes_from(_start)}
    _now2 = _by[_now.name] if _now is not None else None
    _done2 = [_by[n.name] for n in _done]

    _lines = []
    for _i, (_n, _sung) in enumerate(_shown, 1):
        _lines.append(f"**{_i}.** `{_n.name}`  " + " / ".join(_sung))
    _next = f"次に歌う: **{_now.name}. {_now.line}**" if _now else "**終わり**"

    mo.vstack(
        [
            mo.mermaid(diagram(_start, _now2, _done2)),
            mo.md(_next),
            mo.md("\n\n".join(_lines) if _lines else "_(まだ何も歌っていない。歩数を進める)_"),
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

    class Machine:
        def __init__(self, start):
            self.current = start
            self.log = []  # (歌った状態, 歌った行) の列。紙には無い

        def step(self):
            self.log.append((self.current, self.current.sing()))
            self.current = self.current.go()
            return self.current is not None
    return Hub, Machine, Node


@app.cell
def _(Hub, Node):
    def make_song():
        n1 = Node("What will we do with a drunken sailor?", repeat=3, name="1")
        n3 = Node("Way hay and up she rises", repeat=3, name="3", tune="chorus")
        n4 = Node("That's what we do with a drunken sailor", repeat=3, name="4")
        n5 = Node("Shave his belly with a rusty razor", repeat=3, name="5")
        n6 = Node("Put him in a long boat till he's sober", repeat=3, name="6")
        hub = Hub("Early in the morning", chorus=n3, verses=[n5, n6, n4], name="2")
        for n in (n1, n3, n4, n5, n6):
            n.hub = hub
        return n1

    return (make_song,)


@app.cell
def _(Hub, Machine, make_song, np, テープ):
    # 最後まで走らせる。各状態の sing が 再生 を呼ぶので、回し終えるとテープに全曲が入っている
    テープ.clear()
    _m = Machine(make_song())
    while _m.step():
        pass
    full_log = _m.log
    total = len(full_log)
    song = np.concatenate(テープ)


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
    return full_log, nodes_from, song, total


@app.cell
def _():
    # 旋律の定義(調整はここだけ)。D ドリアン、1拍 = 4分音符。(音名, 拍)
    # 1行を3回歌うとき、1回目・2回目・3回目で節が変わる(A → G → A で上がって終わる)
    TEMPO = 200  # 1分あたりの4分音符の数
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
    return BASS, TEMPO, TUNES


@app.cell
def _(BASS, TEMPO, TUNES):
    import numpy as np

    RATE = 22050
    _semi = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}

    def hz(name):
        return 440.0 * 2 ** ((_semi[name[0]] + 12 * (int(name[1]) - 4)) / 12)

    def tone(f, sec, amps):
        # 倍音を足した音(手回しオルガン風)。頭は速く立ち上がり、尻は少し減衰
        t = np.arange(round(RATE * sec)) / RATE
        w = sum(a * np.sin(2 * np.pi * f * (k + 1) * t) for k, a in enumerate(amps))
        env = np.minimum(1, t / 0.01) * np.exp(-1.5 * t) * np.minimum(1, (sec - t) / 0.03)
        return w * env

    def line_audio(kind, k):
        notes = TUNES[kind][k % len(TUNES[kind])]
        beat = 60 / TEMPO
        mel = np.concatenate([tone(hz(n), d * beat, [1, .5, .3, .15]) for n, d in notes])
        bass = tone(hz(BASS[kind][k % len(BASS[kind])]), len(mel) / RATE, [1, .3])[: len(mel)]
        return mel + 0.6 * np.pad(bass, (0, len(mel) - len(bass)))

    テープ = []  # 再生 した音をここに貯める(ノートブックは音をサーバで鳴らせないので、録って最後にまとめて渡す)

    def 再生(tune, k):
        テープ.append(line_audio(tune, k))
    return RATE, np, テープ, 再生


if __name__ == "__main__":
    app.run()
