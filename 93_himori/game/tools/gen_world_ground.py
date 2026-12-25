"""day93 世界の素材: 地面タイル・木・岩・茂み・切り株・焚き火の台・たいまつの杭・テント(夜の野営地、ちびっこの画風)。
使い方: cd 93_himori/game/tools && uv run --no-project --with pillow --with numpy gen_world_ground.py
出力(../assets/sprites/): ground_* tree_* rock_* bush stump campbase_* torchpost tent (.png のみ)、
  world.meta.json、_sheet_world_ground.png、_sheet_world_ground_tiles.png、../notes/world_ground.md
地面は輪郭なし。物は黒い輪郭 0 を 1px、影 1 段。足元の線は画像の下から 3 マス上(foot_y = h-3)。
"""
import json
import random
import math
from pathlib import Path
from pixlib import Canvas, save_png, contact_sheet, lint, seam_error, PAL
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "sprites"
NOTES = HERE.parent / "assets" / "notes"
OUT.mkdir(parents=True, exist_ok=True); NOTES.mkdir(parents=True, exist_ok=True)

ITEMS = {}   # 名前 -> Canvas


# ================= 道具 =================
def wp(c, x, y, col):
    """タイル用: はみ出したら反対側へ回り込む"""
    c.px(x % c.w, y % c.h, col)


def mask_of(layer):
    return layer.a[:, :, 3] > 0


def shade_layer(layer, base, dark, light=None, rim=2):
    """base の色のドットを、右下の縁は dark・左上の縁は light に塗る(影 1 段・ハイライト)"""
    m = mask_of(layer)
    H, W = m.shape
    def inm(x, y):
        return 0 <= x < W and 0 <= y < H and m[y, x]
    from pixlib import INV
    src = layer.copy()
    for y in range(H):
        for x in range(W):
            if m[y, x] and INV.get(tuple(src.a[y, x])) == base:
                if not inm(x + 1, y + 1) or (rim >= 2 and not inm(x, y + 2)) or not inm(x + 1, y):
                    layer.px(x, y, dark)
                elif light and (not inm(x - 1, y - 1) or (rim >= 2 and not inm(x - 2, y - 2))) and not inm(x - 1, y - 1):
                    layer.px(x, y, light)
    return layer


def part(W, H, draw, base=None, dark=None, light=None, rim=2, outline=True):
    """1 つの部品を別の層に描き、影を付け、黒い輪郭を付けて返す"""
    L = Canvas(W, H)
    draw(L)
    if base:
        shade_layer(L, base, dark, light, rim)
    if outline:
        L.outline("0")
    return L


def blob(L, cx, cy, rx, ry, col):
    L.ellipse(cx, cy, rx, ry, col)


def shadow(c, cx, y, rx, ry=1, col="1"):
    """足元の接地影(絵の後ろに描く)"""
    for yy in range(y - ry, y + ry + 1):
        for xx in range(cx - rx, cx + rx + 1):
            d = ((xx - cx) / (rx + .5)) ** 2 + ((yy - y) / (ry + .5)) ** 2
            if d <= 1:
                c.px(xx, yy, col)


def thick_line(L, x0, y0, x1, y1, col, w=2, vertical=False):
    for k in range(w):
        if vertical:
            L.line(x0, y0 + k, x1, y1 + k, col)
        else:
            L.line(x0 + k, y0, x1 + k, y1, col)


# ================= 地面タイル 16x16(輪郭なし) =================
T = 16


def grass_tile(seed, kcount=1):
    rng = random.Random(seed)
    c = Canvas(T, T)
    c.rect(0, 0, T - 1, T - 1, "i")
    # 明るい緑のむら(横 2 ドットのかたまり)
    for _ in range(9):
        x, y = rng.randrange(T), rng.randrange(T)
        wp(c, x, y, "j"); wp(c, x + 1, y, "j")
    # 草の房(v の字)
    tufts = []
    for _ in range(5):
        x, y = rng.randrange(T), rng.randrange(T)
        tufts.append((x, y))
        wp(c, x, y, "j"); wp(c, x - 1, y - 1, "j"); wp(c, x + 1, y - 1, "j")
    # 少しだけ明るい緑 k(房の先)
    for x, y in rng.sample(tufts, kcount):
        wp(c, x - 1, y - 2, "k")
    return c


def dirt_tile():
    rng = random.Random(7)
    c = Canvas(T, T)
    c.rect(0, 0, T - 1, T - 1, "d")
    for _ in range(24):
        wp(c, rng.randrange(T), rng.randrange(T), "e")
    for _ in range(12):
        wp(c, rng.randrange(T), rng.randrange(T), "c")
    # 小石(2 ドット + 下に影)
    for x, y in ((3, 4),):
        wp(c, x, y, "3"); wp(c, x + 1, y, "5"); wp(c, x, y + 1, "c"); wp(c, x + 1, y + 1, "c")
    wp(c, 9, 2, "f")
    return c


def path_tile():
    """左右につながる踏み跡(横向き)。縦に使うときは回して使う。上下の端は草なので草タイルと接ぐ"""
    rng = random.Random(21)
    c = grass_tile(5, 0)
    top = [4 + round(1.3 * math.sin(2 * math.pi * x / T)) + rng.choice((0, 0, 1)) for x in range(T)]
    bot = [11 + round(1.3 * math.sin(2 * math.pi * x / T + 2)) + rng.choice((0, 0, -1)) for x in range(T)]
    # 端の凸凹を周期で閉じる
    for x in range(T):
        for y in range(top[x], bot[x] + 1):
            c.px(x, y, "d")
        # 境目: 土の縁に暗い線(c)、外側に草の j
        c.px(x, top[x], "c" if x % 2 == 0 else "d")
        c.px(x, bot[x], "c" if x % 2 == 1 else "d")
        if top[x] - 1 >= 0:
            c.px(x, top[x] - 1, "j" if x % 3 else "i")
        if bot[x] + 1 < T:
            c.px(x, bot[x] + 1, "j" if x % 3 != 1 else "i")
    for _ in range(14):
        x = rng.randrange(T); y = rng.randrange(top[x] + 1, bot[x])
        c.px(x, y, "e")
    for _ in range(5):
        x = rng.randrange(T); y = rng.randrange(top[x] + 1, bot[x])
        c.px(x, y, "c")
    c.px(6, 8, "3"); c.px(7, 8, "5"); c.px(13, 7, "f")
    return c


def flower_tile():
    c = grass_tile(31, 1)
    def big(x, y, petal, mid="p"):
        for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
            wp(c, x + dx, y + dy, petal)
        wp(c, x, y, mid)
    big(4, 4, "r"); big(11, 10, "b"); big(12, 3, "p", "q")
    # 小さな花(1 ドット + 葉)
    for x, y, col in ((1, 12, "p"), (7, 14, "r"), (8, 8, "b")):
        wp(c, x, y, col); wp(c, x, y + 1, "j")
    return c


def mushroom_tile():
    c = grass_tile(44, 1)
    big = Canvas.from_text([".nnn.", "nqnnm", "mmmmm", "..h..", "..8.."])
    small = Canvas.from_text([".rr.", "rsrm", ".8.."])
    c.blit(big, 3, 3); c.blit(small, 10, 10)
    for x, y in ((2, 8), (4, 8), (9, 13), (11, 13)):
        c.px(x, y, "0")
    return c


for n, cv in (("ground_grass_1", grass_tile(1, 1)), ("ground_grass_2", grass_tile(2, 2)),
              ("ground_grass_3", grass_tile(3, 0)), ("ground_dirt", dirt_tile()),
              ("ground_path", path_tile()), ("ground_flower", flower_tile()),
              ("ground_mushroom", mushroom_tile())):
    ITEMS[n] = cv


# ================= 木 =================
def tree_a():
    W, H = 32, 48
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, 16, foot + 1, 9, 1)
    # 幹
    def trunk(L):
        L.rect(14, 36, 17, foot, "e"); L.rect(13, foot - 1, 18, foot, "e")
    tr = part(W, H, trunk, "e", "d", "f", rim=1)
    # 幹の縦の筋
    for y in range(37, foot):
        tr.px(16, y, "d") if tr.get(16, y) == "e" else None
    c.blit(tr)
    # 針葉樹の段(上から。下の段ほど手前)
    tiers = [(3, 16, 8), (10, 24, 11), (17, 32, 13), (25, 41, 15)]
    for i, (a, b, hw) in enumerate(tiers):
        def draw(L, a=a, b=b, hw=hw, i=i):
            for r in range(a, b + 1):
                t = (r - a) / (b - a)
                w = 1 + t * hw + (1 if (r % 3 == 0 and t > .2) else 0) * 1
                L.rect(round(15.5 - w), r, round(15.5 + w) + 0, r, "j")
            # 裾のぎざぎざ
            for x in range(round(15.5 - hw) - 1, round(15.5 + hw) + 2):
                if (x + i) % 4 in (0, 1):
                    L.px(x, b + 1, "j")
        L = part(W, H, draw, "j", "i", "k", rim=2)
        # 葉の筋
        rng = random.Random(i)
        for _ in range(3 + i):
            x = rng.randrange(8, 24); y = rng.randrange(a + 4, b)
            if L.get(x, y) == "j" and L.get(x, y + 1) == "j":
                L.px(x, y, "i"); L.px(x + 1, y + 1, "i")
        c.blit(L)
    # 頂上に明るい 1 点
    c.px(15, 5, "k"); c.px(16, 6, "k")
    return c


def tree_b():
    W, H = 32, 48
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, 16, foot + 1, 9, 1)
    def trunk(L):
        L.rect(14, 28, 17, foot, "e"); L.rect(12, foot - 2, 19, foot, "e"); L.rect(13, foot - 4, 18, foot - 3, "e")
    tr = part(W, H, trunk, "e", "d", "f", rim=1)
    for y in range(30, foot - 3):
        if tr.get(16, y) == "e":
            tr.px(16, y, "d")
    c.blit(tr)
    # 葉のかたまり(奥→手前)。各かたまりに輪郭と影
    blobs = [(16, 10, 8, 7), (8, 19, 8, 7), (24, 19, 8, 7), (16, 18, 11, 9), (10, 27, 7, 5), (22, 27, 7, 5)]
    # 奥のもの(上と横)を先に、手前の大きなもの、最後に下の 2 つ
    for i, (cx, cy, rx, ry) in enumerate(blobs):
        def draw(L, cx=cx, cy=cy, rx=rx, ry=ry):
            blob(L, cx, cy, rx, ry, "j")
        L = part(W, H, draw, "j", "i", "k", rim=2)
        c.blit(L)
    # 葉のむら
    rng = random.Random(11)
    for _ in range(26):
        x = rng.randrange(4, 28); y = rng.randrange(5, 31)
        if c.get(x, y) == "j" and c.get(x + 1, y) == "j":
            c.px(x, y, "k") if rng.random() < .35 else c.px(x, y, "i")
    # 実(赤い 1 点)
    c.px(20, 15, "n"); c.px(11, 22, "n")
    return c


def tree_dead():
    W, H = 32, 44
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, 16, foot + 1, 8, 1)
    def draw(L):
        # 幹(根元が広く、上で細くなる)
        for y in range(10, foot + 1):
            t = (y - 10) / (foot - 10)
            half = 1 + 3.2 * t * t + 0.8 * t
            L.rect(round(16 - half), y, round(16 + half) - 1, y, "e")
        # 枝(太さ 2、先は細く)
        thick_line(L, 15, 24, 6, 14, "e", 2)
        thick_line(L, 6, 14, 4, 6, "e", 1)
        thick_line(L, 7, 13, 11, 8, "e", 1)
        thick_line(L, 17, 20, 25, 11, "e", 2)
        thick_line(L, 25, 11, 27, 4, "e", 1)
        thick_line(L, 24, 12, 21, 7, "e", 1)
        thick_line(L, 15, 12, 13, 4, "e", 1)
        thick_line(L, 16, 14, 18, 6, "e", 1)
        thick_line(L, 16, 29, 9, 26, "e", 1)
        thick_line(L, 9, 26, 7, 22, "e", 1)
    L = part(W, H, draw, "e", "d", "f", rim=2)
    # ふしあな
    L.px(15, 31, "0"); L.px(15, 32, "0"); L.px(16, 32, "c")
    for y in range(34, foot):
        if L.get(14, y) == "e":
            L.px(14, y, "d")
    c.blit(L)
    return c


ITEMS["tree_a"] = tree_a()
ITEMS["tree_b"] = tree_b()
ITEMS["tree_dead"] = tree_dead()


# ================= 切り株・茂み・岩 =================
def stump():
    W, H = 16, 12
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, 8, foot + 1, 6, 1)
    def side(L):
        L.rect(3, 4, 12, foot, "e")
        L.rect(2, foot - 1, 13, foot, "e")
    s = part(W, H, side, "e", "d", "f", rim=1)
    for x in (5, 8, 10):
        for y in range(6, foot):
            if s.get(x, y) == "e":
                s.px(x, y, "d")
    c.blit(s)
    def top(L):
        blob(L, 7.5, 4, 6, 3, "f")
    t = part(W, H, top, None, None, None)
    t.ellipse(7.5, 4, 6, 3, "f")
    t.ellipse(7.5, 4, 3, 1.5, "g")
    t.ellipse(7.5, 4, 1, 0, "e")
    t.px(7, 4, "d"); t.px(8, 4, "d")
    c.blit(t)
    return c


def bush():
    W, H = 20, 14
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, 10, foot + 1, 8, 1)
    for cx, cy, rx, ry in ((6, 6, 5, 4), (14, 6, 5, 4), (10, 5, 6, 5)):
        def draw(L, cx=cx, cy=cy, rx=rx, ry=ry):
            blob(L, cx, cy, rx, ry, "j")
        c.blit(part(W, H, draw, "j", "i", "k", rim=2))
    # 底の線をそろえる
    for x in range(3, 17):
        if c.get(x, foot + 1) == "0":
            pass
    rng = random.Random(3)
    for _ in range(9):
        x = rng.randrange(4, 17); y = rng.randrange(2, 9)
        if c.get(x, y) == "j":
            c.px(x, y, "i" if rng.random() < .6 else "k")
    c.px(7, 7, "n"); c.px(13, 5, "n"); c.px(10, 8, "n")
    return c


def rock(W, H, pts, seed, moss=False):
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, W // 2, foot + 1, W // 2 - 1, 1)
    def draw(L):
        L.poly(pts, "3")
    r = part(W, H, draw, "3", "2", "5", rim=2)
    rng = random.Random(seed)
    # ひび
    x = W // 2 + 1
    for k in range(3):
        if r.get(x, 3 + k) not in (".", "0"):
            r.px(x, 3 + k, "2")
        x += rng.choice((-1, 0, 1))
    # 明るい 1 点
    r.px(3, 3, "8")
    if moss:
        for x, y in ((6, 4), (7, 4), (8, 4), (7, 5), (14, 6), (15, 6), (15, 7), (5, 5)):
            if r.get(x, y) in ("3", "5"):
                r.px(x, y, "j")
        for x, y in ((7, 4), (15, 6)):
            if r.get(x, y) == "j":
                r.px(x, y, "k")
    c.blit(r)
    return c


ITEMS["stump"] = stump()
ITEMS["bush"] = bush()
ITEMS["rock_s"] = rock(12, 10, [(2, 7), (1, 4), (4, 1), (8, 1), (10, 4), (10, 7), (8, 8), (4, 8)], 1)
ITEMS["rock_l"] = rock(24, 18, [(2, 14), (1, 9), (5, 3), (11, 1), (17, 2), (21, 6), (22, 11), (20, 14), (14, 15), (6, 15)], 2, moss=True)


# ================= 焚き火の台 =================
def stones(c, back):
    """石の輪(楕円の上に並べる)。back=True は奥側(上半分)、False は手前側"""
    cx, cy, rx, ry = 16, 11, 13, 5
    n = 12
    for i in range(n):
        a = 2 * math.pi * i / n + 0.2
        sy = math.sin(a)
        if (sy < 0) != back:
            continue
        x = round(cx + rx * math.cos(a)); y = round(cy + ry * sy)
        def draw(L, x=x, y=y):
            L.rect(x - 2, y - 1, x + 1, y + 1, "3")
            L.px(x - 2, y - 1, "."); L.px(x + 1, y + 1, ".")
        s = part(32, 20, draw, "3", "2", "5", rim=1)
        # 石ごとに 1 点だけ白い
        if i % 3 == 0:
            s.px(x - 1, y - 1, "8")
        c.blit(s)


def campbase(embers):
    W, H = 32, 20
    c = Canvas(W, H)
    # 灰の地面(輪の内側)
    c.ellipse(16, 11, 11, 4, "c")
    rng = random.Random(9)
    for _ in range(14):
        x = rng.randrange(7, 25); y = rng.randrange(8, 15)
        if c.get(x, y) == "c":
            c.px(x, y, "1" if rng.random() < .6 else "3")
    stones(c, True)
    # 組んだ薪(奥→手前): 立てかけた 2 本 + 手前に横たえた 1 本
    lg = "c" if embers else "e"
    if embers:   # 崩れて低く、黒く焦げた薪
        logs = [((9, 13), (19, 9), False, 3), ((23, 13), (13, 9), False, 3), ((10, 14), (22, 14), True, 3)]
    else:
        logs = [((10, 12), (15, 3), False, 3), ((22, 12), (17, 3), False, 3), ((10, 14), (22, 14), True, 3)]
    for (x0, y0), (x1, y1), horiz, wd in logs:
        def draw(L, x0=x0, y0=y0, x1=x1, y1=y1, horiz=horiz, wd=wd):
            thick_line(L, x0, y0, x1, y1, lg, wd, vertical=horiz)
        if embers:
            L = part(W, H, draw, lg, "1", "d", rim=2)
        else:
            L = part(W, H, draw, lg, "d", "f", rim=2)
            # 切り口(端の明るい丸)
            for (ex, ey) in ((x0 + 1, y0), (x1 + (1 if not horiz else 0), y1)):
                L.px(ex, ey, "g")
            # 木目
            mx, my = (x0 + x1) // 2, (y0 + y1) // 2
            L.px(mx, my, "d"); L.px(mx + 1, my + 1, "d")
        c.blit(L)
    if embers:
        for x, y in ((14, 10), (17, 10), (12, 12), (20, 12), (16, 8), (15, 13), (19, 9)):
            c.px(x, y, "n")
        for x, y in ((14, 11), (17, 11), (16, 9), (13, 12)):
            c.px(x, y, "m")
        c.px(16, 10, "o"); c.px(18, 12, "o"); c.px(15, 8, "p")
    stones(c, False)
    return c


ITEMS["campbase_unlit"] = campbase(False)
ITEMS["campbase_embers"] = campbase(True)


# ================= たいまつの杭 =================
def torchpost():
    W, H = 8, 24
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, 4, foot + 1, 3, 1)
    L = Canvas(W, H)
    # 杭(左が明るく右が影)
    L.rect(3, 9, 5, foot, "e"); L.rect(5, 9, 5, foot, "d"); L.rect(3, 9, 3, foot - 1, "f")
    # 先の巻き布(油を吸わせた布。夜でも見えるクリーム)
    L.rect(2, 4, 5, 8, "h"); L.rect(6, 4, 6, 8, "g"); L.rect(2, 4, 2, 4, "h")
    L.line(2, 6, 6, 7, "d"); L.line(2, 8, 6, 8, "d")
    # 根元の土まんじゅう
    L.rect(2, foot - 1, 6, foot, "d"); L.px(2, foot - 1, "e")
    L.outline("0")
    c.blit(L)
    return c


ITEMS["torchpost"] = torchpost()


# ================= テント 48x40 =================
def tent():
    W, H = 48, 40
    c = Canvas(W, H)
    foot = H - 3
    shadow(c, 24, foot + 1, 20, 1)
    # 本体(正面の三角)
    def draw(L):
        for y in range(4, foot + 1):
            t = (y - 4) / (foot - 4)
            hw = 1 + t * 19
            L.rect(round(24 - hw), y, round(24 + hw) - 1, y, "a")
    L = part(48, 40, draw, None, None, None, outline=False)
    # 右半分は影(2 = 紺)、左は a、左の縁にハイライト 4
    for y in range(4, foot + 1):
        for x in range(24, 48):
            if L.get(x, y) == "a":
                L.px(x, y, "2")
    for y in range(5, foot + 1):
        t = (y - 4) / (foot - 4)
        x = round(24 - (1 + t * 19))
        L.px(x, y, "4"); L.px(x + 1, y, "4") if t > .2 else None
    # 縫い目(左右の面を分ける稜線)
    for y in range(4, foot + 1):
        L.px(23, y, "1") if L.get(23, y) in ("a", "2") else None
    # 入口(暗い三角)
    for y in range(15, foot + 1):
        t = (y - 15) / (foot - 15)
        hw = 1 + t * 8.5
        L.rect(round(24 - hw), y, round(24 + hw) - 1, y, "1")
    for y in range(24, foot + 1):
        t = (y - 15) / (foot - 15)
        hw = 1 + t * 8.5
        L.rect(round(24 - hw) + 1, y, round(24 + hw) - 2, y, "0")
    # 中の寝床(毛布の赤)と床
    L.rect(17, foot - 3, 30, foot - 1, "m"); L.rect(19, foot - 4, 28, foot - 4, "m")
    L.rect(19, foot - 3, 21, foot - 3, "n"); L.px(22, foot - 2, "n")
    # 入口の布(めくって留めた 2 本の帯)
    for y in range(15, foot + 1):
        t = (y - 15) / (foot - 15)
        hw = 1 + t * 8.5
        xl, xr = round(24 - hw), round(24 + hw) - 1
        L.px(xl, y, "8"); L.px(xl - 1, y, "5") if t > .15 else None
        L.px(xr, y, "5"); L.px(xr + 1, y, "3") if t > .15 else None
    # てっぺんの小さな旗(赤 1 点 = 夜でも見える)
    L.rect(24, 1, 24, 5, "c"); L.rect(25, 1, 27, 2, "n"); L.px(25, 3, "m"); L.px(26, 3, "m")
    L.outline("0")
    # 張り綱と杭
    for (x0, y0, x1, y1) in ((10, 25, 3, 34), (38, 25, 45, 34)):
        L.line(x0, y0, x1, y1, "g")
    for x, y in ((3, 34), (45, 34)):
        L.px(x, y, "f"); L.px(x, y + 1, "d")
    c.blit(L)
    # 足元の縁取りのやり直し(影の上に輪郭が来るように)
    return c


ITEMS["tent"] = tent()


# ================= 出力 =================
meta = {
    "_note": "foot_y = 足元の線の y(上から数える。h-3)。collide = 円(中心 x,y と半径 r。画像の左上が原点)。anchor = 重ねる fx の置き方",
}
def col(c, r=None, x=None, y=None):
    return {"x": x if x is not None else c.w // 2, "y": y if y is not None else c.h - 4, "r": r}

for n, cv in ITEMS.items():
    d = {"w": cv.w, "h": cv.h}
    if n.startswith("ground_"):
        d["tile"] = True
    else:
        d["foot_y"] = cv.h - 3
        d["foot_from_bottom"] = 3
    meta[n] = d
meta["tree_a"]["collide"] = [col(ITEMS["tree_a"], 3)]
meta["tree_b"]["collide"] = [col(ITEMS["tree_b"], 3)]
meta["tree_dead"]["collide"] = [col(ITEMS["tree_dead"], 3)]
meta["stump"]["collide"] = [col(ITEMS["stump"], 5)]
meta["bush"]["collide"] = [col(ITEMS["bush"], 6, y=8)]
meta["rock_s"]["collide"] = [col(ITEMS["rock_s"], 5, y=5)]
meta["rock_l"]["collide"] = [{"x": 12, "y": 9, "r": 10}]
meta["campbase_unlit"]["collide"] = [{"x": 16, "y": 11, "r": 11}]
meta["campbase_embers"]["collide"] = [{"x": 16, "y": 11, "r": 11}]
meta["torchpost"]["collide"] = [{"x": 4, "y": 19, "r": 2}]
meta["tent"]["collide"] = [{"x": 14, "y": 32, "r": 8}, {"x": 24, "y": 28, "r": 9}, {"x": 34, "y": 32, "r": 8}]
meta["campbase_unlit"]["anchor"] = {"fx": "fx/fire/campfire", "fx_frame": [40, 40], "fx_bottom_center": [20, 36], "place_at": [16, 12]}
meta["campbase_embers"]["anchor"] = {"fx": "fx/fire/ember_rise", "place_at": [16, 9]}
meta["torchpost"]["anchor"] = {"fx": "fx/fire/torch", "fx_frame": [24, 40], "fx_bottom_center": [12, 39], "place_at": [4, 6]}
meta["tent"]["door"] = {"x": 24, "y": 35}

(OUT / "world.meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
for n, cv in ITEMS.items():
    save_png(cv, OUT / f"{n}.png")

# 確認用の一覧(拡大)
objs = [(n, c) for n, c in ITEMS.items()]
contact_sheet(objs, OUT / "_sheet_world_ground.png", scale=4, cols=5)

# タイルを 4x4 に敷いたもの(草 3 種をまぜ、土・踏み跡・花・きのこを少し)
import random as _r
rng = _r.Random(5)
grid = [["ground_grass_%d" % rng.choice((1, 2, 3)) for _ in range(8)] for _ in range(6)]
grid[1][2] = "ground_flower"; grid[4][5] = "ground_flower"; grid[3][6] = "ground_mushroom"
for x in range(8):
    grid[5][x] = "ground_path" if x < 4 else grid[5][x]
for (y, x) in ((2, 3), (2, 4), (3, 3), (3, 4)):
    grid[y][x] = "ground_dirt"
tile_demo = Canvas(8 * T, 6 * T)
for y in range(6):
    for x in range(8):
        tile_demo.blit(ITEMS[grid[y][x]], x * T, y * T)
# 4x4 の純粋な草の繰り返し(継ぎ目の確認)も下に
rep = Canvas(8 * T, 4 * T)
for y in range(4):
    for x in range(8):
        rep.blit(ITEMS["ground_grass_%d" % (1 + (x + y) % 3)] if (x + y) % 4 else ITEMS["ground_grass_1"], x * T, y * T)
both = Canvas(8 * T, 10 * T)
both.blit(tile_demo, 0, 0); both.blit(rep, 0, 6 * T)
from PIL import Image as _I
bg = _I.new("RGBA", (both.w * 4, both.h * 4), (22, 27, 47, 255))
bg.alpha_composite(both.img(4))
bg.save(OUT / "_sheet_world_ground_tiles.png")

# 検査
msgs = lint(list(ITEMS.items()))
print("lint:", msgs or "OK")
for n in [k for k in ITEMS if k.startswith("ground_")]:
    print(n, seam_error(ITEMS[n]))
for n, cv in ITEMS.items():
    print(f"{n:16s} {cv.w}x{cv.h} 色数={len(cv.colors())}")
