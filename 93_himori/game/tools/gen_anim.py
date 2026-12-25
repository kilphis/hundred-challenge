"""勇者・魔法使い(案A ちびっこ)の動くコマ。前向き。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_anim.py
出力: ../assets/sprites/<hero|mage>_<動作>.png(横一列)と .json、確認用 ../../design/anim/_all.png
コマの大きさは勇者 18x26、魔法使い 18x28(黒い輪郭 1px 込み)。
"""
import json
from pathlib import Path
from pixlib import Canvas, save_png, save_sheet, save_meta, contact_sheet, lint

HERE = Path(__file__).resolve().parent
ASSET = HERE.parent / "assets" / "sprites"
PREV = HERE.parent.parent / "design" / "anim"
ASSET.mkdir(parents=True, exist_ok=True); PREV.mkdir(parents=True, exist_ok=True)


def mk(W, H):
    c = Canvas(W, H)
    def m(x0, y0, x1, y1, col):
        c.rect(x0, y0, x1, y1, col); c.rect(W - 1 - x1, y0, W - 1 - x0, y1, col)
    return c, m


def eyes(c, m, kind, y0=8):
    if kind == "open":
        m(5, y0, 5, y0 + 1, "0"); c.px(4, y0 + 1, "6"); c.px(11, y0 + 1, "6")
    elif kind == "blink":
        m(4, y0 + 1, 5, y0 + 1, "0")
    elif kind == "hurt":   # > <
        for q in ((0, 0), (1, 1), (0, 2)):
            c.px(4 + q[0], y0 + q[1], "0"); c.px(11 - q[0], y0 + q[1], "0")
    elif kind == "ko":     # ×
        for q in ((0, 0), (2, 0), (1, 1), (0, 2), (2, 2)):
            c.px(3 + q[0], y0 + q[1], "0"); c.px(10 + q[0], y0 + q[1], "0")


# ---------------- 勇者 ----------------
def hero_upper(p):
    c, m = mk(16, 24)
    # 髪・顔
    m(2, 3, 7, 5, "e"); m(4, 2, 7, 2, "e"); m(2, 6, 2, 8, "e")
    m(3, 6, 7, 10, "9"); m(3, 6, 4, 6, "e"); m(3, 10, 7, 10, "6")
    for x in (5, 10, 6, 9): c.px(x, 3 if x in (5, 10) else 2, "f")
    eyes(c, m, p.get("eyes", "open"))
    # 胴・ベルト・スカーフ
    m(4, 12, 7, 18, "a"); m(4, 16, 7, 16, "d"); c.px(7, 16, "p"); c.px(8, 16, "p")
    m(4, 11, 7, 12, "n"); c.px(11, 13, "n"); c.px(12, 14, "m")
    if p.get("scarf") == "fly": c.px(12, 13, "n"); c.px(13, 13, "m"); c.px(14, 12, "m")
    # 左腕+盾
    la = p.get("larm", 0)
    c.rect(2, 12 + la, 3, 16 + la, "a"); c.rect(2, 17 + la, 3, 17 + la, "9")
    c.ellipse(2, 16 + la, 2, 3, "n"); c.px(2, 16 + la, "p"); c.px(1, 14 + la, "o")
    # 右腕+剣
    s = p.get("sword", "down")
    if s == "down":
        ra = p.get("rarm", 0)
        c.rect(12, 12 + ra, 13, 16 + ra, "a"); c.rect(12, 17 + ra, 13, 17 + ra, "9")
        c.rect(14, 7 + ra, 14, 14 + ra, "b"); c.rect(15, 7 + ra, 15, 14 + ra, "5")
        c.rect(13, 15 + ra, 15, 15 + ra, "p"); c.rect(14, 16 + ra, 14, 17 + ra, "d")
    elif s == "up":      # 振りかぶり
        c.rect(12, 9, 13, 13, "a"); c.rect(13, 8, 14, 9, "9")
        c.rect(13, 7, 15, 7, "p"); c.rect(14, 0, 14, 6, "b"); c.rect(15, 0, 15, 6, "5")
    elif s == "slash":   # 左へ横に払う
        c.rect(11, 12, 12, 14, "a"); c.rect(12, 13, 13, 14, "9")
        c.rect(11, 11, 11, 16, "p"); c.rect(1, 13, 10, 13, "b"); c.rect(1, 14, 10, 14, "5"); c.px(0, 13, "b")
        c.rect(14, 12, 15, 13, "8"); c.rect(0, 16, 2, 16, "8")  # 風切り
    elif s == "low":     # 振り下ろしたあと
        c.rect(12, 13, 13, 17, "a"); c.rect(12, 18, 13, 18, "9")
        c.rect(11, 18, 14, 18, "p")
        c.line(12, 19, 8, 23, "b"); c.line(13, 19, 9, 23, "5")
    return c


def hero_lower(p):
    c, m = mk(16, 24)
    L, R = p.get("legs", "stand"), None
    # 左脚(画面左 x5-6)・右脚(x9-10) を別々に
    def leg(x, lift):
        if lift:
            c.rect(x, 19, x + 1, 19, "2"); c.rect(x - 1 if x < 8 else x, 20, x + 1 if x < 8 else x + 2, 21, "d")
        else:
            c.rect(x, 19, x + 1, 20, "2"); c.rect(x - 1 if x < 8 else x, 21, x + 1 if x < 8 else x + 2, 22, "d")
    leg(5, L == "L"); leg(9, L == "R")
    return c


def hero_frame(p):
    c = Canvas(16, 24)
    c.blit(hero_lower(p), 0, 0)
    c.blit(hero_upper(p), p.get("dx", 0), p.get("dy", 0))
    return c.outline("0", diag=True, pad=1)


HERO = {
    "idle": (4, True, [dict(), dict(dy=1), dict(eyes="blink"), dict(dy=1)]),
    "walk": (8, True, [dict(legs="L", dy=1, larm=1, scarf="fly"), dict(dy=0),
                       dict(legs="R", dy=1, rarm=1, scarf="fly"), dict(dy=0)]),
    "attack": (10, False, [dict(sword="up", dy=1, dx=-1, legs="stand"),
                           dict(sword="slash", dx=1, scarf="fly"),
                           dict(sword="slash", dx=1, scarf="fly", eyes="blink"),
                           dict(sword="low", dy=1)]),
    "hurt": (6, False, [dict(eyes="hurt", dx=-1, sword="down", rarm=1), dict(eyes="hurt", dx=-1, dy=1, rarm=1)]),
    "ko": (4, False, [dict(eyes="ko", dy=1, dx=-1), dict(eyes="ko", dy=3, legs="L")]),
}


# ---------------- 魔法使い ----------------
def mage_upper(p):
    c, m = mk(16, 26)
    m(3, 9, 7, 10, "8"); m(2, 11, 3, 15, "8")
    m(4, 9, 7, 13, "9"); m(4, 9, 7, 9, "8"); m(4, 13, 7, 13, "6")
    k = p.get("eyes", "open")
    if k == "open": m(5, 11, 5, 11, "a"); m(5, 12, 5, 12, "0"); c.px(4, 12, "6"); c.px(11, 12, "6")
    elif k == "blink": m(4, 12, 5, 12, "0")
    elif k == "hurt":
        for q in ((0, 0), (1, 1), (0, 2)):
            c.px(4 + q[0], 10 + q[1], "0"); c.px(11 - q[0], 10 + q[1], "0")
    elif k == "ko":
        for q in ((0, 0), (2, 0), (1, 1), (0, 2), (2, 2)):
            c.px(3 + q[0], 10 + q[1], "0"); c.px(10 + q[0], 10 + q[1], "0")
    # 帽子
    c.rect(1, 8, 14, 8, "t"); c.px(0, 8, "t"); c.px(15, 8, "t")
    m(4, 6, 7, 7, "t"); m(5, 4, 7, 5, "t"); m(6, 2, 7, 3, "t")
    c.rect(4, 7, 11, 7, "p"); c.px(8, 5, "p"); c.px(9, 1, "t"); c.px(10, 1, "t"); c.px(10, 0, "a")
    c.px(5, 5, "a"); c.px(5, 6, "a")
    # 左袖
    la = p.get("larm", "down")
    if la == "down":
        c.rect(2, 14, 3, 18, "t"); c.rect(2, 18, 3, 18, "a"); c.rect(2, 19, 3, 19, "9")
    else:
        c.rect(2, 12, 3, 15, "t"); c.rect(2, 11, 3, 11, "a"); c.rect(2, 9, 3, 10, "9")
    # 杖+右腕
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
        c.circle(14, 3, 2, "p"); c.circle(14, 3, 1, "q"); c.px(14, 3, "b")
        for q in ((11, 1), (11, 5), (7, 3), (9, 0), (8, 6)): c.px(q[0], q[1], "q")
    return c


def mage_lower(p):
    c, m = mk(16, 26)
    sw = p.get("sway", 0)
    for y in range(14, 22):
        h = 3 + (y - 14) // 3
        x0, x1 = 8 - h, 7 + h
        if y >= 20: x0 += sw; x1 += sw   # すそがゆれる
        c.rect(x0, y, x1, y, "t")
    c.rect(1 + sw, 21, 6 + sw, 21, "a"); c.rect(9 + sw, 21, 14 + sw, 21, "a")
    c.rect(4, 17, 11, 17, "p")
    L = p.get("legs", "stand")
    c.rect(5, 22, 6, 23 if L != "L" else 22, "d"); c.rect(9, 22, 10, 23 if L != "R" else 22, "d")
    if L == "L": c.rect(5, 22, 6, 23, "d"); c.rect(9, 22, 10, 22, "d")
    return c


def mage_frame(p):
    c = Canvas(16, 26)
    c.blit(mage_lower(p), 0, 0)
    c.blit(mage_upper(p), p.get("dx", 0), p.get("dy", 0))
    return c.outline("0", diag=True, pad=1)


MAGE = {
    "idle": (4, True, [dict(), dict(dy=1, sdy=1), dict(eyes="blink"), dict(dy=1, sdy=1)]),
    "walk": (8, True, [dict(legs="L", sway=1, dy=1), dict(), dict(legs="R", sway=-1, dy=1), dict()]),
    "attack": (8, False, [dict(staff="raise", larm="up", dy=0), dict(staff="cast", larm="up"),
                          dict(staff="cast", larm="up", eyes="blink"), dict(staff="down", dy=1)]),
    "hurt": (6, False, [dict(eyes="hurt", dx=-1), dict(eyes="hurt", dx=-1, dy=1)]),
    "ko": (4, False, [dict(eyes="ko", dy=1, dx=-1), dict(eyes="ko", dy=3)]),
}

# ---------------- 書き出し ----------------
all_items = []
for who, table, fr in (("hero", HERO, hero_frame), ("mage", MAGE, mage_frame)):
    for act, (fps, loop, poses) in table.items():
        frames = [fr(p) for p in poses]
        base = f"{who}_{act}"
        save_sheet(frames, str(ASSET / f"{base}.png"))
        save_meta(str(ASSET / f"{base}.json"), frame_w=frames[0].w, frame_h=frames[0].h,
                  frames=len(frames), fps=fps, loop=loop)
        for i, f in enumerate(frames): all_items.append((f"{base}{i}", f))
    contact_sheet([(n, f) for n, f in all_items if n.startswith(who)], str(PREV / f"_{who}.png"), scale=5, cols=10)
print("検査:", lint(all_items) or "問題なし", "/ コマ数", len(all_items))
