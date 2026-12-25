"""勇者・魔法使いの後ろ向き(_b)・横向き(_s、右向き)と、魔法使いの cast(前 mage_cast・横 mage_cast_s)。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_hero_dirs.py
出力(../assets/sprites/): hero_<idle|walk|attack|hurt|ko>_<b|s>.png/.json/.gif、mage_ も同じ、mage_cast.*、mage_cast_s.*
        hero.meta.json、mage.meta.json、_sheet_hero_dirs.png(縦=動き、横=向き。前向きも並べる)
        ../assets/notes/hero_dirs.md(メモ)
前向きの絵(gen_anim.py)は読むだけ。mk / hero_lower / mage_lower / mage_upper は gen_anim.py の写し。
大きさは前向きと同じ: 勇者 18x26、魔法使い 18x28(黒い輪郭 1px 込み)。足元は下から 3。
"""
import json
from pathlib import Path
from PIL import Image
from pixlib import Canvas, save_png, save_sheet, save_gif, save_meta, contact_sheet, lint

HERE = Path(__file__).resolve().parent
ASSET = HERE.parent / "assets" / "sprites"
NOTES = HERE.parent / "assets" / "notes"
ASSET.mkdir(parents=True, exist_ok=True); NOTES.mkdir(parents=True, exist_ok=True)


def mk(W, H):
    c = Canvas(W, H)
    def m(x0, y0, x1, y1, col):
        c.rect(x0, y0, x1, y1, col); c.rect(W - 1 - x1, y0, W - 1 - x0, y1, col)
    return c, m


def fx(x):          # 後ろ向き用に左右を入れ替える(16 幅)
    return 15 - x


def X(c, pts, col):  # (x,y) の点列
    for x, y in pts:
        c.px(x, y, col)


# ====================================================================== 勇者
def hero_lower(p):          # gen_anim.py の写し(前・後ろ共通)
    c, m = mk(16, 24)
    L = p.get("legs", "stand")
    def leg(x, lift):
        if lift:
            c.rect(x, 19, x + 1, 19, "2"); c.rect(x - 1 if x < 8 else x, 20, x + 1 if x < 8 else x + 2, 21, "d")
        else:
            c.rect(x, 19, x + 1, 20, "2"); c.rect(x - 1 if x < 8 else x, 21, x + 1 if x < 8 else x + 2, 22, "d")
    leg(5, L == "L"); leg(9, L == "R")
    return c


def hero_upper_b(p):
    """後ろ向き。盾の腕は画面右、剣の腕は画面左(前向きと左右が逆になる)"""
    c, m = mk(16, 24)
    sw = p.get("sword", "down")
    # 横払いの剣は体の向こう側(画面では奥)なので、体より先に描いて体で隠す
    if sw == "slash":
        c.rect(5, 13, 14, 13, "b"); c.rect(5, 14, 14, 14, "5"); c.px(15, 13, "b")
    # 髪(後頭部だけ)
    m(2, 3, 7, 9, "e"); m(4, 2, 7, 2, "e"); m(3, 9, 7, 9, "d"); m(2, 8, 2, 8, "d")
    m(5, 10, 7, 10, "6")
    X(c, [(5, 3), (10, 3), (6, 2), (9, 2), (4, 5), (11, 5)], "f")
    X(c, [(7, 4), (8, 4), (7, 5), (8, 5), (7, 6), (8, 6)], "d")
    if p.get("eyes") in ("hurt", "ko"):   # 後ろでも汗で痛さを出す
        X(c, [(1, 7), (14, 6)], "7")
    # 胴・ベルト・スカーフ(後ろ)
    m(4, 12, 7, 18, "a"); m(4, 16, 7, 16, "d")
    m(4, 11, 7, 12, "n")
    c.rect(6, 13, 9, 15, "n"); c.rect(7, 16, 8, 17, "m"); c.px(6, 15, "m"); c.px(9, 15, "m")
    if p.get("scarf") == "fly":
        c.rect(5, 17, 6, 17, "m"); c.rect(9, 17, 10, 17, "m")
    # 盾の腕(画面右 x12-13): 後ろからは盾の裏が見える
    la = p.get("larm", 0)
    c.rect(12, 12 + la, 13, 15 + la, "a")
    c.ellipse(13, 16 + la, 2, 3, "e"); c.rect(13, 14 + la, 13, 18 + la, "d"); c.px(14, 15 + la, "f"); c.px(12, 17 + la, "d")
    c.px(12, 16 + la, "9")
    # 剣の腕(画面左 x2-3)
    if sw == "down":
        ra = p.get("rarm", 0)
        c.rect(2, 12 + ra, 3, 16 + ra, "a"); c.rect(2, 17 + ra, 3, 17 + ra, "9")
        c.rect(fx(14), 7 + ra, fx(14), 14 + ra, "b"); c.rect(fx(15), 7 + ra, fx(15), 14 + ra, "5")
        c.rect(0, 15 + ra, 2, 15 + ra, "p"); c.rect(1, 16 + ra, 1, 17 + ra, "d")
    elif sw == "up":
        c.rect(2, 9, 3, 13, "a"); c.rect(1, 8, 2, 9, "9")
        c.rect(0, 7, 2, 7, "p"); c.rect(1, 0, 1, 6, "b"); c.rect(0, 0, 0, 6, "5")
    elif sw == "slash":
        c.rect(3, 12, 4, 14, "a"); c.rect(2, 13, 3, 14, "9")
        c.rect(4, 11, 4, 16, "p"); c.rect(4, 13, 4, 14, "p")
        c.rect(14, 12, 15, 12, "8"); c.rect(13, 16, 15, 16, "8"); c.rect(0, 16, 2, 16, "8")
    elif sw == "low":
        c.rect(2, 13, 3, 17, "a"); c.rect(2, 18, 3, 18, "9")
        c.rect(1, 18, 4, 18, "p")
        c.line(3, 19, 7, 23, "b"); c.line(2, 19, 6, 23, "5")
    return c


def hero_upper_s(p):
    """横向き(右向き)。近い側(画面手前)が剣の腕。盾は向こう側の背に覗く"""
    c = Canvas(24, 24)
    # 盾(向こう側の腕。体の後ろに隠れる)
    la = p.get("larm", 0)
    c.ellipse(4, 16 + la, 2, 3, "n"); c.px(3, 16 + la, "p"); c.px(3, 14 + la, "o")
    # 髪(後ろ側が長い)・顔
    c.rect(4, 2, 11, 2, "e"); c.rect(3, 3, 12, 5, "e"); c.rect(2, 6, 6, 9, "e"); c.rect(6, 6, 12, 6, "e")
    c.rect(7, 7, 12, 10, "9"); c.rect(7, 10, 12, 10, "6"); c.px(13, 9, "9"); c.px(13, 8, "9")
    c.rect(3, 9, 6, 9, "d"); c.px(2, 9, "d")
    X(c, [(5, 3), (8, 2), (10, 3), (4, 5)], "f")
    c.px(7, 8, "6"); c.px(7, 9, "6")      # 耳
    k = p.get("eyes", "open")
    if k == "open":
        c.rect(10, 8, 10, 9, "0"); c.px(9, 9, "6")
    elif k == "blink":
        c.rect(9, 9, 10, 9, "0")
    elif k == "hurt":
        X(c, [(9, 8), (10, 9), (9, 10)], "0")
    elif k == "ko":
        X(c, [(9, 8), (11, 8), (10, 9), (9, 10), (11, 10)], "0")
    # 胴・ベルト・スカーフ
    c.rect(5, 12, 10, 18, "a"); c.rect(5, 16, 10, 16, "d"); c.px(10, 16, "p"); c.px(9, 16, "p")
    c.rect(5, 11, 11, 12, "n")
    if p.get("scarf") == "fly":
        c.rect(2, 12, 4, 12, "n"); c.rect(1, 11, 2, 11, "m"); c.px(0, 10, "m")
    else:
        c.rect(4, 12, 4, 13, "n"); c.px(3, 14, "m"); c.px(4, 14, "m")
    # 剣の腕
    sw = p.get("sword", "down")
    ra = p.get("rarm", 0)
    if sw == "down":
        c.rect(8, 12 + ra, 9, 14 + ra, "a"); c.rect(10, 14 + ra, 11, 15 + ra, "a")
        c.rect(11, 16 + ra, 11, 17 + ra, "9")
        c.rect(12, 7 + ra, 12, 14 + ra, "b"); c.rect(13, 7 + ra, 13, 14 + ra, "5")
        c.rect(11, 15 + ra, 13, 15 + ra, "p"); c.rect(12, 16 + ra, 12, 17 + ra, "d")
    elif sw == "up":
        c.rect(8, 12, 9, 13, "a"); c.rect(10, 11, 12, 12, "a"); c.rect(13, 9, 14, 10, "9")
        c.rect(13, 8, 15, 8, "p"); c.rect(14, 0, 14, 7, "b"); c.rect(15, 0, 15, 7, "5")
    elif sw == "diag":   # 振り下ろしの途中: 斜め前へ
        c.rect(8, 12, 9, 13, "a"); c.rect(10, 12, 11, 13, "a"); c.rect(12, 12, 12, 13, "9")
        c.rect(13, 10, 13, 14, "p")
        c.line(14, 11, 18, 15, "b"); c.line(14, 12, 18, 16, "5")
        X(c, [(15, 8), (17, 9), (18, 10), (12, 8), (10, 7)], "8")
    elif sw == "thrust":  # 最も前に出る: まっすぐ前へ
        c.rect(8, 12, 9, 13, "a"); c.rect(10, 13, 11, 14, "a"); c.rect(12, 13, 12, 14, "9")
        c.rect(13, 11, 13, 16, "p")
        c.rect(14, 13, 18, 13, "b"); c.rect(14, 14, 18, 14, "5"); c.px(19, 13, "b")
        X(c, [(9, 9), (11, 9), (12, 18), (14, 18), (15, 17), (16, 10), (18, 10)], "8")
    elif sw == "low":
        c.rect(8, 12, 9, 14, "a"); c.rect(10, 15, 11, 17, "a"); c.rect(11, 18, 12, 18, "9")
        c.rect(10, 18, 14, 18, "p")
        c.line(13, 19, 15, 23, "b"); c.line(12, 19, 14, 23, "5")
    return c


def hero_lower_s(p):
    """横向きの足(右向き)。stride で歩幅を決める"""
    c = Canvas(16, 24)
    st = p.get("stride", "stand")
    # (x, 持ち上げ)  手前の足=near、向こうの足=far
    table = {"stand": ((7, 0), (7, 0)), "apart1": ((9, 0), (4, 0)), "apart2": ((4, 0), (9, 0)),
             "pass1": ((7, 1), (7, 0)), "pass2": ((7, 0), (7, 1)), "lunge": ((9, 0), (3, 0)),
             "fall": ((6, 0), (8, 1))}
    (nx, nl), (fx_, fl) = table[st]
    def leg(x, lift, pant, boot):
        if lift:
            c.rect(x, 19, x + 1, 19, pant); c.rect(x, 20, x + 2, 21, boot)
        else:
            c.rect(x, 19, x + 1, 20, pant); c.rect(x, 21, x + 2, 22, boot)
    leg(fx_, fl, "1", "d")       # 向こう
    leg(nx, nl, "2", "d")        # 手前
    return c


def compose(lower, upper, W, H, dx=0, dy=0, ldx=0, ldy=0, extra=None):
    c = Canvas(W, H)
    c.blit(lower, ldx, ldy)
    c.blit(upper, dx, dy)
    if extra:
        extra(c)
    return c.outline("0", diag=True, pad=1)


def drop_sword(c):     # 倒れて手から離れた剣(地面)
    c.rect(9, 22, 15, 22, "b"); c.rect(9, 23, 15, 23, "5"); c.rect(8, 21, 8, 23, "p")


HERO_B = {
    "idle": (2, True, [dict(), dict(dy=1)]),
    "walk": (8, True, [dict(legs="L", dy=1, larm=1, scarf="fly"), dict(dy=0),
                       dict(legs="R", dy=1, rarm=1, scarf="fly"), dict(dy=0)]),
    "attack": (10, False, [dict(sword="up", dy=1, dx=1), dict(sword="slash", dx=-1, scarf="fly"),
                           dict(sword="slash", dx=-1, scarf="fly"), dict(sword="low", dy=1)]),
    "hurt": (6, False, [dict(eyes="hurt", dx=1, rarm=1), dict(eyes="hurt", dx=1, dy=1, rarm=1)]),
    "ko": (4, False, [dict(eyes="ko", dy=1, dx=1), dict(eyes="ko", dy=3, legs="L", dx=1), dict(eyes="ko", dy=5, dx=1, drop=1)]),
}
HERO_S = {
    "idle": (2, True, [dict(), dict(dy=1)]),
    "walk": (8, True, [dict(stride="apart1", dy=1, larm=1, scarf="fly"), dict(stride="pass1"),
                       dict(stride="apart2", dy=1, rarm=1, scarf="fly"), dict(stride="pass2")]),
    "attack": (10, False, [dict(sword="up", dy=1, stride="stand"),
                           dict(sword="diag", dx=-1, stride="apart1", scarf="fly"),
                           dict(sword="thrust", dx=-2, stride="lunge", scarf="fly"),
                           dict(sword="low", dy=1, dx=-1, stride="apart1")]),
    "hurt": (6, False, [dict(eyes="hurt", dx=-1, rarm=1), dict(eyes="hurt", dx=-1, dy=1, rarm=1)]),
    "ko": (4, False, [dict(eyes="ko", dy=1, dx=-1), dict(eyes="ko", dy=3, dx=-1, stride="fall"), dict(eyes="ko", dy=5, dx=-1, stride="fall", drop=1)]),
}


def hero_frame_b(p):
    return compose(hero_lower(p), hero_upper_b(p), 16, 24, p.get("dx", 0), p.get("dy", 0),
                   extra=drop_sword if p.get("drop") else None)


def hero_frame_s(p):
    dx = p.get("dx", 0)
    return compose(hero_lower_s(p), hero_upper_s(p), 16, 24, dx, p.get("dy", 0), ldx=dx if p.get("stride") in ("lunge", "apart1") and p.get("sword") in ("diag", "thrust", "low") else 0,
                   extra=drop_sword if p.get("drop") else None)


# ====================================================================== 魔法使い
def mage_lower(p):          # gen_anim.py の写し(前・後ろ共通)
    c, m = mk(16, 26)
    sw = p.get("sway", 0)
    for y in range(14, 22):
        h = 3 + (y - 14) // 3
        x0, x1 = 8 - h, 7 + h
        if y >= 20: x0 += sw; x1 += sw
        c.rect(x0, y, x1, y, "t")
    c.rect(1 + sw, 21, 6 + sw, 21, "a"); c.rect(9 + sw, 21, 14 + sw, 21, "a")
    c.rect(4, 17, 11, 17, "p")
    L = p.get("legs", "stand")
    c.rect(5, 22, 6, 23 if L != "L" else 22, "d"); c.rect(9, 22, 10, 23 if L != "R" else 22, "d")
    if L == "L": c.rect(5, 22, 6, 23, "d"); c.rect(9, 22, 10, 22, "d")
    return c


def mage_upper(p):          # gen_anim.py の写し(前向き。cast で使う)
    c, m = mk(16, 26)
    m(3, 9, 7, 10, "8"); m(2, 11, 3, 15, "8")
    m(4, 9, 7, 13, "9"); m(4, 9, 7, 9, "8"); m(4, 13, 7, 13, "6")
    k = p.get("eyes", "open")
    if k == "open": m(5, 11, 5, 11, "a"); m(5, 12, 5, 12, "0"); c.px(4, 12, "6"); c.px(11, 12, "6")
    elif k == "blink": m(4, 12, 5, 12, "0")
    c.rect(1, 8, 14, 8, "t"); c.px(0, 8, "t"); c.px(15, 8, "t")
    m(4, 6, 7, 7, "t"); m(5, 4, 7, 5, "t"); m(6, 2, 7, 3, "t")
    c.rect(4, 7, 11, 7, "p"); c.px(8, 5, "p"); c.px(9, 1, "t"); c.px(10, 1, "t"); c.px(10, 0, "a")
    c.px(5, 5, "a"); c.px(5, 6, "a")
    la = p.get("larm", "down")
    if la == "down":
        c.rect(2, 14, 3, 18, "t"); c.rect(2, 18, 3, 18, "a"); c.rect(2, 19, 3, 19, "9")
    else:
        c.rect(2, 12, 3, 15, "t"); c.rect(2, 11, 3, 11, "a"); c.rect(2, 9, 3, 10, "9")
    st = p.get("staff", "down")
    if st == "down":
        sy = p.get("sdy", 0)
        c.rect(12, 14, 13, 17, "t"); c.rect(12, 18, 13, 18, "a")
        c.rect(14, 8 + sy, 14, 20 + sy, "e"); c.rect(13, 8 + sy, 15, 8 + sy, "e")
        c.circle(14, 6 + sy, 1, "v"); c.px(14, 5 + sy, "b"); c.px(15, 7 + sy, "u")
        c.px(13, 16, "9"); c.px(14, 16, "9")
    elif st == "raise":
        c.rect(12, 10, 13, 13, "t"); c.rect(12, 14, 13, 14, "a"); c.rect(13, 15, 14, 16, "9")
        c.rect(14, 5, 14, 22, "e"); c.rect(13, 5, 15, 5, "e")
        c.circle(14, 3, 1, "v"); c.px(14, 2, "b"); c.px(15, 4, "u")
    elif st == "cast":
        c.rect(12, 10, 13, 13, "t"); c.rect(12, 14, 13, 14, "a"); c.rect(13, 15, 14, 16, "9")
        c.rect(14, 6, 14, 22, "e"); c.rect(13, 6, 15, 6, "e")
    return c


def mage_upper_b(p):
    """後ろ向き。杖の腕は画面左(前向きと逆)、もう一方の袖は画面右"""
    c, m = mk(16, 26)
    # 後ろ髪(長い)
    m(3, 9, 7, 15, "8"); m(5, 16, 7, 17, "8"); m(2, 11, 3, 14, "8")
    m(5, 11, 7, 12, "5"); m(6, 15, 7, 17, "5"); m(4, 14, 4, 15, "5")
    m(3, 9, 7, 9, "8")
    k = p.get("eyes", "open")
    if k in ("hurt", "ko"):
        X(c, [(1, 11), (14, 10)], "7")
    # 帽子(後ろ)
    c.rect(1, 8, 14, 8, "t"); c.px(0, 8, "t"); c.px(15, 8, "t")
    m(4, 6, 7, 7, "t"); m(5, 4, 7, 5, "t"); m(6, 2, 7, 3, "t")
    c.rect(4, 7, 11, 7, "p"); c.px(9, 1, "t"); c.px(10, 1, "t"); c.px(10, 0, "a")
    c.px(10, 5, "a"); c.px(10, 6, "a")
    # 画面右の袖(もう一方の腕)
    c.rect(12, 14, 13, 18, "t"); c.rect(12, 18, 13, 18, "a"); c.rect(12, 19, 13, 19, "9")
    # 画面左の杖の腕
    st = p.get("staff", "down")
    if st == "down":
        sy = p.get("sdy", 0)
        c.rect(2, 14, 3, 17, "t"); c.rect(2, 18, 3, 18, "a")
        c.rect(1, 8 + sy, 1, 20 + sy, "e"); c.rect(0, 8 + sy, 2, 8 + sy, "e")
        c.circle(1, 6 + sy, 1, "v"); c.px(1, 5 + sy, "b"); c.px(0, 7 + sy, "u")
        c.px(1, 16, "9"); c.px(2, 16, "9")
    elif st == "raise":
        c.rect(2, 10, 3, 13, "t"); c.rect(2, 14, 3, 14, "a"); c.rect(1, 15, 2, 16, "9")
        c.rect(1, 5, 1, 22, "e"); c.rect(0, 5, 2, 5, "e")
        c.circle(1, 3, 1, "v"); c.px(1, 2, "b"); c.px(0, 4, "u")
    elif st == "cast":
        c.rect(2, 10, 3, 13, "t"); c.rect(2, 14, 3, 14, "a"); c.rect(1, 15, 2, 16, "9")
        c.rect(1, 6, 1, 22, "e"); c.rect(0, 6, 2, 6, "e")
        c.circle(1, 3, 2, "p"); c.circle(1, 3, 1, "q"); c.px(1, 3, "b")
        for q in ((4, 1), (4, 5), (8, 3), (6, 0), (7, 6)): c.px(q[0], q[1], "q")
    return c


def mage_upper_s(p):
    """横向き(右向き)。近い側の腕が杖を前に構える"""
    c = Canvas(24, 26)
    # 長い後ろ髪
    c.rect(3, 9, 7, 16, "8"); c.rect(4, 17, 6, 18, "8"); c.rect(3, 12, 4, 15, "5"); c.rect(5, 16, 6, 18, "5"); c.px(3, 9, "8")
    # 顔
    c.rect(7, 9, 11, 13, "9"); c.rect(7, 9, 11, 9, "8"); c.rect(7, 13, 11, 13, "6"); c.px(12, 12, "9")
    c.px(6, 10, "8")
    k = p.get("eyes", "open")
    if k == "open":
        c.px(10, 11, "a"); c.px(10, 12, "0"); c.px(9, 12, "6")
    elif k == "blink":
        c.rect(9, 12, 10, 12, "0")
    elif k == "hurt":
        X(c, [(9, 10), (10, 11), (9, 12)], "0")
    elif k == "ko":
        X(c, [(9, 10), (11, 10), (10, 11), (9, 12), (11, 12)], "0")
    # 帽子: 先が後ろへ垂れる
    c.rect(1, 8, 14, 8, "t"); c.px(0, 8, "t"); c.px(15, 8, "t")
    c.rect(4, 6, 11, 7, "t"); c.rect(4, 4, 9, 5, "t"); c.rect(4, 2, 8, 3, "t")
    X(c, [(3, 2), (2, 2), (2, 1)], "t"); c.px(1, 1, "a")
    c.rect(4, 7, 11, 7, "p"); c.px(7, 5, "p"); c.px(5, 5, "a"); c.px(5, 6, "a")
    # ローブ(横は細い)
    for y in range(14, 22):
        x0 = 5 if y < 17 else (4 if y < 20 else 3)
        x1 = 10 if y < 17 else (11 if y < 20 else 12)
        sw = p.get("sway", 0) if y >= 20 else 0
        c.rect(x0 + sw, y, x1 + sw, y, "t")
    sw = p.get("sway", 0)
    c.rect(2 + sw, 21, 12 + sw, 21, "a")
    c.rect(4, 17, 11, 17, "p")
    # 足
    L = p.get("legs", "stand")
    if L == "stand":
        c.rect(5, 22, 7, 23, "d"); c.rect(8, 22, 10, 23, "d")
    elif L == "A":
        c.rect(3, 22, 5, 23, "d"); c.rect(9, 22, 11, 23, "d")
    elif L == "B":
        c.rect(9, 22, 11, 23, "d"); c.rect(3, 22, 5, 22, "d")
    elif L == "pass1":
        c.rect(6, 22, 8, 23, "d"); c.rect(6, 22, 8, 22, "d")
    elif L == "pass2":
        c.rect(6, 22, 9, 23, "d")
    # 杖と腕
    st = p.get("staff", "down")
    if st == "down":
        sy = p.get("sdy", 0)
        c.rect(13, 8 + sy, 13, 20 + sy, "e"); c.rect(12, 8 + sy, 14, 8 + sy, "e")
        c.circle(13, 6 + sy, 1, "v"); c.px(13, 5 + sy, "b"); c.px(14, 7 + sy, "u")
        c.rect(8, 14, 9, 16, "t"); c.rect(10, 15, 11, 17, "t"); c.rect(10, 17, 11, 17, "a"); c.rect(12, 16, 12, 17, "9")
    elif st == "raise":
        c.rect(13, 5, 13, 22, "e"); c.rect(12, 5, 14, 5, "e")
        c.circle(13, 3, 1, "v"); c.px(13, 2, "b"); c.px(14, 4, "u")
        c.rect(8, 13, 9, 15, "t"); c.rect(10, 11, 11, 13, "t"); c.rect(10, 13, 11, 13, "a"); c.rect(12, 12, 12, 13, "9")
    elif st == "fwd":      # 杖を前へ斜めに構える。orb = (x, y, 状態)
        ox, oy = 14, 8
        c.line(7, 19, ox, oy, "e"); c.line(8, 19, ox + 1, oy, "e")
        c.rect(8, 13, 9, 15, "t"); c.rect(10, 12, 11, 14, "t"); c.rect(10, 14, 11, 14, "a"); c.rect(11, 11, 12, 12, "9")
        o = p.get("orb", "small")
        if o == "small":
            c.circle(ox, oy - 1, 1, "v"); c.px(ox, oy - 2, "b")
        elif o == "glow":
            c.circle(ox, oy - 1, 2, "p"); c.circle(ox, oy - 1, 1, "q"); c.px(ox, oy - 1, "b")
        elif o == "burst":
            c.circle(ox - 1, oy - 1, 2, "q"); c.circle(ox - 1, oy - 1, 1, "b")
    return c


def mage_frame_b(p):
    return compose(mage_lower(p), mage_upper_b(p), 16, 26, p.get("dx", 0), p.get("dy", 0),
                   extra=(lambda c: (c.rect(1, 24, 7, 24, "e"), c.px(0, 24, "v"))) if p.get("drop") else None)


def mage_frame_s(p):
    dx = p.get("dx", 0)
    c = Canvas(16, 26)
    c.blit(mage_upper_s(p), dx, p.get("dy", 0))
    if p.get("drop"):
        c.rect(9, 24, 15, 24, "e"); c.circle(14, 23, 1, "v")
    out = c.outline("0", diag=True, pad=1)
    for (x, y) in p.get("sparks", []):
        out.px(x + 1, y + 1, "q")
    return out


MAGE_B = {
    "idle": (2, True, [dict(), dict(dy=1, sdy=1)]),
    "walk": (8, True, [dict(legs="L", sway=1, dy=1), dict(), dict(legs="R", sway=-1, dy=1), dict()]),
    "attack": (8, False, [dict(staff="raise", dy=0), dict(staff="cast"), dict(staff="cast"), dict(staff="down", dy=1)]),
    "hurt": (6, False, [dict(eyes="hurt", dx=1), dict(eyes="hurt", dx=1, dy=1)]),
    "ko": (4, False, [dict(eyes="ko", dy=1, dx=1), dict(eyes="ko", dy=3, dx=1), dict(eyes="ko", dy=5, dx=1, drop=1)]),
}
MAGE_S = {
    "idle": (2, True, [dict(), dict(dy=1, sdy=1)]),
    "walk": (8, True, [dict(legs="A", sway=1, dy=1), dict(legs="pass1"), dict(legs="B", sway=-1, dy=1), dict(legs="pass2")]),
    "attack": (8, False, [dict(staff="raise"), dict(staff="fwd", orb="small"), dict(staff="fwd", orb="glow", sparks=[(15, 4), (12, 4), (15, 11)]),
                          dict(staff="down", dy=1)]),
    "hurt": (6, False, [dict(eyes="hurt", dx=-1), dict(eyes="hurt", dx=-1, dy=1)]),
    "ko": (4, False, [dict(eyes="ko", dy=1, dx=-1), dict(eyes="ko", dy=3, dx=-1), dict(eyes="ko", dy=5, dx=-1, drop=1)]),
}
CAST_S = (8, False, [dict(staff="raise"), dict(staff="fwd", orb="small", sparks=[(11, 5), (15, 5)]),
                     dict(staff="fwd", orb="glow", sparks=[(11, 3), (15, 3), (11, 8), (15, 10)]),
                     dict(staff="fwd", orb="burst", sparks=[(10, 2), (15, 2), (10, 9), (15, 12), (12, 0)])])


def mage_cast_front(i):
    """前向きの cast。両手を上げて杖の先に光を集め、最後に弾ける"""
    p = dict(staff="raise", larm="up")
    if i >= 1: p["staff"] = "cast"
    base = Canvas(16, 26)
    base.blit(mage_lower(p), 0, 0); base.blit(mage_upper(p), 0, 0)
    ox, oy = 14, 3
    if i == 0:
        base.circle(ox, oy, 1, "v"); base.px(ox, oy - 1, "b")
    elif i == 1:
        base.circle(ox, oy, 2, "p"); base.circle(ox, oy, 1, "q"); base.px(ox, oy, "b")
    elif i == 2:
        base.circle(ox, oy, 2, "p"); base.circle(ox, oy, 1, "q"); base.px(ox, oy, "b")
    else:
        base.circle(ox - 1, oy + 1, 2, "q"); base.circle(ox - 1, oy + 1, 1, "b")
    out = base.outline("0", diag=True, pad=1)
    sp = {0: [(11, 4), (9, 7)], 1: [(11, 1), (11, 5), (7, 3), (9, 0)],
          2: [(11, 1), (11, 6), (7, 3), (9, 0), (8, 7), (3, 6), (13, 0)],
          3: [(10, 0), (11, 6), (7, 2), (8, 7), (4, 5), (12, 9), (6, 0), (15, 7)]}[i]
    for x, y in sp:
        out.px(x + 1, y + 1, "q")
    return out


CAST_FRONT = (8, False, 4)

# ====================================================================== 書き出し
items = []
sheet_rows = []        # (行名, [Canvas の列])


def write(name, fps, loop, frames):
    save_sheet(frames, str(ASSET / f"{name}.png"))
    save_meta(str(ASSET / f"{name}.json"), frame_w=frames[0].w, frame_h=frames[0].h, frames=len(frames), fps=fps, loop=loop)
    save_gif(frames, str(ASSET / f"{name}.gif"), fps=fps, scale=4)
    for i, f in enumerate(frames):
        items.append((f"{name}{i}", f))


FRAME_FN = {("hero", "b"): hero_frame_b, ("hero", "s"): hero_frame_s, ("mage", "b"): mage_frame_b, ("mage", "s"): mage_frame_s}
TABLE = {("hero", "b"): HERO_B, ("hero", "s"): HERO_S, ("mage", "b"): MAGE_B, ("mage", "s"): MAGE_S}
mage_front = {}
for who in ("hero", "mage"):
    for d in ("b", "s"):
        for act, (fps, loop, poses) in TABLE[(who, d)].items():
            frames = [FRAME_FN[(who, d)](p) for p in poses]
            write(f"{who}_{act}_{d}", fps, loop, frames)

write("mage_cast", 8, False, [mage_cast_front(i) for i in range(4)])
write("mage_cast_s", CAST_S[0], False, [mage_frame_s(p) for p in CAST_S[2]])

# メタ
save_meta(str(ASSET / "hero.meta.json"), w=18, h=26, foot_y=3, body_r=5, hit_frame={"attack": 3}, hit_frame_note="1 始まり(3 コマ目)。attack_s は 3 コマ目で剣が最も前に出る",
          tint="髪=木色(e/f) 肌=9 服=青(a) スカーフ=赤(n/m) 盾=赤(n)+黄の飾り(p) 剣=白(b/5)+黄のつば(p) 靴=木(d)")
save_meta(str(ASSET / "mage.meta.json"), w=18, h=28, foot_y=3, body_r=5, hit_frame={"attack": 2, "cast": 3}, hit_frame_note="1 始まり。attack は 2 コマ目で光が出る、cast は 4 コマ目手前の 3 コマ目で光が最大",
          tint="帽子・ローブ=紫(t)+青のふち(a)+黄の帯(p) 髪=白(8/5) 肌=9 杖=木(e)+水色の宝珠(v/b)")

# 一覧: 縦=動き、横=向き(前・後ろ・横)。前向きは既存のファイルから切り出して並べる
def load_strip(path, jpath):
    j = json.loads(Path(jpath).read_text())
    im = Image.open(path).convert("RGBA")
    out = []
    for i in range(j["frames"]):
        c = Canvas(j["frame_w"], j["frame_h"])
        import numpy as np
        c.a = np.array(im.crop((i * j["frame_w"], 0, (i + 1) * j["frame_w"], j["frame_h"])))
        out.append(c)
    return out


def sheet_for(who, acts, scale=3, path=None):
    from PIL import ImageDraw, ImageFont
    cells = {}
    for a in acts:
        for d, suf in (("f", ""), ("b", "_b"), ("s", "_s")):
            p = ASSET / f"{who}_{a}{suf}.png"
            if p.exists():
                cells[(a, d)] = load_strip(p, p.with_suffix(".json"))
    H = max(c[0].h for c in cells.values())
    W = max(c[0].w for c in cells.values())
    gap = 6
    maxn = 4
    colw = maxn * (W * scale + gap) + 14
    rowh = H * scale + 20
    img = Image.new("RGBA", (colw * 3 + 70, rowh * len(acts) + 24), (22, 27, 47, 255))
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc", 12)
    except Exception:
        font = ImageFont.load_default()
    for ci, (dn, lab) in enumerate((("f", "前"), ("b", "後ろ"), ("s", "横(右)"))):
        d.text((70 + ci * colw, 4), lab, font=font, fill=(230, 230, 240, 255))
    for ri, a in enumerate(acts):
        d.text((4, 24 + ri * rowh + H * scale // 2), a, font=font, fill=(230, 230, 240, 255))
        for ci, dn in enumerate(("f", "b", "s")):
            fr = cells.get((a, dn))
            if not fr:
                continue
            for k, f in enumerate(fr):
                img.alpha_composite(f.img(scale), (70 + ci * colw + k * (W * scale + gap), 24 + ri * rowh))
    return img


acts_h = ["idle", "walk", "attack", "hurt", "ko"]
imgs = [sheet_for("hero", acts_h), sheet_for("mage", acts_h + ["cast"])]
# 魔法使いの cast は前=mage_cast、横=mage_cast_s を同じ行に
H2 = Image.new("RGBA", (max(i.width for i in imgs), sum(i.height for i in imgs)), (22, 27, 47, 255))
y = 0
for i in imgs:
    H2.alpha_composite(i, (0, y)); y += i.height
H2.save(ASSET / "_sheet_hero_dirs.png")

msgs = lint(items)
print("検査:", msgs or "問題なし", "/ コマ数", len(items))
