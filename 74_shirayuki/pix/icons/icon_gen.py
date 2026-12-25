"""顔アイコン 4 枚を作る下書きスクリプト(輪郭を全表情で同一にするため、
輪郭=関数、表情=目・眉・口だけの差し替えで文字の絵を書き出す)。
uv run --no-project icon_gen.py  → icon_neutral.txt など 4 ファイル
"""
import math
from pathlib import Path

W = H = 32
OUT = Path(__file__).parent


def blank():
    return [["."] * W for _ in range(H)]


def put(g, x, y, c):
    if 0 <= x < W and 0 <= y < H:
        g[y][x] = c


def hrun(g, y, x0, x1, c):
    for x in range(x0, x1 + 1):
        put(g, x, y, c)


def base():
    g = blank()
    # ---- 体: カーディガン ----
    body = {24: (8, 25), 25: (5, 28), 26: (3, 29), 27: (2, 30), 28: (1, 30)}
    for y in range(24, 32):
        l, r = body.get(y, (0, 31))
        hrun(g, y, l, r, "7")
        put(g, l, y, "4")
        put(g, r, y, "4")
    for y in range(26, 32):  # 右肩側(光は左上)の影
        hrun(g, y, 26 + (y - 26) // 2 * 0, 29 if y < 28 else 30, "4")
    for y in range(28, 32):
        hrun(g, y, 27, 30, "4")
    # 襟のV
    for i, y in enumerate(range(24, 28)):
        put(g, 13 + i, y, "4")
        put(g, 21 - i, y, "4")
    # シャツ・首
    hrun(g, 23, 15, 19, "9")
    hrun(g, 24, 14, 20, "b"); hrun(g, 24, 16, 18, "9")
    hrun(g, 25, 14, 20, "b"); put(g, 17, 25, "8")
    hrun(g, 26, 15, 19, "b"); hrun(g, 26, 15, 16, "8")
    hrun(g, 27, 16, 18, "b")
    put(g, 17, 28, "b")
    for y in range(28, 32):  # 前立て
        put(g, 17, y, "4")
    put(g, 17, 29, "0"); put(g, 17, 31, "0")
    # ヘッドホン(紺): 近い耳あて・遠い耳あて
    for cx, cy, rx, ry in ((9.0, 26.3, 3.7, 3.9), (23.5, 25.6, 3.0, 3.3)):
        cells = set()
        for y in range(H):
            for x in range(W):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    cells.add((x, y))
        for (x, y) in cells:
            edge = any((x + dx, y + dy) not in cells for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            put(g, x, y, "0" if edge else "1")
        # つやの 2px
        put(g, int(cx - rx + 2.2), int(cy - ry + 2.0), "2")
        put(g, int(cx - rx + 2.2), int(cy - ry + 3.0), "2")
    # ---- 髪 ----
    L = {0: 11, 1: 8, 2: 6, 3: 5, 4: 4, 5: 4}
    R = {0: 19, 1: 22, 2: 24, 3: 25, 4: 26, 5: 27, 6: 27}
    for y in range(0, 23):
        l = L.get(y, 3 if y < 20 else 3 if y < 22 else 4)
        r = R.get(y, 28 if y < 20 else 27 if y == 20 else 26)
        if y == 22:
            r = -1
        if r < l:
            continue
        hrun(g, y, l, r, "b")
        put(g, l, y, "3")
        put(g, r, y, "3")
    hrun(g, 0, 11, 19, "3")
    hrun(g, 22, 4, 8, "3")
    # 髪の下端(切りっぱなしのガタガタ)
    put(g, 3, 21, "3"); put(g, 3, 22, "."); put(g, 4, 21, "5"); put(g, 8, 21, "3"); put(g, 6, 22, "."); put(g, 5, 22, "3")
    put(g, 7, 22, "3"); put(g, 26, 21, "3"); put(g, 25, 21, "3"); put(g, 27, 20, "3")
    # ---- 顔(肌) ----
    skin = {12: (10, 23), 13: (9, 24), 14: (9, 24), 15: (9, 24), 16: (9, 24), 17: (10, 24),
            18: (10, 23), 19: (11, 23), 20: (12, 22), 21: (13, 21), 22: (15, 19)}
    for y, (l, r) in skin.items():
        hrun(g, y, l, r, "9")
        put(g, l, y, "6" if y > 16 else "9")
        put(g, r, y, "6")
    hrun(g, 21, 13, 21, "6"); hrun(g, 22, 15, 19, "6")  # あごの縁
    # 前髪の下端のギザギザ(肌に垂れる毛先)
    for x in (10, 11, 15, 16, 21, 22):
        put(g, x, 12, "b")
    for x in (11, 22):
        put(g, x, 13, "8")
    for x in (10, 12, 14, 17, 20, 23):
        put(g, x, 12, "6")  # 前髪の下の影
    # 髪のすじ・影
    for y in range(12, 21):
        put(g, 8, y, "5"); put(g, 25, y, "5")
    for y in range(14, 20):
        put(g, 6, y, "8")
    for y in range(3, 12):
        put(g, 16, y, "5") if y < 11 else None
    for (x, y0, y1) in ((12, 8, 11), (20, 7, 11), (9, 9, 11), (5, 8, 12)):
        for y in range(y0, y1 + 1):
            put(g, x, y, "5")
    for (x, y) in ((13, 2), (19, 3), (9, 5), (23, 5), (7, 8)):
        put(g, x, y, "8")
    for x in range(12, 20):
        put(g, x, 1, "b")
    hrun(g, 11, 8, 25, "5")  # 前髪の裏の影
    hrun(g, 11, 12, 13, "b"); hrun(g, 11, 17, 19, "b"); hrun(g, 11, 22, 23, "b")
    # 鼻
    put(g, 18, 17, "6")
    return g


def rows(g):
    return "\n".join("".join(r) for r in g) + "\n"


def face(kind):
    g = base()
    if kind == "neutral":
        hrun(g, 14, 11, 15, "0"); hrun(g, 14, 20, 22, "0")
        for x, c in zip(range(12, 16), "aaba"):
            put(g, x, 15, c)
        for x, c in zip(range(20, 23), "aab"):
            put(g, x, 15, c)
        hrun(g, 16, 13, 14, "a"); put(g, 21, 16, "a")
        hrun(g, 19, 17, 18, "3")
    elif kind == "smile":
        # 目を閉じた弧(^ ^)
        hrun(g, 14, 13, 14, "0"); put(g, 12, 15, "0"); put(g, 15, 15, "0")
        put(g, 21, 14, "0"); put(g, 20, 15, "0"); put(g, 22, 15, "0")
        for x in (11, 12): put(g, x, 17, "6")
        for x in (21, 22): put(g, x, 17, "6")
        # 口: 開いた笑い
        put(g, 15, 18, "3"); put(g, 21, 18, "3")
        hrun(g, 19, 16, 20, "0")
        hrun(g, 20, 17, 19, "6")
    elif kind == "surprise":
        # 眉を上げ、目を丸く
        hrun(g, 12, 12, 14, "3"); hrun(g, 12, 20, 22, "3")
        hrun(g, 13, 12, 15, "0"); hrun(g, 13, 20, 22, "0")
        for x, c in zip(range(11, 16), "0aaa0"): put(g, x, 14, c)
        for x, c in zip(range(11, 16), "0abb0"): put(g, x, 15, c)
        for x, c in zip(range(11, 16), "9aaa9"): put(g, x, 16, c)
        for x, c in zip(range(19, 23), "0aa0"): put(g, x, 14, c)
        for x, c in zip(range(19, 23), "0ab0"): put(g, x, 15, c)
        for x, c in zip(range(19, 23), "9aa9"): put(g, x, 16, c)
        put(g, 12, 16, "a"); put(g, 14, 16, "a")
        hrun(g, 19, 17, 18, "0"); hrun(g, 20, 17, 18, "0"); hrun(g, 21, 17, 18, "6")
        put(g, 16, 20, "3"); put(g, 19, 20, "3"); put(g, 16, 19, "3"); put(g, 19, 19, "3")
    elif kind == "trouble":
        # 八の字の眉
        hrun(g, 12, 13, 14, "3"); hrun(g, 13, 11, 12, "3")
        hrun(g, 12, 20, 21, "3"); hrun(g, 13, 22, 23, "3")
        hrun(g, 14, 11, 15, "0"); hrun(g, 14, 20, 22, "0")
        for x, c in zip(range(12, 16), "abaa"): put(g, x, 15, c)
        for x, c in zip(range(20, 23), "aba"): put(g, x, 15, c)
        hrun(g, 16, 12, 15, "a"); hrun(g, 16, 20, 22, "a")
        for x in (12, 15): put(g, x, 16, "9")
        put(g, 20, 16, "9"); put(g, 22, 16, "9")
        # 目の下のうるみ
        put(g, 13, 17, "6"); put(g, 14, 17, "6"); put(g, 21, 17, "6")
        # への字の口
        hrun(g, 19, 17, 19, "3"); put(g, 16, 20, "3"); put(g, 20, 20, "3")
    return g


if __name__ == "__main__":
    for k in ("neutral", "smile", "surprise", "trouble"):
        (OUT / f"icon_{k}.txt").write_text(rows(face(k)))
    print("ok")
