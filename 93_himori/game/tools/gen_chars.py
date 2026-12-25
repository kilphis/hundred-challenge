"""勇者と魔法使いのドット絵(3つの作風 A/B/C の静止画案)。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_chars.py
色は palette_world.txt の 32 色。出力は ../../design/chars/<案>_<hero|mage>.png と一覧 _sheet.png。
"""
from pathlib import Path
from pixlib import Canvas, save_png, contact_sheet, lint

OUT = Path(__file__).resolve().parent.parent.parent / "design" / "chars"
OUT.mkdir(parents=True, exist_ok=True)


def mk(W, H):
    c = Canvas(W, H)
    def m(x0, y0, x1, y1, col):  # 左右対称に塗る
        c.rect(x0, y0, x1, y1, col)
        c.rect(W - 1 - x1, y0, W - 1 - x0, y1, col)
    return c, m


# ---------- 案 A: ちびっこ(2.5頭身・黒い輪郭・16x24 + 輪郭) ----------
def a_hero():
    c, m = mk(16, 24)
    m(5, 19, 6, 20, "2"); m(4, 21, 6, 22, "d")            # 脚・ブーツ
    m(4, 12, 7, 18, "a"); m(4, 16, 7, 16, "d")             # 胴・ベルト
    c.px(7, 16, "p"); c.px(8, 16, "p")
    m(2, 12, 3, 16, "a"); m(2, 17, 3, 17, "9")             # 腕・手
    m(2, 3, 7, 5, "e"); m(4, 2, 7, 2, "e"); m(2, 6, 2, 8, "e")  # 髪
    m(3, 6, 7, 10, "9"); m(3, 6, 4, 6, "e"); m(3, 10, 7, 10, "6")  # 顔
    c.px(5, 3, "f"); c.px(10, 3, "f"); c.px(6, 2, "f"); c.px(9, 2, "f")
    m(5, 8, 5, 9, "0"); m(4, 9, 4, 9, "6")                 # 目・ほお
    m(4, 11, 7, 12, "n"); c.px(11, 13, "n"); c.px(12, 14, "m")  # スカーフ
    c.rect(14, 7, 14, 14, "b"); c.rect(15, 7, 15, 14, "5")  # 剣
    c.rect(13, 15, 15, 15, "p"); c.rect(14, 16, 14, 17, "d")
    c.px(13, 16, "9"); c.px(13, 17, "9")
    c.ellipse(2, 16, 2, 3, "n"); c.px(2, 16, "p"); c.px(1, 14, "o")  # 盾
    return c.outline("0", diag=True, pad=1)


def a_mage():
    c, m = mk(16, 26)
    m(5, 22, 6, 23, "d")                                    # 靴
    for y in range(14, 22):                                  # ローブ(すそへ広がる)
        h = 3 + (y - 14) // 3
        c.rect(8 - h, y, 7 + h, y, "t")
    m(1, 21, 6, 21, "a")                                     # すそ飾り
    c.rect(4, 17, 11, 17, "p")                               # 帯
    m(2, 14, 3, 18, "t"); m(2, 19, 3, 19, "9"); m(2, 18, 3, 18, "a")  # 袖・手
    m(3, 9, 7, 10, "8"); m(2, 11, 3, 15, "8")               # 髪(銀)
    m(4, 9, 7, 13, "9"); m(4, 9, 7, 9, "8"); m(4, 13, 7, 13, "6")  # 顔
    m(5, 11, 5, 11, "a"); m(5, 12, 5, 12, "0"); m(4, 12, 4, 12, "6")  # 目
    c.rect(1, 8, 14, 8, "t"); c.rect(0, 8, 0, 8, "t"); c.rect(15, 8, 15, 8, "t")  # つば
    m(4, 6, 7, 7, "t"); m(5, 4, 7, 5, "t"); m(6, 2, 7, 3, "t")
    c.rect(4, 7, 11, 7, "p"); c.px(8, 5, "p"); c.px(9, 1, "t"); c.px(10, 1, "t"); c.px(10, 0, "a")
    c.px(5, 5, "a"); c.px(5, 6, "a")                         # ハイライト
    c.rect(14, 8, 14, 20, "e"); c.rect(13, 8, 15, 8, "e")    # 杖
    c.circle(14, 6, 1, "v"); c.px(14, 5, "b"); c.px(15, 7, "u")
    c.px(13, 16, "9"); c.px(14, 16, "9")
    return c.outline("0", diag=True, pad=1)


# ---------- 案 B: 標準(3.5頭身・陰影つき・24x34) ----------
def b_hero():
    c, m = mk(24, 34)
    m(6, 16, 7, 28, "m"); m(6, 24, 6, 28, "8c" if False else "m")  # マント
    m(7, 26, 10, 29, "2"); m(7, 30, 10, 31, "d"); m(6, 31, 9, 31, "c")  # 脚・靴
    c.rect(11, 26, 12, 29, "0")                                # 脚のすき間
    m(8, 15, 11, 25, "a"); c.rect(8, 16, 8, 23, "4"); c.rect(15, 16, 15, 23, "2")  # 胴
    c.rect(11, 15, 12, 23, "b"); c.px(11, 18, "p"); c.px(12, 18, "p"); c.px(11, 19, "p"); c.px(12, 19, "p")
    c.rect(8, 24, 15, 24, "d"); c.rect(11, 24, 12, 24, "p")   # ベルト
    m(5, 15, 7, 16, "5"); c.px(5, 15, "b"); c.px(6, 15, "b")  # 肩当て
    m(5, 17, 6, 22, "a"); m(5, 23, 6, 24, "9")                 # 腕・手
    m(4, 4, 11, 8, "e"); m(6, 2, 11, 3, "e"); m(5, 6, 5, 9, "e")   # 髪
    c.rect(10, 1, 13, 1, "e"); c.px(9, 2, "e"); c.px(14, 2, "e"); c.px(7, 1, "d"); c.px(16, 1, "d")
    m(6, 9, 11, 14, "9"); c.rect(6, 14, 17, 14, "6")           # 顔
    m(5, 8, 11, 8, "n"); c.rect(6, 8, 17, 8, "n"); c.px(5, 9, "m"); c.px(18, 9, "m")  # はちまき
    c.px(7, 5, "f"); c.px(9, 4, "f"); c.px(14, 4, "d"); c.px(11, 3, "f")
    m(8, 10, 8, 11, "0"); m(7, 12, 7, 12, "6"); c.px(11, 13, "6"); c.px(12, 13, "6")
    c.rect(19, 8, 19, 21, "b"); c.rect(20, 8, 20, 21, "5"); c.px(19, 7, "b")  # 剣
    c.rect(17, 22, 22, 22, "p"); c.rect(19, 23, 20, 26, "d"); c.rect(19, 27, 20, 27, "p")
    c.rect(17, 23, 18, 24, "9")
    c.ellipse(3, 21, 3, 5, "n"); c.ellipse(3, 21, 3, 5, "p", fill=False); c.rect(2, 20, 3, 22, "p"); c.px(2, 20, "q")
    return c.outline("0", diag=True, pad=1)


def b_mage():
    c, m = mk(24, 34)
    m(5, 10, 6, 22, "8")                                         # 髪(銀・長い)
    m(8, 31, 10, 32, "d")                                        # 靴
    for y in range(17, 32):                                      # ローブ
        h = 4 + (y - 17) // 5
        c.rect(12 - h, y, 11 + h, y, "t")
        c.px(12 - h, y, "a"); c.px(11 + h, y, "1")
    c.rect(5, 30, 18, 31, "a"); c.rect(11, 20, 12, 31, "t"); c.rect(11, 20, 11, 31, "t")
    c.rect(8, 22, 15, 22, "p"); c.px(11, 22, "q"); c.px(12, 22, "q")  # 帯
    c.rect(10, 17, 13, 17, "b"); c.rect(11, 18, 12, 19, "b")     # えり
    m(4, 18, 6, 24, "t"); m(4, 23, 6, 24, "a"); m(4, 25, 6, 26, "9")  # 袖・手
    c.rect(4, 18, 4, 24, "6b4f8f" if False else "t")
    m(7, 10, 11, 16, "9"); m(7, 10, 11, 11, "8"); c.rect(7, 16, 16, 16, "6")  # 顔
    c.rect(9, 12, 9, 13, "a"); c.rect(14, 12, 14, 13, "a"); c.px(8, 14, "6"); c.px(15, 14, "6")
    c.px(11, 14, "6"); c.px(12, 14, "6")
    c.rect(4, 8, 19, 9, "t"); c.rect(5, 9, 18, 9, "1")           # つば
    for i, (hw, y) in enumerate([(1, 0), (1, 1), (2, 2), (3, 3), (3, 4), (4, 5), (4, 6), (5, 7)]):
        c.rect(12 - hw, y, 11 + hw, y, "t")
    c.rect(7, 7, 16, 7, "p"); c.px(11, 4, "p"); c.px(12, 3, "q"); c.px(13, 0, "t"); c.px(14, 0, "t")
    c.px(9, 5, "a"); c.px(9, 6, "a"); c.px(10, 3, "a")
    c.rect(20, 11, 20, 31, "e"); c.rect(21, 11, 21, 31, "d")     # 杖
    c.circle(20, 8, 2, "v"); c.px(19, 7, "b"); c.px(20, 7, "b"); c.px(21, 10, "u"); c.px(22, 9, "u")
    c.rect(19, 22, 20, 24, "9")
    return c.outline("0", diag=True, pad=1)


# ---------- 案 C: ミニ(16x16・輪郭なし・色を絞る) ----------
def c_hero():
    c, m = mk(16, 16)
    m(5, 13, 6, 14, "d")
    m(4, 9, 7, 12, "a"); c.rect(4, 11, 11, 11, "p")
    m(3, 9, 3, 11, "9")
    m(4, 2, 7, 4, "5"); m(4, 3, 4, 7, "5"); c.rect(7, 1, 8, 1, "n"); c.rect(7, 2, 8, 2, "n")
    m(5, 5, 7, 8, "9"); m(5, 5, 7, 5, "5")
    m(5, 6, 5, 6, "0"); c.rect(7, 8, 8, 8, "6")
    c.rect(13, 4, 13, 10, "b"); c.rect(12, 11, 14, 11, "p"); c.px(13, 12, "d")
    c.ellipse(2, 11, 1, 2, "n"); c.px(2, 11, "p")
    return c


def c_mage():
    c, m = mk(16, 16)
    m(5, 14, 6, 14, "d")
    for y in range(9, 14):
        h = 3 + (y - 9) // 2
        c.rect(8 - h, y, 7 + h, y, "t")
    c.rect(4, 11, 11, 11, "p")
    m(5, 6, 7, 8, "9"); m(4, 6, 4, 9, "8"); m(5, 6, 7, 6, "8")
    m(5, 7, 5, 7, "0"); c.rect(6, 9, 9, 9, "b")                 # ひげ
    c.rect(2, 5, 13, 5, "t"); m(4, 3, 7, 4, "t"); c.rect(6, 2, 8, 2, "t"); c.rect(7, 1, 8, 1, "t"); c.px(9, 0, "t")
    c.rect(4, 5, 11, 5, "p")
    c.rect(13, 5, 13, 13, "e"); c.circle(13, 3, 1, "v"); c.px(13, 2, "b")
    return c


items = []
for key, fn in [("A_hero", a_hero), ("A_mage", a_mage), ("B_hero", b_hero), ("B_mage", b_mage),
                ("C_hero", c_hero), ("C_mage", c_mage)]:
    cv = fn()
    save_png(cv, OUT / f"{key}.png")
    items.append((key, cv))
contact_sheet(items, str(OUT / "_sheet.png"), scale=6, cols=6)
print("検査:", lint(items) or "問題なし")
for n, cv in items:
    print(n, cv.w if hasattr(cv, "w") else "", cv.h if hasattr(cv, "h") else "")
