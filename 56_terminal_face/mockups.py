# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy"]
# ///
"""顔の案くらべ mockups.html を作る: uv run mockups.py(--sheet 画像.png で一覧を1枚に)"""

import base64
import io
import sys
from types import SimpleNamespace as NS

from PIL import Image

from looks import LOOKS, draw_look


def face(**k):
    return NS(**{**dict(jaw=0.0, blink_l=0.0, blink_r=0.0, wide=0.0, found=True), **k})


POSES = [("ふつう", face()), ("しゃべる", face(jaw=0.8)), ("ウインク", face(blink_l=1.0, jaw=0.25)), ("見開く", face(wide=1.0, jaw=0.4))]
SIZES = [(28, 24), (50, 44), (84, 74), (168, 148)]


def tag(img, cls=""):
    b = io.BytesIO()
    img.save(b, "PNG")
    return f'<img class="{cls}" src="data:image/png;base64,{base64.b64encode(b.getvalue()).decode()}">'


cards = {k: [(n, draw_look(f, 84, 74, L)) for n, f in POSES] for k, L in LOOKS.items()}
tests = {s: [(w, draw_look(POSES[0][1], w, h, LOOKS["A"], s)) for w, h in SIZES] for s in (1, 0)}

if "--sheet" in sys.argv:
    S = 3
    sheet = Image.new("RGB", (4 * 84 * S, 6 * 74 * S))
    rows = list(cards.values()) + list(tests.values())
    for r, row in enumerate(rows):
        for c, (_, im) in enumerate(row):
            sheet.paste(im.resize((84 * S, 74 * S), Image.NEAREST), (c * 84 * S, r * 74 * S))
    sheet.save(sys.argv[sys.argv.index("--sheet") + 1])

html = """<!doctype html><html lang="ja"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>ドット絵の顔 案くらべ</title><style>
body{background:#14141a;color:#e8e8ee;font:15px/1.7 system-ui,sans-serif;max-width:1100px;margin:0 auto;padding:24px 16px}
h1{font-size:22px}h2{font-size:17px;margin:32px 0 8px}.row{display:grid;grid-template-columns:repeat(4,1fr);gap:8px}
figure{margin:0}img{width:100%;display:block;image-rendering:pixelated;background:#000}figcaption{font-size:13px;color:#a5a5b5}
</style><h1>ドット絵の顔 案くらべ</h1><p>どれも端末で出せるドット数(幅84)で描いた静止画です。1つ選んでください。</p>"""
for k, row in cards.items():
    html += f"<h2>{k}. {LOOKS[k]['name']}</h2><div class=row>" + "".join(
        f"<figure>{tag(i)}<figcaption>{n}</figcaption></figure>" for n, i in row) + "</div>"
html += "<h2>雰囲気を決めているのは、ドット数か陰影か</h2><p>同じ A の顔で、横にドット数、縦に陰影だけを変えています。</p>"
for s, row in tests.items():
    html += "<div class=row>" + "".join(
        f"<figure>{tag(i)}<figcaption>幅{w}ドット・{'ベタ塗り' if s == 1 else '陰影あり'}</figcaption></figure>" for w, i in row) + "</div>"
open("mockups.html", "w").write(html + "</html>")
