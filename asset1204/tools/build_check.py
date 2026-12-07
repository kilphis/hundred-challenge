# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy"]
# ///
"""確認画面 check.html が読む check_data.js と、ほかのセッション向けの一覧 catalog.md を作る。
音を作り直したら、そのあと実行する。

    uv run tools/build_check.py

各フォルダの WAV を読み、長さ・音量・波形の概形・スペクトログラム・中身のハッシュを書き出す。
ハッシュが変わった音は、確認画面で「作り直した」になり、未確認に戻る(前のメモは残る)。
"""
import base64
import hashlib
import json
import wave
from datetime import datetime
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "check_data.js"
CATALOG = ROOT / "catalog.md"
FOLDERS = ["sfx", "bgm", "fx", "textures", "ui", "fonts", "models"]
WAVE_COLS, MINI_COLS = 800, 150          # 波形の概形の横の数(詳細 / 一覧)
SPEC_FRAMES, SPEC_BANDS = 120, 48         # スペクトログラムの横(時間)と縦(周波数)
SPEC_LO, SPEC_HI, SPEC_FLOOR = 50, 18000, -70  # 縦の範囲(Hz)と、黒になる dB

# 名前の頭 → まとまり
GROUP_OF = {"ui": "ui", "get": "get", "move": "move", "hit": "battle", "atk": "battle", "boom": "battle",
            "magic": "battle", "dead": "battle", "obj": "obj", "game": "game", "voice": "voice", "combo": "combo"}
GROUPS = [["ui", "画面操作"], ["get", "手に入れる・育つ"], ["move", "動き"], ["battle", "戦い"],
          ["obj", "世界の物"], ["game", "進行・勝ち負け"], ["voice", "会話の文字送り"], ["combo", "連続成功"],
          ["other", "その他"]]

# 何の音のつもりか(一覧もこの順に並ぶ)
DESC = {
    "ui_click": "ボタンを押した", "ui_hover": "ボタンにマウスが乗った", "ui_ok": "決定(2音で上がる)",
    "ui_cancel": "取り消し・戻る(2音で下がる)", "ui_error": "できない操作", "ui_open": "メニューを開く",
    "ui_close": "メニューを閉じる", "ui_toggle": "オン/オフの切り替え", "ui_type": "文字を1つ打った",
    "ui_page": "ページをめくる",
    "get_coin": "コインを拾った", "get_gem": "宝石を拾った", "get_item": "アイテムを手に入れた",
    "get_key": "鍵を拾った", "get_heal": "回復した", "get_power": "パワーアップ(8音で上がる)",
    "get_levelup": "レベルアップ",
    "move_jump": "ジャンプ", "move_jump2": "空中でもう一段ジャンプ", "move_land": "着地",
    "move_dash": "ダッシュ(風を切る)", "move_step_grass": "足音・草", "move_step_stone": "足音・石",
    "move_step_wood": "足音・木の床", "move_step_snow": "足音・雪", "move_splash": "水に飛び込む",
    "move_warp": "ワープ",
    "hit_light": "軽い打撃が当たった", "hit_heavy": "重い打撃が当たった", "hit_crit": "会心の一撃",
    "hit_block": "盾や刃で受け止めた(金属)", "atk_slash": "剣を振る(空振り)", "atk_slash_big": "大きく薙ぎ払う",
    "atk_arrow": "矢を放つ", "atk_gun": "銃を撃つ", "atk_laser": "レーザーを撃つ",
    "atk_charge": "力をためる(1.2秒かけて上がる)", "boom_small": "小さな爆発", "boom_big": "大きな爆発",
    "magic_fire": "炎の魔法", "magic_ice": "氷の魔法", "magic_thunder": "雷の魔法", "dead_enemy": "敵が倒れた",
    "obj_door": "扉がきしんで閉まる", "obj_chest": "宝箱を開ける", "obj_switch": "スイッチを入れる",
    "obj_drop": "水滴が落ちる", "obj_glass": "ガラスが割れる", "obj_wood": "木を叩く", "obj_stone": "重い石を引きずる",
    "game_count": "カウントダウンの1音", "game_start": "スタートの合図", "game_correct": "正解",
    "game_wrong": "不正解", "game_win": "勝ち(ファンファーレ)", "game_lose": "負け", "game_timeup": "時間切れ",
    "game_drumroll": "ドラムロールから発表",
    "voice_low": "文字送り・低い声", "voice_mid": "文字送り・ふつうの声", "voice_high": "文字送り・高い声",
    "voice_robot": "文字送り・ロボット",
}
for _i in range(1, 9):
    DESC[f"combo_{_i}"] = f"連続成功 {_i} 回目(1音ずつ上がる)"


def pattern(name):
    """1回では判断しにくい音を、使うときの形で鳴らす → (ボタンの文字, [[名前, 開始ミリ秒], ...])"""
    if name.startswith("voice_"):
        return "文字送り 12文字", [[name, i * 80] for i in range(12)]
    if name.startswith("move_step_"):
        return "歩く 6歩", [[name, i * 320] for i in range(6)]
    if name.startswith("combo_"):
        return "1〜8回目を続けて", [[f"combo_{i}", (i - 1) * 260] for i in range(1, 9)]
    if name == "ui_type":
        gaps = np.random.default_rng(7).uniform(70, 160, 9)
        return "タイピング 10打", [[name, int(t)] for t in np.concatenate([[0], np.cumsum(gaps)])]
    if name == "ui_hover":
        return "ボタンを順になぞる 4回", [[name, i * 170] for i in range(4)]
    if name == "game_count":
        return "3・2・1・スタート", [[name, 0], [name, 1000], [name, 2000], ["game_start", 3000]]
    if name == "get_coin":
        return "6枚続けて拾う", [[name, i * 110] for i in range(6)]
    if name == "hit_light":
        return "3連打", [[name, i * 150] for i in range(3)]
    return None, None


def b64(a):
    return base64.b64encode(np.ascontiguousarray(a).tobytes()).decode()


def read_wav(p):
    with wave.open(str(p)) as w:
        sr, ch, sw, n = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.getnframes()
        raw = w.readframes(n)
    if sw != 2:
        raise SystemExit(f"{p.name}: 16bit 以外の WAV は未対応")
    x = np.frombuffer(raw, "<i2").astype(np.float64) / 32768
    if ch > 1:
        x = x.reshape(-1, ch).mean(1)
    return x, sr, ch


def envelope(x, cols):
    """横 cols 個の区間ごとの最小・最大(int8 を交互に並べる)"""
    edges = np.linspace(0, len(x), cols + 1).astype(int)
    out = np.zeros(cols * 2)
    for i in range(cols):
        a = min(edges[i], len(x) - 1)
        seg = x[a:max(edges[i + 1], a + 1)]
        out[2 * i], out[2 * i + 1] = seg.min(), seg.max()
    return b64(np.clip(np.round(out * 127), -127, 127).astype(np.int8))


def spectrogram(x, sr, n=1024):
    """時間 SPEC_FRAMES × 周波数 SPEC_BANDS(対数)の強さを 0〜255 で。音ごとに一番強い所を 255 にする"""
    pad = np.pad(x, (n // 2, n // 2))
    starts = np.linspace(0, len(x), SPEC_FRAMES).astype(int)
    segs = np.stack([pad[s:s + n] for s in starts]) * np.hanning(n)
    power = np.abs(np.fft.rfft(segs, axis=1)) ** 2
    freqs = np.fft.rfftfreq(n, 1 / sr)
    edges = np.geomspace(SPEC_LO, SPEC_HI, SPEC_BANDS + 1)
    bands = np.zeros((SPEC_FRAMES, SPEC_BANDS))
    for b in range(SPEC_BANDS):
        m = (freqs >= edges[b]) & (freqs < edges[b + 1])
        if m.any():
            bands[:, b] = power[:, m].mean(1)
        else:  # 低い所は FFT の目より帯が細いので、いちばん近い目を使う
            bands[:, b] = power[:, np.argmin(np.abs(freqs - np.sqrt(edges[b] * edges[b + 1])))]
    db = 10 * np.log10(bands + 1e-14)
    db -= db.max()
    return b64(np.round(np.clip(1 - db / SPEC_FLOOR, 0, 1) * 255).astype(np.uint8))


def item(p):
    x, sr, ch = read_wav(p)
    name = p.stem
    label, pat = pattern(name)
    head = name.split("_")[0]
    return {
        "name": name, "file": p.relative_to(ROOT).as_posix(), "folder": p.parent.name,
        "group": GROUP_OF.get(head, "other"), "desc": DESC.get(name, ""),
        "dur": round(len(x) / sr, 4), "sr": sr, "ch": ch,
        "peak": round(20 * np.log10(max(np.abs(x).max(), 1e-9)), 1),
        "rms": round(20 * np.log10(max(np.sqrt(np.mean(x ** 2)), 1e-9)), 1),
        "hash": hashlib.md5(p.read_bytes()).hexdigest()[:10],
        "wave": envelope(x, WAVE_COLS), "mini": envelope(x, MINI_COLS),
        "spec": spectrogram(x, sr), "pattern_label": label, "pattern": pat,
    }


def pattern_text(it):
    """使うときの形を一言で。鳴らす間が一定なら、その間も付ける"""
    if not it["pattern"]:
        return ""
    starts = [t for _, t in it["pattern"]]
    gaps = {b - a for a, b in zip(starts, starts[1:])}
    return it["pattern_label"] + (f"({gaps.pop()}ms おき)" if len(gaps) == 1 else "")


def write_catalog(items, folders):
    """ほかのセッションが素材を選ぶための一覧。中身が同じなら同じ文になるよう、日時は入れない"""
    lines = ["# asset1204 の素材一覧", "",
             "`uv run tools/build_check.py` が作る。手で編集しない(何の音かは `tools/build_check.py` の `DESC`)。",
             "使い方は `README.md`、耳で確かめるのは `check.html`。", "",
             "| フォルダ | 数 |", "|---|---|"]
    lines += [f"| `{f}/` | {n} |" for f, n in folders.items()]
    for key, label in GROUPS:
        its = [it for it in items if it["group"] == key]
        if its:
            lines += ["", f"## {label}({len(its)})", "",
                      "| ファイル | 何の音 | 長さ(秒) | 使うときの形 |", "|---|---|---|---|"]
            lines += [f"| `{it['file']}` | {it['desc']} | {it['dur']:.2f} | {pattern_text(it)} |" for it in its]
    CATALOG.write_text("\n".join(lines) + "\n")


def main():
    order = {n: i for i, n in enumerate(DESC)}
    wavs = sorted(ROOT.glob("*/*.wav"), key=lambda p: (order.get(p.stem, len(order)), p.stem))
    items = [item(p) for p in wavs if p.parent.name != "tools"]
    folders = {f: sum(1 for q in (ROOT / f).glob("*") if not q.name.startswith(".")) if (ROOT / f).is_dir() else 0
               for f in FOLDERS}
    data = {"generated": datetime.now().strftime("%Y-%m-%d %H:%M"), "groups": GROUPS, "folders": folders,
            "spec": {"frames": SPEC_FRAMES, "bands": SPEC_BANDS, "lo": SPEC_LO, "hi": SPEC_HI, "floor": SPEC_FLOOR},
            "items": items}
    OUT.write_text("// uv run tools/build_check.py が作る。手で編集しない\nwindow.ASSET_DATA = "
                   + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + ";\n")
    write_catalog(items, folders)
    missing = [it["name"] for it in items if not it["desc"]]
    print(f"{len(items)} 個 → {OUT.name}({OUT.stat().st_size / 1e6:.2f} MB)・{CATALOG.name}")
    if missing:
        print("説明が無い音:", ", ".join(missing))


main()
