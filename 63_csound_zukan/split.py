# /// script
# dependencies = ["mido"]
# ///
"""ピアノ用 MIDI(右手・左手)を、defs.py の表にしたがって 3人(violin / trumpet / piano)に分け直す。

使い方: uv run split.py [元のMIDI] [出力MIDI]   (省略時はフォルダ内の元 MIDI → ensemble.mid)
"""
import glob
import sys
from collections import defaultdict

import mido

from defs import CHANNEL, SECTIONS


def read_notes(track):
    """トラックを (開始tick, 終了tick, 音番号, 強さ) のリストにする。MIDI は「押した」「離した」が別の行なので組にする"""
    now, pressed, notes = 0, {}, []
    for msg in track:
        now += msg.time
        if msg.type == "note_on" and msg.velocity > 0:
            pressed[msg.note] = (now, msg.velocity)
        elif msg.type in ("note_off", "note_on") and msg.note in pressed:
            start, vel = pressed.pop(msg.note)
            notes.append((start, now, msg.note, vel))
    return notes


def roles_of_right_hand(notes):
    """同じ瞬間に始まる音をまとめ、いちばん上を melody、残りを harmony にする"""
    by_start = defaultdict(list)
    for n in notes:
        by_start[n[0]].append(n)
    out = []
    for group in by_start.values():
        group.sort(key=lambda n: n[2], reverse=True)   # 高い音から順に
        out.append((group[0], "melody"))
        out += [(n, "harmony") for n in group[1:]]
    return out


def who_plays(bar, role):
    """その小節でその役(melody / harmony / left)を弾く楽器"""
    col = {"melody": 1, "harmony": 2, "left": 3}[role]
    current = SECTIONS[0]
    for row in SECTIONS:
        if row[0] <= bar:
            current = row
    return current[col]


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else next(p for p in glob.glob("*.mid") if p != "ensemble.mid")
    dst = sys.argv[2] if len(sys.argv) > 2 else "ensemble.mid"
    mid = mido.MidiFile(src)
    tpb = mid.ticks_per_beat
    ticks_per_bar = tpb * 4          # 拍子の指定が無いので 4/4

    right, left = (read_notes(t) for t in mid.tracks[:2])
    tagged = roles_of_right_hand(right) + [(n, "left") for n in left]

    # 楽器ごとに「押す」「離す」を時刻つきで並べる
    events = defaultdict(list)
    count = defaultdict(int)
    for (start, end, note, vel), role in tagged:
        bar = start // ticks_per_bar + 1
        inst = who_plays(bar, role)
        ch = CHANNEL[inst]
        events[inst].append((start, 1, mido.Message("note_on", channel=ch, note=note, velocity=vel)))
        events[inst].append((end, 0, mido.Message("note_off", channel=ch, note=note, velocity=0)))
        count[inst] += 1

    # テンポなどの指示(meta)は先頭のトラックにまとめて残す
    conductor = []
    for t in mid.tracks:
        now = 0
        for msg in t:
            now += msg.time
            if msg.is_meta and msg.type != "end_of_track":
                conductor.append((now, 0, msg))

    out = mido.MidiFile(type=1, ticks_per_beat=tpb)
    for name, evs in [("conductor", conductor)] + sorted(events.items()):
        track = mido.MidiTrack()
        track.append(mido.MetaMessage("track_name", name=name, time=0))
        prev = 0
        for tick, _, msg in sorted(evs, key=lambda e: (e[0], e[1])):   # 同じ時刻なら「離す」を先に
            track.append(msg.copy(time=tick - prev))
            prev = tick
        out.tracks.append(track)
    out.save(dst)

    print(f"{src} → {dst}")
    for inst in ("violin", "trumpet", "piano"):
        print(f"  {inst:8s} {count[inst]:4d} 音")

    # 小節 → 秒 の対応表(8小節ごと)。割り当てを決めるときの目安
    print("小節 → 秒:", end="")
    for bar in range(1, int(max(e for _, e, _, _ in right + left) // ticks_per_bar) + 2, 8):
        sec = mido.tick2second((bar - 1) * ticks_per_bar, tpb, 405405)   # 冒頭のテンポ(148 BPM)で換算
        print(f"  {bar}={int(sec // 60)}:{int(sec % 60):02d}", end="")
    print()


if __name__ == "__main__":
    main()
