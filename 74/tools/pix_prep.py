"""立ち絵(マゼンタ背景)を、手でコマを描ける大きさ・色数のドット絵に落とす。

uv run --no-project --with pillow --with numpy tools/pix_prep.py <高さ(ドット)> <色数> <出力.png>
- 背景を抜き、ブロックごとの「最も多い色」で縮める(平均しないので色が混ざらない)
- 色は k-means で N 色に減らす(ディザなし)。透明か不透明かの2値
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "stand.jpg"


def load_fg():
    a = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
    R, G, B = a[..., 0], a[..., 1], a[..., 2]
    fg = ~((np.minimum(R, B) - G) > 90)
    ys, xs = np.where(fg)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    return a[y0:y1, x0:x1], fg[y0:y1, x0:x1]


def shrink(a, fg, h):
    s = a.shape[0] / h
    w = int(np.ceil(a.shape[1] / s))
    out = np.zeros((h, w, 3), np.float32)
    alpha = np.zeros((h, w), bool)
    for j in range(h):
        for i in range(w):
            ys = slice(int(j * s), max(int((j + 1) * s), int(j * s) + 1))
            xs = slice(int(i * s), max(int((i + 1) * s), int(i * s) + 1))
            m = fg[ys, xs]
            if m.mean() < 0.5:
                continue
            px = a[ys, xs][m]
            # 中央付近の色の中央値(縁の混ざりを避ける)
            out[j, i] = np.median(px, axis=0)
            alpha[j, i] = True
    return out, alpha


def kmeans(px, k, it=30):
    rng = np.random.default_rng(0)
    c = px[rng.choice(len(px), k, replace=False)]
    for _ in range(it):
        d = ((px[:, None, :] - c[None]) ** 2).sum(-1)
        lab = d.argmin(1)
        for q in range(k):
            if (lab == q).any():
                c[q] = px[lab == q].mean(0)
    return c, lab


def main():
    h, k, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
    a, fg = load_fg()
    rgb, alpha = shrink(a, fg, h)
    c, lab = kmeans(rgb[alpha], k)
    img = np.zeros((*alpha.shape, 4), np.uint8)
    img[alpha, :3] = np.clip(c[lab], 0, 255).astype(np.uint8)
    img[alpha, 3] = 255
    Image.fromarray(img).save(out)
    print(out, img.shape[1], "x", img.shape[0], k, "色")


if __name__ == "__main__":
    main()
