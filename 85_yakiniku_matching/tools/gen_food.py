"""焼肉マッチングの食材イラスト(SVG)を生成する。
  uv run --no-project tools/gen_food.py
出力: img/<id>.svg(200x200・背景透明)と img/foods.json(id・名前・種類・主な色)
絵は全部ここで描く(外部素材なし)。直すときはこのファイルの該当関数だけ読めばいい。
"""
import json
import math
import random
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "img"


def blob(cx, cy, rx, ry, seed, n=11, j=0.07, rot=0):
    """ゆがんだ楕円のなめらかな閉パス。"""
    r = random.Random(seed)
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        k = 1 + r.uniform(-j, j)
        x, y = rx * k * math.cos(a), ry * k * math.sin(a)
        c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        pts.append((cx + x * c - y * s, cy + x * s + y * c))
    d = f"M{pts[0][0]:.1f} {pts[0][1]:.1f}"
    for i in range(n):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f"C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {p2[0]:.1f} {p2[1]:.1f}"
    return d + "Z"


def wave(y, x0=0, x1=200, amp=5, freq=0.05, phase=0, step=4):
    d = ""
    x = x0
    while x <= x1:
        yy = y + amp * math.sin(x * freq + phase)
        d += ("M" if not d else "L") + f"{x:.1f} {yy:.1f}"
        x += step
    return d


def svg(body, defs=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="200" height="200">'
            f'<defs>{defs}</defs>{body}</svg>')


def clip(cid, d):
    return f'<clipPath id="{cid}"><path d="{d}"/></clipPath>'


def shine(cx, cy, rx, ry, rot=-20, op=0.35):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" transform="rotate({rot} {cx} {cy})" fill="#fff" opacity="{op}"/>'


# ---------------------------------------------------------------- 肉
def karubi():
    d = blob(100, 100, 82, 54, 1, rot=-12)
    marb = "".join(
        f'<path d="{wave(60 + i * 17, amp=7 + (i % 2) * 3, freq=0.045 + i * 0.01, phase=i * 1.7)}" '
        f'stroke="#fde7d9" stroke-width="{5 - i % 3}" fill="none" stroke-linecap="round" opacity="0.9"/>' for i in range(6))
    body = (f'<path d="{d}" fill="#e2565f"/><g clip-path="url(#c)">{marb}</g>'
            f'<path d="{d}" fill="none" stroke="#8d2a33" stroke-width="4"/>' + shine(70, 78, 26, 8))
    return svg(body, clip("c", d))


def rosu():
    outer = blob(100, 100, 84, 58, 2, rot=-8)
    inner = blob(98, 104, 70, 44, 3, rot=-8)
    marb = "".join(f'<path d="{wave(88 + i * 16, 30, 170, 4, 0.06, i)}" stroke="#f6b9b0" stroke-width="3" fill="none" stroke-linecap="round"/>' for i in range(3))
    body = (f'<path d="{outer}" fill="#f8e8d2" stroke="#8d2a33" stroke-width="4"/>'
            f'<path d="{inner}" fill="#cc3a43"/><g clip-path="url(#c)">{marb}</g>'
            f'<path d="{inner}" fill="none" stroke="#a82c36" stroke-width="2"/>' + shine(72, 84, 24, 7))
    return svg(body, clip("c", inner))


def tan():
    r = random.Random(4)
    back = blob(112, 92, 62, 50, 5, rot=10)
    front = blob(92, 106, 66, 52, 6, rot=-6)
    dots = "".join(f'<circle cx="{r.uniform(40, 150):.1f}" cy="{r.uniform(60, 160):.1f}" r="{r.uniform(1.6, 3):.1f}" fill="#fbd3d2"/>' for _ in range(70))
    body = (f'<path d="{back}" fill="#e9959b" stroke="#a24850" stroke-width="4"/>'
            f'<path d="{front}" fill="#f2a8ac"/><g clip-path="url(#c)">{dots}</g>'
            f'<path d="{front}" fill="none" stroke="#a24850" stroke-width="4"/>' + shine(72, 82, 22, 8))
    return svg(body, clip("c", front))


def harami():
    d = blob(100, 100, 90, 36, 7, n=12, j=0.05, rot=-6)
    fib = "".join(f'<path d="M{20 + i * 7} 150 L{50 + i * 7} 50" stroke="{"#7e1f2b" if i % 2 else "#c4444f"}" stroke-width="2.4" opacity="0.7"/>' for i in range(24))
    body = (f'<path d="{d}" fill="#a62d3a"/><g clip-path="url(#c)">{fib}</g>'
            f'<path d="{d}" fill="none" stroke="#5e141d" stroke-width="4"/>' + shine(70, 88, 28, 6, -8, 0.3))
    return svg(body, clip("c", d))


def horumon():
    def ring(cx, cy, r, w):
        return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#9a7a52" stroke-width="{w + 7}"/>'
                f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#f6e6c6" stroke-width="{w}"/>'
                f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#f1b9a6" stroke-width="{w * 0.35}" stroke-dasharray="14 18" opacity="0.8"/>')
    body = (ring(70, 108, 34, 26) + ring(128, 90, 30, 24)
            + shine(60, 82, 10, 4, -30, 0.7) + shine(122, 66, 9, 4, -30, 0.7))
    return svg(body)


def liver():
    d = blob(100, 100, 78, 56, 8, rot=-10, j=0.09)
    holes = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#4b101b" opacity="0.55"/>' for x, y, r in [(70, 90, 4), (112, 112, 5), (130, 82, 3), (88, 126, 3.5), (150, 108, 3)])
    body = (f'<path d="{d}" fill="#7b2230" stroke="#3f0d16" stroke-width="4"/>{holes}'
            + shine(72, 78, 30, 9, -15, 0.4) + shine(128, 128, 14, 4, -15, 0.2))
    return svg(body)


def chicken():
    skin = blob(100, 100, 80, 58, 9, rot=-10, j=0.08)
    flesh = blob(102, 104, 62, 42, 10, rot=-10)
    pores = "".join(f'<circle cx="{x}" cy="{y}" r="2" fill="#d79a3c"/>' for x, y in [(36, 88), (44, 128), (60, 150), (150, 150), (166, 112), (160, 72), (118, 44), (74, 50)])
    body = (f'<path d="{skin}" fill="#f2c46d" stroke="#8a5a1d" stroke-width="4"/>{pores}'
            f'<path d="{flesh}" fill="#f7bba8"/>'
            f'<path d="{wave(96, 50, 150, 3, 0.1)}" stroke="#fbe0d3" stroke-width="3" fill="none"/>'
            + shine(78, 86, 22, 7))
    return svg(body)


def butabara():
    d = blob(100, 100, 82, 50, 11, n=12, j=0.04, rot=-6)
    layers = ["#ee8d92", "#fdf0e4", "#e57880", "#fdf0e4", "#ee8d92", "#fdf0e4", "#e57880"]
    stripes = "".join(f'<path d="{wave(52 + i * 15, -10, 210, 4, 0.05, i)}" stroke="{c}" stroke-width="16" fill="none"/>' for i, c in enumerate(layers))
    body = (f'<g clip-path="url(#c)"><rect width="200" height="200" fill="#ee8d92"/>{stripes}</g>'
            f'<path d="{d}" fill="none" stroke="#8d3b42" stroke-width="4"/>' + shine(68, 80, 24, 6, -8, 0.3))
    return svg(body, clip("c", d))


def sausage():
    def one(x1, y1, x2, y2):
        cuts = ""
        n = 5
        for i in range(1, n):
            t = i / n
            x, y = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
            cuts += f'<path d="M{x - 7:.1f} {y - 9:.1f}L{x + 7:.1f} {y + 9:.1f}" stroke="#6e2218" stroke-width="3" stroke-linecap="round"/>'
        return (f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#6e2218" stroke-width="40" stroke-linecap="round"/>'
                f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#d2573e" stroke-width="33" stroke-linecap="round"/>'
                f'<line x1="{x1}" y1="{y1 - 8}" x2="{x2}" y2="{y2 - 8}" stroke="#f08a6e" stroke-width="6" stroke-linecap="round" opacity="0.8"/>' + cuts)
    return svg(one(46, 70, 150, 54) + one(52, 138, 156, 122))


def ebi():
    path = "M142 52 C50 36 30 140 118 150"
    body = (f'<path d="M118 150 L170 128 L176 160 L150 176 Z" fill="#f08a4b" stroke="#a24a1c" stroke-width="4" stroke-linejoin="round"/>'
            f'<path d="{path}" fill="none" stroke="#a24a1c" stroke-width="44" stroke-linecap="round"/>'
            f'<path d="{path}" fill="none" stroke="#f59a58" stroke-width="37" stroke-linecap="round"/>'
            f'<path d="{path}" fill="none" stroke="#e0733a" stroke-width="37" stroke-dasharray="3 15"/>'
            f'<path d="M142 36 L172 24 L168 44 Z" fill="#f08a4b" stroke="#a24a1c" stroke-width="3" stroke-linejoin="round"/>'
            f'<path d="M160 56 Q184 44 190 20" fill="none" stroke="#a24a1c" stroke-width="3" stroke-linecap="round"/>'
            f'<circle cx="150" cy="58" r="5" fill="#2b2622"/>' + shine(60, 80, 8, 20, 25, 0.45))
    return svg(body)


# ---------------------------------------------------------------- 野菜
def piman():
    d = "M100 44 C152 32 172 92 152 140 C142 172 112 176 100 160 C88 176 58 172 48 140 C28 92 48 32 100 44Z"
    body = (f'<path d="{d}" fill="#53b04c" stroke="#256b27" stroke-width="4" stroke-linejoin="round"/>'
            f'<path d="M100 48 C92 90 96 130 100 160" fill="none" stroke="#2f8a35" stroke-width="3" opacity="0.7"/>'
            f'<rect x="91" y="20" width="18" height="30" rx="8" fill="#7a9a3a" stroke="#256b27" stroke-width="4"/>'
            + shine(64, 90, 8, 26, 12, 0.45))
    return svg(body)


def tamanegi():
    rings = "".join(
        f'<ellipse cx="100" cy="100" rx="{rx}" ry="{ry}" fill="{f}" stroke="#a46bb8" stroke-width="3"/>'
        for rx, ry, f in [(82, 66, "#f2dff0"), (66, 52, "#f8ecf7"), (50, 38, "#f2dff0"), (34, 25, "#f8ecf7"), (18, 12, "#f2dff0")])
    return svg(rings + shine(66, 76, 14, 5, -25, 0.6))


def shiitake():
    cracks = "".join(f'<path d="{p}" stroke="#f3e2c0" stroke-width="8" fill="none" stroke-linecap="round"/>'
                     for p in ["M100 40 L100 100", "M56 70 L100 100", "M144 70 L100 100", "M58 130 L100 100", "M142 130 L100 100", "M100 160 L100 100"])
    body = (f'<circle cx="100" cy="100" r="68" fill="#8a5a3b" stroke="#4a2c1a" stroke-width="4"/>'
            f'<circle cx="100" cy="100" r="68" fill="none" stroke="#b07a52" stroke-width="6" stroke-dasharray="2 10" opacity="0.6"/>'
            f'{cracks}' + shine(70, 70, 22, 9, -35, 0.3))
    return svg(body)


def corn():
    r = 0
    kern = ""
    for row in range(5):
        for col in range(9):
            kern += f'<circle cx="{34 + col * 16 + (row % 2) * 8}" cy="{72 + row * 14}" r="6.5" fill="#f9d84e" stroke="#c99a14" stroke-width="1.5"/>'
    d = "M26 62 Q26 60 30 60 L170 60 Q174 60 174 64 L174 142 Q174 146 170 146 L30 146 Q26 146 26 142 Z"
    body = (f'<g transform="rotate(-14 100 100)"><rect x="26" y="60" width="148" height="86" rx="40" fill="#e9bf2c" stroke="#8a6a0e" stroke-width="4"/>'
            f'<g clip-path="url(#c)">{kern}</g></g>')
    return svg(body, f'<clipPath id="c"><rect x="26" y="60" width="148" height="86" rx="40"/></clipPath>')


# ---------------------------------------------------------------- 添え物
def gohan():
    grains = "".join(
        f'<ellipse cx="{x}" cy="{y}" rx="6" ry="3" transform="rotate({a} {x} {y})" fill="#fff" stroke="#d9d4cc" stroke-width="1"/>'
        for x, y, a in [(70, 90, 20), (92, 76, -15), (116, 82, 30), (136, 98, -10), (82, 108, 5), (108, 104, 40), (126, 118, -25), (60, 114, 15), (100, 92, -35)])
    body = (f'<path d="M30 114 Q100 34 170 114 Z" fill="#fdfdfb" stroke="#bdb6aa" stroke-width="3"/>{grains}'
            f'<path d="M24 108 L176 108 Q172 172 100 172 Q28 172 24 108 Z" fill="#3b6fa6" stroke="#1f3d63" stroke-width="4" stroke-linejoin="round"/>'
            f'<path d="M44 128 Q100 144 156 128" fill="none" stroke="#9cc0e6" stroke-width="3" opacity="0.7"/>')
    return svg(body)


def lemon():
    segs = "".join(f'<path d="M100 100 L{100 + 56 * math.cos(math.radians(a)):.1f} {100 + 56 * math.sin(math.radians(a)):.1f}" stroke="#fdf6c6" stroke-width="4"/>' for a in range(0, 360, 45))
    body = (f'<circle cx="100" cy="100" r="76" fill="#f4dd3a" stroke="#a88f0c" stroke-width="4"/>'
            f'<circle cx="100" cy="100" r="64" fill="#fdf6c6"/>'
            f'<circle cx="100" cy="100" r="58" fill="#f6e45a"/>{segs}'
            f'<circle cx="100" cy="100" r="6" fill="#fdf6c6"/>' + shine(76, 74, 16, 5, -35, 0.5))
    return svg(body)


FOODS = [
    # id, 名前, 種類, 関数
    ("karubi", "カルビ", "meat", karubi),
    ("rosu", "ロース", "meat", rosu),
    ("tan", "タン", "meat", tan),
    ("harami", "ハラミ", "meat", harami),
    ("horumon", "ホルモン", "meat", horumon),
    ("liver", "レバー", "meat", liver),
    ("chicken", "とりもも", "meat", chicken),
    ("butabara", "豚バラ", "meat", butabara),
    ("sausage", "ウインナー", "meat", sausage),
    ("ebi", "エビ", "seafood", ebi),
    ("piman", "ピーマン", "veg", piman),
    ("tamanegi", "玉ねぎ", "veg", tamanegi),
    ("shiitake", "しいたけ", "veg", shiitake),
    ("corn", "とうもろこし", "veg", corn),
    ("gohan", "ごはん", "side", gohan),
    ("lemon", "レモン", "side", lemon),
]

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for fid, _, _, fn in FOODS:
        (OUT / f"{fid}.svg").write_text(fn(), encoding="utf-8")
    (OUT / "foods.json").write_text(
        json.dumps([{"id": i, "name": n, "kind": k, "file": f"{i}.svg"} for i, n, k, _ in FOODS], ensure_ascii=False, indent=2),
        encoding="utf-8")
    cells = "".join(f'<figure><img src="{i}.svg"><figcaption>{n}<small>{k} · {i}</small></figcaption></figure>' for i, n, k, _ in FOODS)
    (OUT / "sheet.html").write_text(
        '<!doctype html><meta charset="utf-8"><title>焼肉マッチング 食材イラスト</title>'
        '<style>body{margin:0;padding:24px;background:#fbf8f3;font:15px "Hiragino Sans",sans-serif;color:#2b2622}'
        'main{display:grid;grid-template-columns:repeat(4,1fr);gap:14px;max-width:880px;margin:auto}'
        'figure{margin:0;background:#fff;border:1px solid #e8dfd3;border-radius:12px;padding:10px;text-align:center}'
        'img{width:100%;max-width:170px}figcaption{font-weight:600}small{display:block;color:#7a6f66;font-weight:400;font-size:12px}</style>'
        f'<main>{cells}</main>', encoding="utf-8")
    print(f"{len(FOODS)} 枚を {OUT} に書き出した")
    import gen_catalog  # 素材カタログ(img/catalog.md)も一緒に作り直す
    gen_catalog.main()
