"""立ち絵(stand.png)を 34×96・12 色のドット絵に落とし、文字の絵(1文字=1ドット)にする。下ごしらえ専用。

uv run --no-project --with pillow --with numpy --with scipy tools/pix_base.py
出力: pix/base_auto.txt(文字の絵)と pix/palette.txt(文字 → 色)
- 背景を抜き、ブロックごとに「暗い線でないドット」の中央値の色で縮める
- 輪郭: シルエットの縁と、元の絵の暗い線が多いブロックを、その色を暗くした色にする
- 色は k-means で 12 色に。文字は暗い順に 0-9 a b、透明は '.'
仕上げ(顔・線の手直し)は Claude が pix/base.txt に手で書く。このスクリプトは base.txt を上書きしない。
"""
from pathlib import Path

import numpy as np
from scipy import ndimage

import pix_prep as P

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "pix"
H = 96
COLORS = 12
LINE_T = 0.35   # ブロックの中で元の暗い線が占める割合がこれを超えたら輪郭にする
DARK = 0.5      # 輪郭の色 = もとの色 × DARK
CHARS = "0123456789ab"


def main():
    a, fg = P.load_fg()
    lum = a @ np.array([0.299, 0.587, 0.114], np.float32)
    k = 31
    loc = ndimage.uniform_filter(np.where(fg, lum, 0), k) / np.maximum(
        ndimage.uniform_filter(fg.astype(np.float32), k), 1e-3)
    line = fg & (lum < loc - 35)

    s = a.shape[0] / H
    W = int(np.ceil(a.shape[1] / s))
    rgb = np.zeros((H, W, 3), np.float32)
    al = np.zeros((H, W), bool)
    lf = np.zeros((H, W))
    for j in range(H):
        for i in range(W):
            ys = slice(int(j * s), int((j + 1) * s))
            xs = slice(int(i * s), int((i + 1) * s))
            m = fg[ys, xs]
            if m.size == 0 or m.mean() < 0.5:
                continue
            al[j, i] = True
            nl = m & ~line[ys, xs]
            rgb[j, i] = np.median(a[ys, xs][nl if nl.sum() > 3 else m], 0)
            lf[j, i] = line[ys, xs][m].mean()

    edge = al & ~ndimage.binary_erosion(al, border_value=0)
    ol = edge | (al & (lf > LINE_T))
    rgb[ol] *= DARK

    c, lab = P.kmeans(rgb[al], COLORS)
    order = np.argsort(c @ np.array([0.299, 0.587, 0.114]))
    rank = np.empty(COLORS, int)
    rank[order] = np.arange(COLORS)
    grid = np.full((H, W), ".", "<U1")
    grid[al] = np.array(list(CHARS))[rank[lab]]

    OUT.mkdir(exist_ok=True)
    (OUT / "base_auto.txt").write_text("\n".join("".join(r) for r in grid) + "\n")
    pal = ["# 文字 色  (暗い順。名前は手で足してよい)"]
    for q in order:
        pal.append(f"{CHARS[rank[q]]} #{''.join(f'{int(v):02x}' for v in np.clip(c[q], 0, 255))}")
    (OUT / "palette.txt").write_text("\n".join(pal) + "\n")
    print(f"{W}x{H} {COLORS}色 → pix/base_auto.txt, pix/palette.txt")


if __name__ == "__main__":
    main()
