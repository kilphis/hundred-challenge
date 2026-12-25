"""背景 A「森の縁」をゲームの素材に焼く(ワールド 480×270)。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_bg_forest.py
出力(game/assets/sprites/):
  bg_forest_edge.png        地面(草の斑・踏み固めた土の輪・上の縁の太い幹・樹冠の影・草の束)
  bg_forest_edge_bushN.png  茂み(1 つずつ別の絵。人が前後に回り込めるよう、足元 y で並べる)
  bg_forest_edge.json       大きさ・歩ける範囲の上端・茂みの位置と当たり(円)・薪が出る場所
見本(320×180 の静止画)は design/bg/A.png。部品は design/bg/gen_bg_compare.py をそのまま使い、
W・H・FIRE だけワールドの大きさに差し替える(A と同じ絵になる)。夜の暗がり・焚き火・人は描かない
(暗がりはゲームの光の層、焚き火と人はゲーム側が置く)。
"""
import importlib.util
import json
import math
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "sprites"
SRC = HERE.parent.parent / "design" / "bg" / "gen_bg_compare.py"

spec = importlib.util.spec_from_file_location("bgc", SRC)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

NAME = "bg_forest_edge"
W, H = 480, 270
FIRE = (240, 141)  # ゲームの焚き火の位置(kWorldW/2, kWorldH/2+10)の、台の中心あたり
m.W, m.H, m.FIRE = W, H, FIRE

WALK_TOP = 50  # 人が歩ける上端(幹の根もとより下)

# 茂み: (x, 足元 y, 横の半径, 縦の半径, 実つき)。焚き火のまわり(土の輪)と上の縁は空ける
BUSHES = [
    (44, 112, 30, 22, True), (430, 98, 28, 20, False), (452, 196, 24, 17, True),
    (56, 248, 32, 22, False), (338, 254, 22, 14, False), (176, 238, 24, 15, True),
    (404, 150, 22, 15, False), (100, 176, 22, 15, False), (252, 80, 16, 11, False),
    (292, 214, 18, 12, True),
]
TRUNK_XS = [22, 84, 146, 208, 270, 332, 394, 456]


def main():
    rnd = random.Random(11)
    im = m.ground_base(rnd)
    m.dirt_ring(im, rnd, 46, 25)
    for _ in range(105):
        x, y = rnd.randint(4, W - 4), rnd.randint(40, H - 2)
        if ((x - FIRE[0]) / 52) ** 2 + ((y - FIRE[1]) / 30) ** 2 > 1:
            m.tuft(im, x, y, rnd, rnd.randint(4, 7))
    trunks = []
    for x in TRUNK_XS:
        tx, by, w = x + rnd.randint(-6, 6), 46 + rnd.randint(-5, 6), rnd.randint(9, 13)
        m.trunk(im, tx, by, w, rnd)
        trunks.append((tx, by))
    m.canopy_shadow(im, 62, 0.9)
    m.side_shadow(im, 34, 0.5)  # 世界の左右の端をうっすら暗く(端が急に切れて見えないように)
    im.save(OUT / f"{NAME}.png")

    props = []
    for i, (x, y, rx, ry, b) in enumerate(BUSHES):
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        m.fluffy(layer, x, y, rx, ry, rnd, 6, "j", b)
        bb = layer.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()
        crop = layer.crop(bb)
        fn = f"{NAME}_bush{i}.png"
        crop.save(OUT / fn)
        # 当たり: 横長の茂みを、足元の高さに円で並べる(円の半径 = 縦の半径の 0.45 倍)
        r = max(4.0, ry * 0.45)
        n = max(1, math.ceil(rx * 2 * 0.8 / (r * 1.4)))
        solid = [{"dx": round((k - (n - 1) / 2) * r * 1.4, 1), "dy": round(-r * 0.6, 1), "r": round(r, 1)} for k in range(n)]
        props.append({"img": fn.removesuffix(".png"), "x": x, "y": y, "ox": bb[0], "oy": bb[1], "solid": solid})

    wood = [[tx, by + 8] for tx, by in trunks] + [[x, y + 6] for x, y, *_ in BUSHES]
    meta = {"w": W, "h": H, "walk_top": WALK_TOP, "fire": list(FIRE), "props": props, "wood_spots": wood}
    (OUT / f"{NAME}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1))
    print("ok", NAME, len(props), "茂み", len(trunks), "幹")


if __name__ == "__main__":
    main()
