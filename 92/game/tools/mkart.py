"""この日で作る絵(足りない素材)を assets/ に焼く。
uv run --no-project --with pillow tools/mkart.py
  chars/<名>.png  … 人物。1コマ 22x24、4コマ×3向き(下・上・右)の 88x72。左は右を反転して使う
  furn/machine.png, furn/cakecase.png, ui/bubble.png
色は palette_world.txt(asset1204 の共通 32 色のコピー)。
"""
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets"
PAL = {}
for line in (HERE / "palette_world.txt").read_text(encoding="utf-8").splitlines():
    if line.startswith("#") or not line.strip():
        continue
    k, col = line.split()[:2]
    PAL[k] = tuple(int(col[i:i + 2], 16) for i in (1, 3, 5)) + (255,)

CW, CH = 22, 24  # 人物 1 コマ(体は 16 幅、左右 3 ずつ余白)

# 顔(r7〜r12)。向きで差し替える
FACE_FRONT = [
    "...cHHHHHHHHc...",
    "...cHH9999HHc...",
    "...c99c99c99c...",
    "...c96999969c...",
    "...c99966999c...",
    "....c999999c....",
]
FACE_BACK = [
    "...cHHHHHHHHc...",
    "...cHHHHHHHHc...",
    "...cHHHHHHHHc...",
    "...cHHHHHHHHc...",
    "...cHHDDDDHHc...",
    "....cHHHHHHc....",
]
FACE_SIDE = [
    "...cHHHHHHHHc...",
    "...cHHHH9999c...",
    "...cHHH999c9c...",
    "...cHHH99996c...",
    "...cHHH99969c...",
    "....cHH9999c....",
]
BODY = [
    "....cBBAABBc....",  # r13
    "..cBcBBBBBBcBc..",
    "..cBcBSBBSBcBc..",
    "..cBcBBAABBcBc..",
    "..c9cBBBBBBc9c..",
    "...cccSSSSccc...",  # r18
    "....cBBBBBBc....",
    "....cLLLLLLc....",  # r20
    "....cLLccLLc....",
    "...cFFFccFFFc...",
    "...cccc..cccc...",  # r23
]

PEOPLE = {
    "barista": dict(
        head=[
            "................",
            ".....cccccc.....",
            "...ccHHHHHHcc...",
            "..cHHHHHHHHHHc..",
            "..cHHHHDHHHHHc..",
            "..cHHDHHHHHDHc..",
            "...cHHHHHHHHc...",
        ],
        sub=dict(H="e", D="d", B="h", S="g", A="f", L="a", F="d"),
        over=[(1, 4, [".ccc", "cddd", "cdde", ".cdc", "..c."])],  # ポニーテール(左)
    ),
    "cust0": dict(  # 赤いセーターの人
        head=[
            "................",
            "................",
            ".....cccccc.....",
            "....cHHHHHHc....",
            "...cHHHHHHHHc...",
            "...cHHHHHHHHc...",
            "...cHHHHHHHHc...",
        ],
        sub=dict(H="c", D="d", B="n", S="m", A="o", L="2", F="c"),
        over=[],
    ),
    "cust1": dict(  # ベレー帽の人
        head=[
            "................",
            "......cccc......",
            "....ccmmmmcc....",
            "...cmmmmmmmmc...",
            "..cmmmmmmmmmmc..",
            "...cccccccccc...",
            "...cHHHHHHHHc...",
        ],
        sub=dict(H="8", D="5", B="j", S="i", A="h", L="e", F="c"),
        over=[],
    ),
    "cust2": dict(  # 黄色い髪の子
        head=[
            "................",
            "....c..cc..c....",
            "....cHcHHcHc....",
            "...cHHHHHHHHc...",
            "...cHHHHHHHHc...",
            "...cHHHHHHHHc...",
            "...cHHHHHHHHc...",
        ],
        sub=dict(H="p", D="g", B="o", S="n", A="h", L="a", F="b"),
        over=[],
    ),
}


def frame(spec, face, step):
    """step: 0 待機 / 1 左足を上げる / 2 待機 / 3 右足を上げる"""
    rows = [r.translate(str.maketrans(spec["sub"])) for r in spec["head"] + face + BODY]
    assert len(rows) == 24 and all(len(r) == 16 for r in rows), [len(r) for r in rows]
    im = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x + 3, y), PAL[ch])
    for ox, oy, blk in spec["over"]:
        for dy, r in enumerate(blk):
            for dx, ch in enumerate(r):
                if ch != ".":
                    im.putpixel((ox + dx + 1, oy + dy), PAL[ch])
    if step in (1, 3):
        px = im.load()
        # 上半身を 1 つ詰めて上げる(足の上の胴を 1 行ぶん伸ばす)
        out = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
        po = out.load()
        for y in range(0, 20):
            for x in range(CW):
                po[x, y - 1 if y > 0 else 0] = px[x, y]
        for x in range(CW):
            po[x, 19] = px[x, 19]
        for y in range(20, 24):
            for x in range(CW):
                po[x, y] = px[x, y]
        # 片足を 1 行上げる(左 = x<=11 / 右 = x>=12)
        lo, hi = (0, 11) if step == 1 else (12, CW - 1)
        for y in range(22, 24):
            for x in range(lo, hi + 1):
                v = po[x, y]
                if v[3]:
                    po[x, y - 1] = v
                    po[x, y] = (0, 0, 0, 0)
        im = out
    return im


def sheet(spec):
    sh = Image.new("RGBA", (CW * 4, CH * 3), (0, 0, 0, 0))
    for row, face in enumerate((FACE_FRONT, FACE_BACK, FACE_SIDE)):
        for s in range(4):
            sh.alpha_composite(frame(spec, face, s), (s * CW, row * CH))
    return sh


def bake(rows, pal=PAL):
    w = {len(r) for r in rows}
    assert len(w) == 1, w
    im = Image.new("RGBA", (w.pop(), len(rows)), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x, y), pal[ch])
    return im


def box(inner):  # 内側 12 を 20 幅の箱の1行にする
    assert len(inner) == 12, inner
    return "...c" + inner + "c..."


MACHINE = [
    "....cccccccccccc....",
    box("5bbbbbbbbbb5"),
    box("5bb55555pnn5"),
    box("555555555555"),
    box("553333333355"),
    box("555cccccc555"),
    box("5555c33c5555"),
    box("5555c33c5555"),
    box("553333333355"),
    box("553bbbbbb355"),
    box("553b8ee8b355"),
    box("553333333355"),
    box("555555555555"),
    box("55dddddddd55"),
    box("5eeeeeeeeee5"),
    "...cccccccccccccc..."[:20],
]
CAKECASE = [
    "....cccccccccccc....",
    box("77bb77777777"),
    box("777777777777"),
    box("77ss777qq777"),
    box("7ssrr77qhh77"),
    box("7rrrr77hhhh7"),
    box("7mmmm77eeee7"),
    box("ffffffffffff"),
    box("dddddddddddd"),
    "....cccccccccccc....",
]
CREAM = [  # ホイップクリーム(トッピング)
    "................",
    "................",
    "................",
    ".......cc.......",
    "......chhc......",
    ".....chhhhc.....",
    "....cbhhhhhc....",
    "...cbbhhhhhhc...",
    "....chhhhhhc....",
    "...cbbhhhhhhc...",
    "..cbbhhhhhhhhc..",
    ".cbbhhhhhhhhhhc.",
    ".cbhhhhhhhhhhgc.",
    "..cghhhhhhhhgc..",
    "...cccccccccc...",
    "................",
]
BUBBLE = (
    ["..cccccccccccccccc.."]
    + [".c" + "h" * 16 + "c."]
    + ["c" + "h" * 18 + "c"] * 16
    + [".c" + "h" * 16 + "c."]
    + ["..ccccccchhccccccc.."]
    + [".........chhc......."]
    + ["..........cc........"]
)


def main():
    for d in ("chars", "furn", "ui"):
        (OUT / d).mkdir(parents=True, exist_ok=True)
    for name, spec in PEOPLE.items():
        sheet(spec).save(OUT / "chars" / f"{name}.png")
    bake(MACHINE).save(OUT / "furn" / "machine.png")
    bake(CAKECASE).save(OUT / "furn" / "cakecase.png")
    bake(BUBBLE).save(OUT / "ui" / "bubble.png")
    bake(CREAM).save(OUT / "food" / "cream.png")
    print("ok")


main()
