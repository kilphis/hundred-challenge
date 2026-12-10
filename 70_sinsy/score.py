"""テキストの楽譜 → Sinsy 用の MusicXML。

テキストの書き方(1行1音。# で始まる行はコメント):
    音名 長さ 歌詞
    C3   1    Twin-      ← 歌詞が「-」で終わる = 次の音にも同じ単語が続く
    kle の行は  C3 1 kle  (単語の最後の音節は「-」なし)
    R    1              ← 休符
音名は C D E F G A B に # か b を付けてよい(例 F#3)。数字はオクターブ(C3 = 約131Hz)。
長さは四分音符を 1 とした拍数: 0.5 / 1 / 1.5 / 2 / 3 / 4。拍子は 4/4 固定。
Sinsy は1音1音節で歌う。歌詞の数 = 音符の数にする。
"""
import re
from xml.sax.saxutils import escape

_NOTE = re.compile(r"^([A-G])([#b]?)(-?\d)$")
# 拍数 → (type, 付点)。divisions=2 なので 1拍 = 2 単位
_DUR = {0.5: ("eighth", 0), 1: ("quarter", 0), 1.5: ("quarter", 1),
        2: ("half", 0), 3: ("half", 1), 4: ("whole", 0)}
_MEASURE = 8  # 4/4 = 4拍 = 8 単位


def parse(text: str) -> list[dict]:
    notes = []
    prev_cont = False
    for no, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 2)
        if len(parts) < 2:
            raise ValueError(f"{no}行目: 「音名 長さ 歌詞」の形で書いてください: {raw!r}")
        pitch, dur_s = parts[0], parts[1]
        try:
            dur = float(dur_s)
        except ValueError:
            raise ValueError(f"{no}行目: 長さが数ではありません: {dur_s!r}")
        if dur not in _DUR:
            raise ValueError(f"{no}行目: 長さは 0.5 / 1 / 1.5 / 2 / 3 / 4 のどれか: {dur_s}")
        if pitch.upper() == "R":
            notes.append({"rest": True, "dur": dur})
            prev_cont = False
            continue
        m = _NOTE.match(pitch)
        if not m:
            raise ValueError(f"{no}行目: 音名が読めません(例 C3, F#3, Bb2): {pitch!r}")
        if len(parts) < 3:
            raise ValueError(f"{no}行目: 歌詞がありません(1音につき1音節)")
        lyric = parts[2].strip()
        cont = lyric.endswith("-")
        text_ = lyric.rstrip("-")
        if not text_:
            raise ValueError(f"{no}行目: 歌詞が空です")
        syl = {(False, False): "single", (False, True): "begin",
               (True, True): "middle", (True, False): "end"}[(prev_cont, cont)]
        notes.append({"rest": False, "step": m.group(1), "alter": {"#": 1, "b": -1, "": 0}[m.group(2)],
                      "octave": int(m.group(3)), "dur": dur, "lyric": text_, "syl": syl})
        prev_cont = cont
    if not any(not n["rest"] for n in notes):
        raise ValueError("音符が1つもありません")
    return notes


def _note_xml(n: dict) -> str:
    typ, dots = _DUR[n["dur"]]
    dur = int(n["dur"] * 2)
    dot = "<dot/>" if dots else ""
    if n["rest"]:
        return f"      <note><rest/><duration>{dur}</duration><type>{typ}</type>{dot}</note>"
    alter = f"<alter>{n['alter']}</alter>" if n["alter"] else ""
    return (f"      <note>\n        <pitch><step>{n['step']}</step>{alter}<octave>{n['octave']}</octave></pitch>\n"
            f"        <duration>{dur}</duration><type>{typ}</type>{dot}\n"
            f"        <lyric number=\"1\"><syllabic>{n['syl']}</syllabic><text>{escape(n['lyric'])}</text></lyric>\n"
            f"      </note>")


def to_musicxml(text: str, bpm: int = 90) -> str:
    notes = parse(text)
    measures, cur, used = [], [], 0
    for n in notes:
        d = int(n["dur"] * 2)
        if used + d > _MEASURE:
            raise ValueError("小節をまたぐ音があります(4拍ごとに区切れるように長さを選んでください)")
        cur.append(_note_xml(n))
        used += d
        if used == _MEASURE:
            measures.append(cur)
            cur, used = [], 0
    if cur:  # 最後の小節を休符で埋める
        left = _MEASURE - used
        beats = left / 2
        # 埋める休符を分解(例 3拍 → 2拍+1拍)
        for b in (4, 3, 2, 1.5, 1, 0.5):
            while beats >= b:
                cur.append(_note_xml({"rest": True, "dur": b}))
                beats -= b
        measures.append(cur)
    measures.append([_note_xml({"rest": True, "dur": 4})])  # 余韻
    body = []
    for i, m in enumerate(measures, 1):
        head = ""
        if i == 1:
            head = (f"      <attributes>\n        <divisions>2</divisions>\n        <key><fifths>0</fifths></key>\n"
                    f"        <time><beats>4</beats><beat-type>4</beat-type></time>\n"
                    f"        <clef><sign>G</sign><line>2</line></clef>\n      </attributes>\n"
                    f"      <direction placement=\"above\"><direction-type><metronome><beat-unit>quarter</beat-unit>"
                    f"<per-minute>{bpm}</per-minute></metronome></direction-type><sound tempo=\"{bpm}\"/></direction>\n")
        body.append(f'    <measure number="{i}">\n{head}' + "\n".join(m) + "\n    </measure>")
    return ('<?xml version="1.0" encoding="UTF-8"?>\n'
            '<!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD MusicXML 3.0 Partwise//EN" '
            '"http://www.musicxml.org/dtds/partwise.dtd">\n'
            '<score-partwise version="3.0">\n'
            '  <part-list><score-part id="P1"><part-name>Voice</part-name></score-part></part-list>\n'
            '  <part id="P1">\n' + "\n".join(body) + "\n  </part>\n</score-partwise>\n")
