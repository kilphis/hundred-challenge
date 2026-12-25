"""顔アイコン(文字の絵)を PNG に焼く。pix/palette.txt の 12 色だけを使う。

uv run --no-project --with pillow --with numpy tools/pixkit/icon_bake.py face_smile face_sad ...
入力:  pix/icons/<名前>.txt   … 1 文字 = 1 ドット。'.' は透明。大きさは自由(目安 32×32)。全アイコン同じ大きさにする
出力:  game/icons/<名前>.png   … 等倍
       pix/out/icons_sheet.png … 並べた一覧(8 倍。見るのはこれ 1 枚)
       pix/out/icons_lint.txt  … 色の表に無い文字、大きさのばらつき、色数
引数なしなら pix/icons/*.txt を全部焼く。
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from core import PIX, ROOT, palette, read_grid, render, scaled

S = 8
BG = (69, 69, 79, 255)


def main():
    names = sys.argv[1:] or sorted(p.stem for p in (PIX / "icons").glob("*.txt"))
    if not names:
        print("pix/icons/*.txt が無い")
        return
    pal = palette()
    outdir = ROOT / "game" / "icons"
    outdir.mkdir(parents=True, exist_ok=True)
    grids, msgs, used = {}, [], set()
    for n in names:
        g = read_grid(PIX / "icons" / f"{n}.txt")
        grids[n] = g
        bad = set(np.unique(g)) - {"."} - set(pal)
        if bad:
            msgs.append(f"[色] {n}: 色の表に無い文字 {sorted(bad)}")
        used |= set(np.unique(g)) - {"."}
        Image.fromarray(render(g, pal)).save(outdir / f"{n}.png")
    sizes = {g.shape for g in grids.values()}
    if len(sizes) > 1:
        msgs.append("[大きさ] そろっていない: " + ", ".join(f"{n}={g.shape[1]}×{g.shape[0]}" for n, g in grids.items()))
    if len(used) > 12:
        msgs.append(f"[色] 全体で {len(used)} 色(上限 12)")

    h, w = max(g.shape[0] for g in grids.values()), max(g.shape[1] for g in grids.values())
    font = ImageFont.truetype("/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc", 12)
    cw, ch = w * S + 12, h * S + 24
    cols = min(len(names), 4)
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * cols, ch * rows), BG)
    d = ImageDraw.Draw(sheet)
    for i, n in enumerate(names):
        x0, y0 = (i % cols) * cw + 6, (i // cols) * ch + 4
        d.text((x0, y0), n, font=font, fill=(230, 230, 240, 255))
        sheet.alpha_composite(scaled(render(grids[n], pal), S), (x0, y0 + 18))
    sheet.save(PIX / "out" / "icons_sheet.png")
    report = "\n".join(msgs) + ("\n検査: 問題なし" if not msgs else f"\n検査: {len(msgs)} 件")
    (PIX / "out" / "icons_lint.txt").write_text(report + "\n")
    print(report)
    print(f"→ game/icons/*.png  pix/out/icons_sheet.png ({len(names)} 枚)")


if __name__ == "__main__":
    main()
