# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy", "scipy"]
# ///
"""スプライトシートから 10 コマを切り出し、背景を透過にして sprites/ に書き出す。

実行: uv run prep_sprites.py
出力: sprites/flap_0..3.png (パタパタ), bound_0..5.png (バタッ→ヒューン)
全コマ同じ大きさのキャンバスに、重心を中央にして置く。
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
SRC = HERE / "assets" / "sparrow_pixelart_spritesheet_flap4_bound6.png"
OUT = HERE / "sprites"

# 表示 2576px 幅で測った枠 (x0, y0)。原寸 = ×1.04。枠は 365×307。
K = 1.04
FW, FH = 365, 307
FRAMES = {
    "flap_0": (505, 385), "flap_1": (905, 385), "flap_2": (1305, 385), "flap_3": (1705, 385),
    "bound_0": (104, 970), "bound_1": (505, 970), "bound_2": (905, 970),
    "bound_3": (1305, 970), "bound_4": (1705, 970), "bound_5": (2105, 970),
}
INSET = 10          # 枠線を避ける内側の余白 (表示px)
LABEL = (92, 48)    # 左上の "F-01" ラベルを消す範囲 (表示px)
SHRINK = 6.5        # AI絵のドット 1個 ≒ 原寸 6.5px。ここで本物のドットに縮める


def cut(img: Image.Image, x0: int, y0: int) -> Image.Image:
    box = [round(v * K) for v in (x0 + INSET, y0 + INSET, x0 + FW - INSET, y0 + FH - INSET)]
    crop = img.crop(box).convert("RGB")
    a = np.asarray(crop).astype(int)
    h, w, _ = a.shape
    # 背景色は枠の内側の四隅の中央値
    bg = np.median(np.stack([a[4, w - 6], a[h - 6, 6], a[h - 6, w - 6], a[4, w // 2]]), axis=0)
    near_bg = np.abs(a - bg).sum(axis=2) < 48
    # 縁につながった背景だけを背景とする(鳥の体の中の明るい所は残す)
    lab, _ = ndimage.label(near_bg)
    edge_ids = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bgmask = np.isin(lab, list(edge_ids))
    fg = ~bgmask
    lx, ly = (round(v * K) - round(INSET * K) for v in LABEL)
    fg[:ly, :lx] = False
    # 一番大きい塊だけ残す(ごみ除去)
    lab, n = ndimage.label(fg)
    if n > 1:
        sizes = ndimage.sum(fg, lab, range(1, n + 1))
        fg = lab == (1 + int(np.argmax(sizes)))
    fg = ndimage.binary_opening(fg, iterations=1) | (fg & ~ndimage.binary_erosion(fg, iterations=2))
    rgba = np.dstack([a.astype(np.uint8), (fg * 255).astype(np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def to_dots(im: Image.Image) -> Image.Image:
    """透過部分を避けて縮め、透明は 0/255 に二値化する。"""
    w, h = im.size
    small = im.resize((max(1, round(w / SHRINK)), max(1, round(h / SHRINK))), Image.BOX)
    arr = np.asarray(small).copy()
    arr[..., 3] = np.where(arr[..., 3] >= 128, 255, 0)
    # 縁の色にじみ(背景色が混ざる)を避けるため、透明の画素は黒にしておく
    arr[arr[..., 3] == 0] = 0
    return Image.fromarray(arr, "RGBA")


def main() -> None:
    OUT.mkdir(exist_ok=True)
    sheet = Image.open(SRC)
    dots = {}
    for name, (x0, y0) in FRAMES.items():
        im = cut(sheet, round(x0), round(y0))
        bb = im.getbbox()
        dots[name] = to_dots(im.crop(bb))
    # 共通キャンバス。重心が中央に来るように置く
    cents = {}
    for k, im in dots.items():
        al = np.asarray(im)[..., 3] > 0
        ys, xs = np.nonzero(al)
        cents[k] = (xs.mean(), ys.mean())
    cw = max(2 * max(c[0], im.width - c[0]) for (c, im) in ((cents[k], dots[k]) for k in dots))
    ch = max(2 * max(c[1], im.height - c[1]) for (c, im) in ((cents[k], dots[k]) for k in dots))
    cw, ch = int(cw) + 2, int(ch) + 2
    for k, im in dots.items():
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        cx, cy = cents[k]
        canvas.paste(im, (round(cw / 2 - cx), round(ch / 2 - cy)))
        canvas.save(OUT / f"{k}.png")
        print(k, im.size, "->", canvas.size)


if __name__ == "__main__":
    main()
