"""部品シート(マゼンタ背景)から部品を切り出し、ドットの粒1つ=1画素に縮めて PNG にする。

uv run --no-project --with pillow --with numpy --with scipy tools/cut_parts.py
出力: game/parts/<名前>.png と game/parts/parts.json(部品ごとの大きさと、シート上の位置)
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "parts.jpeg"
OUT = ROOT / "game" / "parts"
DOT = 6.62  # シートのドット1粒の幅(FFT で測った)
PAD = 2     # 部品のまわりに足す透明の余白(ドット)

# シート上の部品の中心(元画像の座標)→ 名前。far = 奥側(画像の左)、near = 手前側(画像の右)
NAMES = {
    (1142, 318): "head", (706, 774): "torso", (1150, 714): "hips",
    (345, 680): "arm_up_far", (1535, 682): "arm_up_near",
    (297, 1013): "arm_lo_far", (1590, 995): "arm_lo_near",
    (1048, 1036): "thigh_far", (1279, 1028): "thigh_near",
    (995, 1447): "shin_far", (1328, 1430): "shin_near",
}


def main():
    rgb = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
    R, G, B = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # マゼンタらしさ: 赤と青が強く緑が弱い。JPEG のにじみも含めて抜く
    magenta = (np.minimum(R, B) - G) > 90
    fg = ndimage.binary_opening(~magenta, iterations=2)
    fg = ndimage.binary_erosion(fg, iterations=1)  # 縁のマゼンタ混じりを1画素削る
    lab, n = ndimage.label(fg)
    objs = ndimage.find_objects(lab)
    info = {}
    for i, (ys, xs) in enumerate(objs, start=1):
        if (lab[ys, xs] == i).sum() < 3000:
            continue
        cy, cx = (ys.start + ys.stop) / 2, (xs.start + xs.stop) / 2
        name = min(NAMES.items(), key=lambda kv: (kv[0][0] - cx) ** 2 + (kv[0][1] - cy) ** 2)[1]
        # ドットの格子に合わせて切る範囲を広げる
        gx0, gy0 = int(xs.start // DOT) - PAD, int(ys.start // DOT) - PAD
        gx1, gy1 = int(np.ceil(xs.stop / DOT)) + PAD, int(np.ceil(ys.stop / DOT)) + PAD
        w, h = gx1 - gx0, gy1 - gy0
        out = np.zeros((h, w, 4), np.uint8)
        m = lab == i
        for gy in range(h):
            y0, y1 = int(round((gy0 + gy) * DOT)), int(round((gy0 + gy + 1) * DOT))
            for gx in range(w):
                x0, x1 = int(round((gx0 + gx) * DOT)), int(round((gx0 + gx + 1) * DOT))
                if y0 < 0 or x0 < 0 or y1 > m.shape[0] or x1 > m.shape[1]:
                    continue
                cell = m[y0:y1, x0:x1]
                if cell.mean() < 0.5:
                    continue
                # 粒の中央寄りの画素の中央値(JPEG の縁のにじみを避ける)
                core = rgb[y0 + 1:y1 - 1, x0 + 1:x1 - 1][cell[1:-1, 1:-1]]
                if len(core) == 0:
                    core = rgb[y0:y1, x0:x1][cell]
                out[gy, gx, :3] = np.median(core, axis=0)
                out[gy, gx, 3] = 255
        Image.fromarray(out, "RGBA").save(OUT / f"{name}.png")
        info[name] = {"w": w, "h": h, "sheet_x": gx0, "sheet_y": gy0}
        print(f"{name:12s} {w}x{h} dots")
    (OUT / "parts.json").write_text(json.dumps(info, indent=1, ensure_ascii=False))


if __name__ == "__main__":
    main()
