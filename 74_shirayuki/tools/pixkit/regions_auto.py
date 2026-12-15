"""pix/base.txt から部位の地図の下書き pix/regions_auto.txt を作る(行の範囲と色の決め打ち)。
仕上げは Claude が pix/regions.txt に手で直す。このスクリプトは regions.txt を上書きしない。

uv run --no-project --with pillow --with numpy tools/pixkit/regions_auto.py
"""
import numpy as np

from core import PIX, read_grid, write_grid

SKIN = set("96")


def main():
    g = read_grid(PIX / "base.txt")
    h, w = g.shape
    r = np.full(g.shape, ".", "<U1")
    for (y, x), ch in np.ndenumerate(g):
        if ch == ".":
            continue
        if y <= 21:                                   # 頭
            if 12 <= y <= 14 and 14 <= x <= 23 and ch in "0a":
                r[y, x] = "e"
            elif ch in SKIN and 13 <= x <= 24 and y >= 11:
                r[y, x] = "f"
            elif y >= 15 and (x <= 10 or x >= 26):
                r[y, x] = "t"                         # 髪先
            else:
                r[y, x] = "h"
        elif y <= 27 and ch in "012" and 9 <= x <= 26:
            r[y, x] = "p"                             # ヘッドホン
        elif y <= 27 and ch in SKIN:
            r[y, x] = "f"                             # 首
        elif y <= 50:
            r[y, x] = "s" if (x <= 8 or x >= 26) else "c"
        elif y <= 54:
            r[y, x] = "k"                             # 裾
        elif y <= 59 and (x <= 8 or x >= 27):
            r[y, x] = "n"                             # 手
        elif y <= 58 and ch in "b8":
            r[y, x] = "w"                             # シャツの裾(止める線)
        elif y <= 87 or ch in "012":
            r[y, x] = "j"
        else:
            r[y, x] = "o"                             # 靴
    # 左右に分かれる部位は、画像の右側を大文字にする(髪先・袖・手)
    for (y, x), ch in np.ndenumerate(r):
        if ch in "tsn" and x >= w // 2:
            r[y, x] = ch.upper()
    write_grid(PIX / "regions_auto.txt", r)
    print("pix/regions_auto.txt")


if __name__ == "__main__":
    main()
