"""揃えたメロディに、コード・ベース・ドラムを付ける。時間はすべて格子のマス。"""
from dataclasses import dataclass, field

import defs
from analyze import NAMES, Note, quantize
from styles import STYLES, Style

# コードの種類 → (根音からの半音, 名前の後ろ)。4th / 5th は三味線の調弦のような2音
QUALITY = {"maj": ((0, 4, 7), ""), "min": ((0, 3, 7), "m"),
           "4th": ((0, 5), "4"), "5th": ((0, 7), "5")}


@dataclass
class Chord:
    start: int
    end: int
    root: int          # 0..11
    quality: str       # QUALITY のキー
    roman: str

    @property
    def tones(self):
        return [(self.root + k) % 12 for k in QUALITY[self.quality][0]]

    @property
    def name(self):
        return NAMES[self.root] + QUALITY[self.quality][1]


@dataclass
class Song:
    bpm: float
    steps: int
    melody: list
    chords: list = field(default_factory=list)
    bass: list = field(default_factory=list)
    comp: list = field(default_factory=list)    # コードの刻み(1音ずつの Note)
    drums: list = field(default_factory=list)   # (マス, 太鼓の名前)
    style: Style = None
    scale: list = None                          # 揃えた音階(音名 0..11)

    @property
    def step_sec(self):
        return 60.0 / self.bpm / defs.STEPS_PER_BEAT


def candidates(tonic, table):
    return [((tonic + off) % 12, q, roman, prior) for off, q, roman, prior in table]


def fit(cand, notes, a, b, scale):
    """区間 [a,b) のメロディが、このコードにどれだけ合うか。"""
    root, q, _, prior = cand
    tones = Chord(0, 0, root, q, "").tones
    score = prior * 0.5
    for n in notes:
        ov = min(n.end, b) - max(n.start, a)
        if ov <= 0:
            continue
        w = ov * (defs.STRONG_BEAT_WEIGHT if n.start % defs.STEPS_PER_BEAT == 0 else 1.0)
        pc = n.pitch % 12
        score += w * (defs.CHORD_TONE if pc in tones else
                      defs.SCALE_TONE if pc in scale else defs.OUT_TONE) / defs.STEPS_PER_BEAT
    return score


def choose_chords(notes, steps, tonic, scale, table, moves):
    """区間ごとの合い具合と、進行のつながりやすさで、いちばん点の高い並びを選ぶ(動的計画法)。"""
    seg = defs.CHORD_BEATS * defs.STEPS_PER_BEAT
    bounds = [(a, min(a + seg, steps)) for a in range(0, steps, seg)]
    cands = candidates(tonic, table)
    tonic_roman = cands[0][2]
    best = [{} for _ in bounds]   # best[i][j] = (点, 前の j)
    for i, (a, b) in enumerate(bounds):
        for j, c in enumerate(cands):
            s = fit(c, notes, a, b, scale)
            if i in (0, len(bounds) - 1) and c[2] == tonic_roman:
                s += 0.8   # 始まりと終わりは主和音に寄せる
            if i == 0:
                best[i][j] = (s, None)
                continue
            opts = []
            for k, prev in enumerate(cands):
                move = moves.get((prev[2], c[2]), 0.0)
                move -= defs.SAME_CHORD_PENALTY if k == j else 0.0
                opts.append((best[i - 1][k][0] + s + move, k))
            best[i][j] = max(opts)
    j = max(best[-1], key=lambda k: best[-1][k][0])
    picks = []
    for i in range(len(bounds) - 1, -1, -1):
        picks.append(j)
        j = best[i][j][1]
    picks.reverse()
    return [Chord(a, b, cands[j][0], cands[j][1], cands[j][2])
            for (a, b), j in zip(bounds, picks)]


def place(pc, low):
    """音名 pc を low から1オクターブの中の MIDI 番号にする。"""
    return low + (pc - low) % 12


def hits(pat, a, b):
    """型 pat を区間 [a,b) に当てて (始まり, 終わり, 記号) を返す。"""
    for s in range(a, b):
        ch = pat[s % len(pat)]
        if ch == "-" and s == a:
            ch = "x"               # のばしの途中でコードが替わったら弾き直す
        if ch in "-.":
            continue
        e = s + 1
        while e < b and pat[e % len(pat)] == "-":
            e += 1
        yield s, e, ch


def make_bass(chords, pat):
    out = []
    for c in chords:
        root = place(c.root, defs.BASS_LOW)
        pitch = {"x": root, "5": place(c.tones[-1], defs.BASS_LOW), "8": root + 12}
        out += [Note(s, e, pitch[ch]) for s, e, ch in hits(pat, c.start, c.end)]
    return out


def make_comp(chords, pat):
    out = []
    for c in chords:
        ms = sorted(place(pc, defs.CHORD_LOW) for pc in c.tones)
        ms.append(ms[0] + 12)
        for s, e, ch in hits(pat, c.start, c.end):
            out += [Note(s, e, m) for m in (ms[:3] if ch == "x" else [ms[min(int(ch), len(ms)) - 1]])]
    return out


def make_drums(steps, drums):
    return [(s, name) for name, pat in drums.items()
            for s in range(steps) if pat[s % len(pat)] == "x"]


def arrange(track, style="standard"):
    st = STYLES[style]
    if st.scale:      # 音階を差し替える曲調: 生の音程から揃え直す
        tonic = (track.tonic + st.scale_from[track.mode]) % 12
        scale = [(tonic + s) % 12 for s in st.scale]
        melody, _ = quantize(track.raw, track.bpm, scale)
        table, moves = st.chords, st.moves or {}
    else:
        tonic, scale, melody = track.tonic, track.scale(), track.notes
        table = defs.MAJOR_CHORDS if track.mode == "major" else defs.MINOR_CHORDS
        moves = defs.GOOD_MOVES
    bar = defs.BEATS_PER_BAR * defs.STEPS_PER_BEAT
    last = max(n.end for n in melody)
    steps = -(-last // bar) * bar          # 小節の切れ目まで伸ばす
    song = Song(track.bpm, steps, melody, style=st, scale=scale)
    song.chords = choose_chords(melody, steps, tonic, scale, table, moves)
    song.bass = make_bass(song.chords, st.bass)
    song.comp = make_comp(song.chords, st.comp)
    song.drums = make_drums(steps, st.drums)
    return song
