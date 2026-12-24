"""人物4案の静止画を焼く。共通の体(テンプレ)に、頭・服・持ち物だけ変える。
uv run --no-project --with pillow design/chars.py   → design/chars/<名>.png (20x24, 等倍)
"""
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
PAL = {}
for line in (HERE / "palette_world.txt").read_text(encoding="utf-8").splitlines():
    if line.startswith("#") or not line.strip():
        continue
    k, col = line.split()[:2]
    PAL[k] = tuple(int(col[i:i + 2], 16) for i in (1, 3, 5)) + (255,)

# 顔から下は共通(r7〜r23)。大文字は服ごとに差し替える。
FACE = [
    "...cHHHHHHHHc...",  # r7
    "...cHH9999HHc...",  # r8
    "...c99c99c99c...",  # r9  目
    "...c96999969c...",  # r10 頬
    "...c99966999c...",  # r11 口
    "....c999999c....",  # r12
    "....cBBAABBc....",  # r13
    "..cBcBBBBBBcBc..",  # r14
    "..cBcBSBBSBcBc..",  # r15
    "..cBcBBAABBcBc..",  # r16
    "..c9cBBBBBBc9c..",  # r17 手
    "...cccSSSSccc...",  # r18
    "....cBBBBBBc....",  # r19
    "....cLLLLLLc....",  # r20
    "....cLLccLLc....",  # r21
    "...cFFFccFFFc...",  # r22
    "...cccc..cccc...",  # r23
]

DESIGNS = {
    # 名前: (頭の7行, 色の置き換え, 重ねる絵(原点x,y, 行))
    "cook": (
        [
            ".....cccccc.....",
            "...ccbbbbbbcc...",
            "..cbbbb8bbbbbc..",
            "..cbb8bbbbb8bc..",
            "..cbbbbbbbbbbc..",
            "...c88888888c...",
            "...cbbbbbbbbc...",
        ],
        dict(H="d", B="b", S="8", A="n", L="2", F="d"),
        [  # 包丁
            (16, 9, [
                ".cc.",
                "c8bc",
                "c8bc",
                "cb8c",
                "cb8c",
                "c8bc",
                ".cc.",
                ".ec.",
                ".ec.",
                ".cc.",
            ]),
        ],
    ),
    "witch": (
        [
            ".......cc.......",
            "......cttc......",
            ".....cttttc.....",
            "....cttttttc....",
            "...cttttttttc...",
            ".cttttttpptttttc"[:0] + ".c" + "ttttttpptttt" + "c.",
            "...c11111111c...",
        ],
        dict(H="r", B="t", S="1", A="p", L="1", F="c"),
        [  # 星の杖
            (16, 6, [
                ".cpc.",
                "cpppc",
                ".cpc.",
                "..c..",
                "..ec.",
                "..ec.",
                "..ec.",
                "..ec.",
                "..ec.",
                "..ec.",
                "..ec.",
                "..ec.",
                "..ec.",
                "..ec.",
                "..cc.",
            ]),
        ],
    ),
    "barista": (
        [
            "................",
            ".....cccccc.....",
            "...ccHHHHHHcc...",
            "..cHHHHHHHHHHc..",
            "..cHHHHDHHHHHc..",
            "..cHHDHHHHHDHc..",
            "...cHHHHHHHHc...",
        ],
        dict(H="e", B="h", S="g", A="f", L="a", F="d", D="d"),
        [  # ポニーテール
            (1, 4, [
                ".ccc",
                "cddd",
                "cdde",
                ".cdc",
                "..c.",
            ]),
            # ポット
            (15, 15, [
                ".cc..",
                "cbbcc",
                "cb8bc",
                "c8bbc",
                "cbbbc",
                ".ccc.",
            ]),
        ],
    ),
    "knight": (
        [
            ".......cc.......",
            "......cnnc......",
            "....ccnnnncc....",
            "...c55555555c...",
            "..c5bb5555555c..",
            "..c5555555555c..",
            "...c33333333c...",
        ],
        dict(H="5", B="5", S="3", A="n", L="3", F="2"),
        [  # 剣
            (16, 4, [
                ".cc.",
                "cbbc",
                "cb8c",
                "cb8c",
                "cb8c",
                "cb8c",
                "cb8c",
                "cb8c",
                "cb8c",
                "cb8c",
                "cppc",
                ".ec.",
                ".ec.",
                ".cc.",
            ]),
        ],
    ),
}


def build(name, head, sub, overlays):
    rows = [r.translate(str.maketrans(sub)) for r in list(head) + FACE]
    # 色置き換えは大文字キーだけ。str.maketrans は 1 文字ずつなので、置き換え後の小文字は再置換されない
    for i, r in enumerate(rows):
        assert len(r) == 16, f"{name} r{i} 長さ {len(r)}: {r}"
    assert len(rows) == 24, f"{name} 行数 {len(rows)}"
    im = Image.new("RGBA", (22, 24), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x + 2, y), PAL[ch])
    for ox, oy, blk in overlays:
        for dy, r in enumerate(blk):
            for dx, ch in enumerate(r):
                if ch != ".":
                    im.putpixel((ox + dx, oy + dy), PAL[ch])
    return im, rows


def main():
    out = HERE / "chars"
    out.mkdir(exist_ok=True)
    for name, (head, sub, ov) in DESIGNS.items():
        im, rows = build(name, head, sub, ov)
        im.save(out / f"{name}.png")
        print(name, "ok")


main()
