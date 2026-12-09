# /// script
# requires-python = ">=3.11"
# dependencies = ["lupa", "numpy"]
# ///
"""VOICEVOX に歌わせて vocal/*.wav を作る。

VOICEVOX.app を開いたまま:  uv run tools/gen_vocal.py
踏み鳴らしの替え詞(D.vocal.verses)だけ:  uv run tools/gen_vocal.py verses [id ...]
節・歌詞・テンポ・歌手は defs.lua から読むので、直したら作り直すだけ。
"""
import io
import json
import sys
import math
import urllib.error
import urllib.parse
import urllib.request
import wave
from pathlib import Path

import numpy as np
from lupa import LuaRuntime

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "vocal"
HOST = "http://127.0.0.1:50021"
TEACHER = 6000          # 音程の線(f0)を作る係。声色は後段の歌手で決まる
FPS = 93.75             # VOICEVOX の 1 秒あたりのフレーム数
LEAD = 0.5              # 先頭の休符(秒)。頭の子音がここに食い込む
STEP = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
SMALL = "ぁぃぅぇぉゃゅょゎァィゥェォャュョヮ"


def api(path, body=None, **params):
    url = HOST + path + ("?" + urllib.parse.urlencode(params) if params else "")
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(url, data, {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=300) as r:
        raw = r.read()
    return raw if raw[:4] == b"RIFF" else json.loads(raw)


def midi(name):
    return 69 + STEP[name[0]] + (int(name[-1]) - 4) * 12


def morae(text):
    out = []
    for c in text:
        if c.isspace():
            continue
        if c in SMALL and out:
            out[-1] += c
        else:
            out.append(c)
    return out


def tokens(text):
    """歌詞を音符ごとの [(モーラ, 長く歌うか)] にする"""
    if "/" not in text:
        return [[(m, True)] for m in morae(text)]
    out = []
    for tok in text.split("/"):
        ms = morae(tok.strip().replace("ー", "").replace("ッ", ""))  # 伸ばしと詰まりは音符の長さが担う
        main = ms.index("*") if "*" in ms else 0   # * の次のモーラを長く歌う
        ms = [m for m in ms if m != "*"]
        out.append([(m, i == main) for i, m in enumerate(ms)])
    return out


def events(part, beat):
    """各モーラの始まり [(秒, MIDI番号, モーラ)] と曲の終わり。母音を拍に乗せ、前の子音は拍より前に出す"""
    times, pos = [], 0.0
    for _, beats, _ in part:
        times.append(pos * beat)
        pos += beats
    times.append(pos * beat)
    ev, leads, shorts = [], [], []
    for i, (_, _, ms) in enumerate(part):
        s = min(0.08, (times[i + 1] - times[i]) * 0.25)
        main = next(j for j, (_, long) in enumerate(ms) if long)
        shorts.append((s, main))
        leads.append(s * main)
    leads.append(0.0)
    for i, (key, _, ms) in enumerate(part):
        s, main = shorts[i]
        end = times[i + 1] - leads[i + 1]
        tail = len(ms) - main - 1
        for j, (m, _) in enumerate(ms):
            if j <= main:
                t = times[i] - s * (main - j)
            else:
                t = end - s * (tail - (j - main - 1))
            ev.append((t, key, m))
    return ev, times[-1]


def sing(part, beat, voice, shift, cent=0.0):
    """part = [(MIDI番号, 拍数, モーラ列)]。戻り値は先頭に LEAD 秒の余白がある波形"""
    ev, end = events(part, beat)
    bounds = [0] + [round((LEAD + t) * FPS) for t, _, _ in ev]
    bounds.append(round((LEAD + end) * FPS))
    bounds.append(bounds[-1] + round(LEAD * FPS))
    lengths = [max(1, b - a) for a, b in zip(bounds, bounds[1:])]
    notes = [{"key": None, "frame_length": lengths[0], "lyric": ""}]
    for (_, key, lyric), n in zip(ev, lengths[1:-1]):
        notes.append({"key": key + shift, "frame_length": n, "lyric": lyric})
    notes.append({"key": None, "frame_length": lengths[-1], "lyric": ""})

    q = api("/sing_frame_audio_query", {"notes": notes}, speaker=TEACHER)
    k = 2 ** ((cent / 100 - shift) / 12)   # 高めで作った線を本来の高さへ下ろす
    q["f0"] = [f * k for f in q["f0"]]
    q["outputSamplingRate"] = SR
    q["outputStereo"] = False
    with wave.open(io.BytesIO(api("/frame_synthesis", q, speaker=voice))) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768


def place(dst, src, at):
    """ループに足し込む。はみ出しは反対側に回り込む(synth.lua の mix と同じ)"""
    np.add.at(dst, (at + np.arange(len(src))) % len(dst), src)


def save(path, x, peak):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"  {path.name}  {len(x) / SR:.2f}s")


def thump():
    t = np.arange(int(0.3 * SR)) / SR
    return np.sin(2 * np.pi * (45 * t + 2 * (1 - np.exp(-t / 0.04)))) * np.exp(-t / 0.1)


def render(D, V, ids, names, sid, text, caller_path, crowd_path, rng, check=None):
    """1持ち場ぶん: 音頭取り(歌手ごと、ループの前半)と応える船員(ループの後半)の WAV を書く"""
    song = [(n[1], n[2]) for n in D.songs[sid].values()]
    lyric = tokens(text)
    if len(lyric) != len(song):
        raise SystemExit(f"{sid}: 歌詞が {len(lyric)} 区切り、音符が {len(song)} 個。同じ数にする\n  {text}")
    move = V.transpose + 12 * (V.octave[sid] or 0)
    part = [(midi(name) + move, beats, ms) for (name, beats), ms in zip(song, lyric)]
    beat = 60 / D.stations[sid].bpm
    call = sum(b for _, b in song)
    n = math.floor(call * 2 * beat * SR + 0.5)
    lead = int(LEAD * SR)

    for name in names:  # 音頭取り: ループの前半
        x = sing(part, beat, ids[name], V.queryShift)
        buf = np.zeros(n)
        place(buf, x, -lead)
        save(caller_path(name), buf, V.callerPeak)
        if check:  # 聞き比べ用(足踏みを重ねた前半だけ)
            demo = buf[: n // 2] / V.callerPeak * 0.6
            for i in range(int(call)):
                place(demo, thump() * 0.5, int(i * beat * SR))
            save(check(name), demo, 0.9)

    crowd = np.zeros(n)  # 応える船員: ループの後半に、少しずつずらして重ねる
    for name in V.crowd.values():
        cent = rng.uniform(-1, 1) * V.detuneCent
        jitter = int(rng.uniform(-1, 1) * V.jitter * SR)
        x = sing(part, beat, ids[name], V.queryShift, cent)
        place(crowd, x, int(call * beat * SR) - lead + jitter)
    save(crowd_path, crowd, V.crowdPeak)


def main():
    global SR
    D = LuaRuntime().execute((ROOT / "defs.lua").read_text())
    SR = D.sampleRate
    V = D.vocal
    names = list(V.candidates.values())
    ids = {s["name"]: st["id"] for s in api("/singers") for st in s["styles"] if st["type"] == "frame_decode"}
    missing = [n for n in {*names, *V.crowd.values()} if n not in ids]
    if missing:
        raise SystemExit(f"歌手が見つからない: {missing}\nいる歌手: {sorted(ids)}")
    OUT.mkdir(exist_ok=True)
    rng = np.random.default_rng(67)

    if sys.argv[1:2] == ["verses"]:  # 踏み鳴らしの替え詞だけ作る(英語)。verses <id> で1つだけ
        out = OUT / "en" / "verses"
        out.mkdir(parents=True, exist_ok=True)
        want = sys.argv[2:]
        for v in V.verses.values():
            if not v["kana"] or (want and v.id not in want):
                continue
            line = v.kana.rstrip("/")
            text = "/".join([line, line, line, V.early])
            print(f"en/verses/{v.id}  {v.text}")
            render(D, V, ids, names, "stomp", text, lambda n: out / f"{v.id}_{n}.wav", out / f"{v.id}_crowd.wav", rng)
        return

    for vset in V.sets.values():
        out = OUT / vset.id
        out.mkdir(exist_ok=True)
        for sid in sys.argv[1:] or D.order.values():  # 引数で持ち場を絞れる
            print(f"{vset.id}/{sid}")
            render(D, V, ids, names, sid, vset.lyrics[sid], lambda n: out / f"{n}_{sid}.wav", out / f"crowd_{sid}.wav", rng,
                   check=(sid == "stomp" and (lambda n: out / f"check_{n}.wav")))

    rows = "\n".join(
        f"<h2>{s.label}</h2>" + "".join(f'<p>{n}<br><audio controls src="vocal/{s.id}/check_{n}.wav"></audio></p>' for n in names)
        for s in V.sets.values())
    (ROOT / "vocal_check.html").write_text(
        '<!doctype html><meta charset="utf-8"><title>歌の聞き比べ</title>\n'
        '<body style="font-family:sans-serif;max-width:32em;margin:3em auto">\n'
        "<h1>歌の聞き比べ</h1><p>起動時の既定は <code>defs.lua</code> の <code>D.vocal.set</code> と <code>caller</code>。遊んでいる最中は L と V。</p>\n"
        + rows + "\n")
    print("できた。聞き比べ: vocal_check.html")


if __name__ == "__main__":
    try:
        main()
    except urllib.error.HTTPError as e:
        raise SystemExit(f"VOICEVOX のエラー {e.code}: {e.read().decode(errors='replace')}")
    except urllib.error.URLError:
        raise SystemExit("VOICEVOX につながらない。VOICEVOX.app を開いてから実行する")
