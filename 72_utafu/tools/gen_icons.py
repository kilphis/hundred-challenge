# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow"]
# ///
"""ホーム画面アイコン(icons/)を作る。オレンジ地に、クリーム色の「ふ」と、その上の ⌒(連結の記号)。
  uv run tools/gen_icons.py
maskable は端末が角を切るので、図柄は中央 80% に収めてある(全部これを使い回す)。"""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / "icons"
ACC, PAPER = (232, 98, 26), (251, 247, 239)
FONT = "/System/Library/Fonts/ヒラギノ丸ゴ ProN W4.ttc"


def make(size: int) -> Image.Image:
    S = size * 4  # 4 倍で描いて縮める(縁をなめらかに)
    im = Image.new("RGB", (S, S), ACC)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(FONT, int(S * 0.52))
    d.text((S / 2, S * 0.60), "ふ", font=f, fill=PAPER, anchor="mm")
    # ⌒ … ふ の上にかぶせる弧(中心線に沿って小さな円を並べる)
    w = int(S * 0.05)
    cx, cy, rx, ry = S * 0.5, S * 0.40, S * 0.22, S * 0.20
    for i in range(0, 261):
        a = math.radians(205 + i * 0.5)
        x, y = cx + rx * math.cos(a), cy + ry * math.sin(a)
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=PAPER)
    return im.resize((size, size), Image.LANCZOS)


OUT.mkdir(exist_ok=True)
for name, size in {"icon-192.png": 192, "icon-512.png": 512, "apple-touch-icon.png": 180}.items():
    make(size).save(OUT / name)
    print(OUT / name)
