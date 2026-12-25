"""day93 背景の案 4つ+今の見た目を、ゲームと同じ 320×180 の静止画にする(比較用。ゲームの素材は触らない)。
使い方: cd 93_himori/design/bg && uv run --no-project --with pillow --with numpy gen_bg_compare.py
出力: now.png A.png B.png C.png D.png(それぞれ 320×180 を 4 倍)
絵は 1px 単位の手描き風(アンチエイリアスなし)。色は palette_world.txt の 32 色が中心。
夜の暗がりは lib/fire.dart の LightLayer と同じ考え(暗い青を塗り、焚き火のまわりだけ抜く)。
"""
import math
import random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent.parent / "game" / "assets"
SPR = ASSETS / "sprites"
W, H = 320, 180
FIRE = (160, 104)  # 焚き火の足元(台の中心)

PAL = {}
for line in (HERE.parent.parent / "game" / "tools" / "palette_world.txt").read_text().splitlines():
    if line and not line.startswith("#"):
        k, v = line.split()[:2]
        PAL[k] = tuple(int(v[i:i + 2], 16) for i in (1, 3, 5))
P = lambda k: PAL[k] + (255,)


def load(path):
    return Image.open(path).convert("RGBA")


def frame(img, i, fw):
    return img.crop((i * fw, 0, (i + 1) * fw, img.height))


# ---------- 部品(手続き) ----------
def shadow(im, cx, cy, rx, ry, col="1", a=200):
    d = ImageDraw.Draw(im)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=PAL[col] + (a,))


def trunk(im, x, base_y, w, rnd, tone=0):
    """太い幹。上は画面の外へ抜ける(樹冠は見えない)。tone: 0=手前 1=奥(暗く青く)"""
    d = ImageDraw.Draw(im)
    body = [("d", "e"), ("1", "d")][tone]
    shadow(im, x, base_y, w // 2 + 9, 3)
    # 根の張り出し
    flare = [(x - w // 2 - 6, base_y + 1), (x - w // 2 - 1, base_y - 8), (x + w // 2 + 1, base_y - 8), (x + w // 2 + 6, base_y + 1)]
    d.polygon(flare, fill=P("0"))
    d.polygon([(a + (1 if a < x else -1), b - (0 if b > base_y - 2 else 0)) for a, b in flare], fill=P(body[0]))
    d.rectangle([x - w // 2 - 1, -2, x + w // 2 + 1, base_y - 6], fill=P("0"))
    d.rectangle([x - w // 2, -2, x + w // 2, base_y - 5], fill=P(body[0]))
    # 樹皮: 縦の筋と明るい面
    d.rectangle([x - w // 2 + 1, -2, x - w // 2 + max(2, w // 3), base_y - 6], fill=P(body[1]))
    for _ in range(w * 3):
        sx = rnd.randint(x - w // 2 + 1, x + w // 2 - 1)
        sy = rnd.randint(0, base_y - 12)
        d.line([sx, sy, sx, sy + rnd.randint(2, 7)], fill=P("c" if tone == 0 else "0"))
    for _ in range(w):
        sx = rnd.randint(x - w // 2 + 1, x - w // 2 + w // 2)
        sy = rnd.randint(0, base_y - 12)
        d.line([sx, sy, sx, sy + rnd.randint(1, 4)], fill=P("f" if tone == 0 else "2"))
    # 根もとの草
    for k in range(-w // 2 - 4, w // 2 + 5, 3):
        tuft(im, x + k + rnd.randint(-1, 1), base_y + 1 + rnd.randint(0, 1), rnd, rnd.randint(3, 5))


def tuft(im, x, y, rnd, h=6, cols="ijkl"):
    """草の一束。足元 (x,y)、高さ h。"""
    d = ImageDraw.Draw(im)
    n = rnd.randint(3, 5)
    for k in range(n):
        dx = (k - n // 2) * 1
        lean = rnd.choice([-2, -1, 0, 1, 2])
        hh = h - abs(k - n // 2) * 1 + rnd.randint(-1, 1)
        hh = max(3, hh)
        for t in range(hh):
            px = x + dx + int(lean * t / hh)
            col = cols[0] if t < hh * 0.3 else (cols[1] if t < hh * 0.65 else cols[2])
            if t == hh - 1 and rnd.random() < 0.4:
                col = cols[3]
            d.point((px, y - t), fill=P(col))


def blob(im, cx, cy, rx, ry, rnd, lobes=6, tone="j", berries=False):
    """ふわっとした茂み(スケッチの雲型)。足元 cy。"""
    m = Image.new("L", (W + 40, H + 40), 0)
    md = ImageDraw.Draw(m)
    pts = []
    for k in range(lobes):
        ang = math.pi * (0.08 + 0.84 * k / max(1, lobes - 1))
        lx = cx + math.cos(ang + math.pi) * rx * 0.62
        ly = cy - ry * 0.55 - math.sin(ang) * ry * 0.30 + rnd.randint(-1, 1)
        r = ry * rnd.uniform(0.45, 0.62)
        pts.append((lx, ly, r))
    md.ellipse([cx - rx * 0.85, cy - ry * 0.9, cx + rx * 0.85, cy], fill=255)
    for lx, ly, r in pts:
        md.ellipse([lx - r, ly - r, lx + r, ly + r], fill=255)
    a = np.array(m) > 0
    pad = np.pad(a, 1)
    grown = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:] | a
    edge = grown & ~a
    ys = np.where(a.any(axis=1))[0]
    y0, y1 = ys.min(), ys.max()
    arr = np.array(im)
    cols = {"j": ("l", "k", "j", "i"), "i": ("k", "j", "i", "i"), "u": ("v", "u", "i", "i")}[tone]
    for y in range(y0, y1 + 1):
        t = (y - y0) / max(1, y1 - y0)
        c = cols[0] if t < 0.18 else cols[1] if t < 0.45 else cols[2] if t < 0.8 else cols[3]
        row = a[y]
        arr[y][row] = P(c)
    # 葉の点
    for _ in range(int(a.sum() / 14)):
        y = rnd.randint(y0, y1)
        xs = np.where(a[y])[0]
        if len(xs):
            x = rnd.choice(list(xs))
            arr[y][x] = P(rnd.choice(["i", "k", "j"]))
            if y + 1 <= y1 and a[y + 1][x]:
                arr[y + 1][x] = P("i")
    if berries:
        for _ in range(3):
            y = rnd.randint(y0 + 3, y1 - 2)
            xs = np.where(a[y])[0]
            if len(xs):
                arr[y][rnd.choice(list(xs))] = P("n")
    arr[edge] = P("0")
    im.paste(Image.fromarray(arr[:H, :W]), (0, 0)) if arr.shape[0] >= H else None
    return


def fluffy(im, cx, cy, rx, ry, rnd, lobes=6, tone="j", berries=False):
    """blob を、画面と同じ大きさのレイヤーに描いて重ねる(はみ出しも許す)。"""
    shadow(im, cx, cy, int(rx * 0.95), max(2, ry // 5))
    layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
    # blob は arr を作り直すので、透明レイヤー上で描く
    arr = np.zeros((im.size[1] + 40, im.size[0] + 40, 4), np.uint8)
    base = Image.fromarray(arr)
    _blob_into(base, cx, cy, rx, ry, rnd, lobes, tone, berries)
    layer = base.crop((0, 0, im.size[0], im.size[1]))
    im.alpha_composite(layer)


def _blob_into(im, cx, cy, rx, ry, rnd, lobes, tone, berries):
    m = Image.new("L", im.size, 0)
    md = ImageDraw.Draw(m)
    md.rounded_rectangle([cx - rx * 0.8, cy - ry * 0.6, cx + rx * 0.8, cy], radius=int(ry * 0.3), fill=255)
    lobes = max(3, lobes - 2)
    for k in range(lobes):
        t = k / max(1, lobes - 1)
        lx = cx - rx * 0.62 + t * rx * 1.24
        ly = cy - ry * (0.42 + 0.34 * math.sin(t * math.pi)) + rnd.randint(-2, 2)
        r = ry * rnd.uniform(0.38, 0.52)
        md.ellipse([lx - r, ly - r, lx + r, ly + r], fill=255)
    a = np.array(m) > 0
    pad = np.pad(a, 1)
    grown = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:] | a
    edge = grown & ~a
    ys = np.where(a.any(axis=1))[0]
    y0, y1 = ys.min(), ys.max()
    arr = np.array(im)
    cols = {"j": ("l", "k", "j", "i"), "i": ("k", "j", "i", "i"), "u": ("v", "u", "i", "i")}[tone]
    for y in range(y0, y1 + 1):
        t = (y - y0) / max(1, y1 - y0)
        c = cols[0] if t < 0.15 else cols[1] if t < 0.42 else cols[2] if t < 0.78 else cols[3]
        arr[y][a[y]] = P(c)
    for _ in range(int(a.sum() / 12)):
        y = rnd.randint(y0, y1)
        xs = np.where(a[y])[0]
        if len(xs):
            x = int(rnd.choice(list(xs)))
            arr[y][x] = P(rnd.choice(["i", "k", "j"]))
            if y + 1 <= y1 and a[y + 1][x]:
                arr[y + 1][x] = P("i")
    if berries:
        for _ in range(3):
            y = rnd.randint(y0 + 3, y1 - 2)
            xs = np.where(a[y])[0]
            if len(xs):
                arr[y][int(rnd.choice(list(xs)))] = P("n")
    arr[edge] = P("0")
    im.paste(Image.fromarray(arr), (0, 0))


def ground_base(rnd, base="i", spots=("j", "i"), density=0.045, dark_patches=True):
    """草の地面: 暗い緑地に、ところどころの明るい草の点。かたまり(斑)で濃淡をつける。"""
    arr = np.zeros((H, W, 4), np.uint8)
    arr[:] = P(base)
    # 低周波の濃淡(斑)
    gx, gy = W // 14 + 2, H // 14 + 2
    g = np.array([[rnd.random() for _ in range(gx)] for _ in range(gy)])
    for y in range(H):
        for x in range(W):
            fx, fy = x / 14, y / 14
            x0, y0 = int(fx), int(fy)
            tx, ty = fx - x0, fy - y0
            v = (g[y0][x0] * (1 - tx) + g[y0][x0 + 1] * tx) * (1 - ty) + (g[y0 + 1][x0] * (1 - tx) + g[y0 + 1][x0 + 1] * tx) * ty
            if dark_patches and v < 0.36:
                arr[y][x] = P("0") if rnd.random() < 0.16 else P("i")
                arr[y][x] = (np.array(P("i")) * 0.78).astype(np.uint8)
                arr[y][x][3] = 255
            elif v > 0.68:
                arr[y][x] = P("j") if rnd.random() < 0.10 else P(base)
    im = Image.fromarray(arr)
    d = ImageDraw.Draw(im)
    for _ in range(int(W * H * density)):
        x, y = rnd.randrange(W), rnd.randrange(H)
        c = rnd.choice(spots)
        d.point((x, y), fill=P(c))
        if rnd.random() < 0.5:
            d.point((x + 1, y), fill=P(c))
        if rnd.random() < 0.25:
            d.point((x, y - 1), fill=P("k"))
    return im


def dirt_ring(im, rnd, rx=44, ry=24, inner=None, col=("d", "c", "e")):
    """焚き火のまわりの踏み固めた地面(ぎざぎざの縁)。"""
    cx, cy = FIRE
    arr = np.array(im)
    for y in range(cy - ry - 6, cy + ry + 6):
        for x in range(cx - rx - 8, cx + rx + 8):
            if not (0 <= x < W and 0 <= y < H):
                continue
            dx, dy = (x - cx) / rx, (y - cy) / ry
            r = math.hypot(dx, dy) + (rnd.random() - 0.5) * 0.16
            if r < 1.0:
                arr[y][x] = P(col[0]) if rnd.random() < 0.8 else P(col[1])
                if rnd.random() < 0.05:
                    arr[y][x] = P(col[2])
            elif r < 1.12 and rnd.random() < 0.5:
                arr[y][x] = P(col[1])
    im.paste(Image.fromarray(arr), (0, 0))


def stone_ring(im, rnd, rx=44, ry=24, n=22):
    d = ImageDraw.Draw(im)
    cx, cy = FIRE
    for k in range(n):
        a = 2 * math.pi * k / n + rnd.uniform(-0.08, 0.08)
        x = int(cx + math.cos(a) * rx)
        y = int(cy + math.sin(a) * ry)
        w, h = rnd.randint(4, 6), rnd.randint(3, 4)
        d.ellipse([x - w // 2 - 1, y - h // 2 - 1, x + w // 2 + 1, y + h // 2 + 1], fill=P("0"))
        d.ellipse([x - w // 2, y - h // 2, x + w // 2, y + h // 2], fill=P("3"))
        d.line([x - w // 2 + 1, y - h // 2, x + w // 2 - 1, y - h // 2], fill=P("5"))


def mushroom_ring(im, rnd, rx=50, ry=27, n=14):
    d = ImageDraw.Draw(im)
    cx, cy = FIRE
    for k in range(n):
        a = 2 * math.pi * k / n + rnd.uniform(-0.12, 0.12)
        x = int(cx + math.cos(a) * rx)
        y = int(cy + math.sin(a) * ry)
        d.line([x, y, x, y - 2], fill=P("h"))
        d.rectangle([x - 2, y - 4, x + 2, y - 3], fill=P("n"))
        d.point((x, y - 4), fill=P("h"))
        d.point((x - 2, y - 3), fill=P("m"))


def canopy_shadow(im, depth=58, strength=0.92, col="0"):
    """上端の樹冠の影。4×4 の並び(ディザ)で段にする=ドット絵のまま暗くする。"""
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    arr = np.array(im).astype(np.float32)
    tgt = np.array(PAL[col], np.float32)
    for y in range(min(depth, H)):
        a = strength * (1 - y / depth) ** 1.3
        lv = round(a * 4) / 4  # 4 段
        a_hi = a
        for x in range(W):
            use = (a * 4 - int(a * 4)) > bayer[y % 4][x % 4]
            q = (int(a * 4) + (1 if use else 0)) / 4.0
            arr[y][x][:3] = arr[y][x][:3] * (1 - q) + tgt * q
    im.paste(Image.fromarray(arr.astype(np.uint8)), (0, 0))


def side_shadow(im, width=40, strength=0.8, left=True, right=True):
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    arr = np.array(im).astype(np.float32)
    tgt = np.array(PAL["0"], np.float32)
    for x in range(width):
        a = strength * (1 - x / width) ** 1.4
        for y in range(H):
            for side in ((x,) if left else ()) + ((W - 1 - x,) if right else ()):
                use = (a * 4 - int(a * 4)) > bayer[y % 4][side % 4]
                q = (int(a * 4) + (1 if use else 0)) / 4.0
                arr[y][side][:3] = arr[y][side][:3] * (1 - q) + tgt * q
    im.paste(Image.fromarray(arr.astype(np.uint8)), (0, 0))


# ---------- 人と焚き火 ----------
def place(im, spr, foot_x, foot_y, fw=None, idx=0, foot_off=3):
    s = frame(spr, idx, fw) if fw else spr
    im.alpha_composite(s, (foot_x - s.width // 2, foot_y - (s.height - foot_off)))


def campfire(im, with_base=True):
    base = load(SPR / "campbase_unlit.png")
    fx = load(ASSETS / "fx" / "campfire.png")
    shadow(im, FIRE[0], FIRE[1] + 4, 20, 5, a=170)
    im.alpha_composite(base, (FIRE[0] - 16, FIRE[1] - 12 - 1))
    f = frame(fx, 2, 40)
    im.alpha_composite(f, (FIRE[0] - 20, FIRE[1] - 12 + 12 - 36 + 3))


def party(im):
    hero = load(SPR / "hero_idle.png")
    mage = load(SPR / "mage_idle.png")
    place(im, hero, FIRE[0] - 34, FIRE[1] + 20, 18)
    place(im, mage, FIRE[0] + 30, FIRE[1] + 16, 18)


# ---------- 夜の暗がり ----------
def night(im, tint=(8, 10, 28), dark=0.66, radius=118, warm=0.22, moon=None):
    arr = np.array(im.convert("RGB")).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    fx, fy = FIRE[0], FIRE[1] - 10
    dist = np.hypot((xx - fx), (yy - fy) * 1.08)
    t = np.clip(dist / radius, 0, 1)
    hole = np.where(t < 0.55, 1 - 0.2 * (t / 0.55), 0.8 * (1 - (t - 0.55) / 0.45))  # 中心 1 → 外 0
    hole = np.clip(hole, 0, 1)
    a = (dark * (1 - hole))[..., None]
    out = arr * (1 - a) + np.array(tint, np.float32) * a
    glow = np.clip(1 - dist / (radius * 0.85), 0, 1) ** 2 * warm
    out += glow[..., None] * np.array([255, 150, 60], np.float32)
    if moon is not None:
        out += np.array(moon, np.float32)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).convert("RGBA")


def fireflies(im, rnd, n=14, avoid=FIRE, col="q"):
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = rnd.randint(8, W - 8), rnd.randint(20, H - 8)
        d.point((x, y), fill=P(col))
        d.point((x + 1, y), fill=P("p"))


def finish(im, name, **kw):
    out = night(im, **kw)
    out.resize((W * 4, H * 4), Image.NEAREST).save(HERE / f"{name}.png")


# ================= 5 つの場面 =================
def scene_now():
    """いまの見た目(16×16 の草タイルを敷いて、焚き火と人)。"""
    im = Image.new("RGBA", (W, H))
    tiles = [load(SPR / f"ground_grass_{i}.png") for i in (1, 2, 3)] + [load(SPR / "ground_dirt.png"), load(SPR / "ground_flower.png")]
    for y in range(math.ceil(H / 16)):
        for x in range(math.ceil(W / 16)):
            h = (x * 73856093) ^ (y * 19349663)
            r = (h & 0xFFFF) % 100
            i = r % 3 if r < 88 else (3 if r < 93 else 4)
            im.alpha_composite(tiles[i], (x * 16, y * 16))
    campfire(im)
    party(im)
    finish(im, "now")


def scene_A():
    """A 森の縁: スケッチどおり。上に幹が並び、まわりに丸い茂み、中央に踏み固めた地面の輪。"""
    rnd = random.Random(11)
    im = ground_base(rnd)
    dirt_ring(im, rnd, 46, 25)
    for _ in range(46):
        x, y = rnd.randint(4, W - 4), rnd.randint(40, H - 2)
        if ((x - FIRE[0]) / 52) ** 2 + ((y - FIRE[1]) / 30) ** 2 > 1:
            tuft(im, x, y, rnd, rnd.randint(4, 7))
    for x, y, rx, ry, b in [(44, 98, 30, 22, True), (276, 64, 28, 20, False), (292, 140, 24, 17, True), (52, 170, 32, 22, False), (214, 176, 22, 14, False)]:
        fluffy(im, x, y, rx, ry, rnd, 6, "j", b)
    for i, x in enumerate([18, 82, 148, 214, 284]):
        trunk(im, x + rnd.randint(-6, 6), 46 + rnd.randint(-5, 6), rnd.randint(9, 13), rnd)
    canopy_shadow(im, 62, 0.9)
    campfire(im)
    party(im)
    finish(im, "A")


def scene_B():
    """B 深い森: 前後2層の幹・左右にも木。石で縁取った広場。林床に落ち葉と倒木。"""
    rnd = random.Random(23)
    im = ground_base(rnd, base="i", spots=("j", "i", "1"), density=0.04)
    # 落ち葉(茶の点のかたまり)
    d = ImageDraw.Draw(im)
    for _ in range(14):
        cx, cy = rnd.randint(10, W - 10), rnd.randint(50, H - 6)
        if ((cx - FIRE[0]) / 56) ** 2 + ((cy - FIRE[1]) / 32) ** 2 < 1:
            continue
        for _ in range(rnd.randint(8, 18)):
            d.point((cx + rnd.randint(-9, 9), cy + rnd.randint(-4, 4)), fill=P(rnd.choice(["d", "e", "c", "m"])))
    stone_ring(im, rnd, 42, 23, 24)
    for _ in range(26):
        x, y = rnd.randint(4, W - 4), rnd.randint(50, H - 2)
        if ((x - FIRE[0]) / 52) ** 2 + ((y - FIRE[1]) / 30) ** 2 > 1:
            tuft(im, x, y, rnd, rnd.randint(4, 6), "iijk")
    # 倒木
    d.rectangle([228, 150, 274, 159], fill=P("0")); d.rectangle([229, 151, 273, 158], fill=P("d")); d.rectangle([229, 151, 273, 153], fill=P("e"))
    d.ellipse([224, 150, 232, 159], fill=P("0")); d.ellipse([225, 151, 231, 158], fill=P("g")); d.ellipse([227, 153, 229, 156], fill=P("f"))
    shadow(im, 252, 160, 24, 2)
    # 奥の層(青く暗い細い幹)
    for x in range(6, W, 26):
        trunk(im, x + rnd.randint(-5, 5), 38 + rnd.randint(-4, 4), rnd.randint(5, 7), rnd, tone=1)
    # 手前の層(太い幹)
    for x in [10, 96, 178, 250, 312]:
        trunk(im, x + rnd.randint(-4, 4), 56 + rnd.randint(-6, 10), rnd.randint(11, 15), rnd)
    # 左右の端にも大木
    trunk(im, -2, 120, 18, rnd); trunk(im, W + 2, 100, 18, rnd)
    for x, y, rx, ry, b in [(40, 160, 26, 17, False), (298, 170, 24, 15, True)]:
        fluffy(im, x, y, rx, ry, rnd, 5, "i", b)
    canopy_shadow(im, 78, 0.95)
    side_shadow(im, 34, 0.7)
    campfire(im)
    party(im)
    finish(im, "B", dark=0.7)


def scene_C():
    """C 草むら: 背の高い草のかたまりが一面に。木は両すみに少し。ほたる。青い月明かり。"""
    rnd = random.Random(37)
    im = ground_base(rnd, base="i", spots=("j", "i"), density=0.02)
    # 踏み固めた草(焚き火のまわりは草が短い)
    # 背の高い草の群れ: 奥から手前へ(下のものが手前に重なる)
    clumps = []
    for _ in range(95):
        x, y = rnd.randint(2, W - 2), rnd.randint(34, H)
        e = ((x - FIRE[0]) / 50) ** 2 + ((y - FIRE[1]) / 29) ** 2
        if e < 1:
            continue
        clumps.append((y, x))
    for y, x in sorted(clumps):
        for k in range(rnd.randint(3, 6)):
            tuft(im, x + rnd.randint(-5, 5), y + rnd.randint(-2, 2), rnd, rnd.randint(6, 10), "ijkl")
    # 焚き火のまわりに短い草
    for _ in range(40):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(0.2, 1.0)
        tuft(im, int(FIRE[0] + math.cos(a) * r * 48), int(FIRE[1] + math.sin(a) * r * 26), rnd, 3, "ijjk")
    # 木は両すみだけ(全体を暗く、幹の根もと+一部の樹冠の影)
    trunk(im, 24, 52, 14, rnd); trunk(im, 292, 44, 12, rnd)
    for x, y, rx, ry, b in [(110, 52, 18, 12, False), (206, 58, 20, 13, True), (60, 150, 24, 16, False)]:
        fluffy(im, x, y, rx, ry, rnd, 5, "j", b)
    canopy_shadow(im, 40, 0.8)
    campfire(im)
    party(im)
    fireflies(im, rnd, 16)
    finish(im, "C", tint=(10, 18, 44), dark=0.6, moon=(2, 5, 12))


def scene_D():
    """D 苔と根の林床: 青緑の苔の地面、うねる木の根、きのこの輪。幹は上から、羊歯(シダ)。"""
    rnd = random.Random(53)
    im = ground_base(rnd, base="i", spots=("u", "j", "i"), density=0.05)
    d = ImageDraw.Draw(im)
    # 苔のまだら(青緑)
    for _ in range(22):
        cx, cy = rnd.randint(0, W), rnd.randint(40, H)
        for _ in range(rnd.randint(30, 70)):
            x, y = cx + int(rnd.gauss(0, 7)), cy + int(rnd.gauss(0, 4))
            d.point((x, y), fill=P(rnd.choice(["u", "j", "u", "v"])))
    # 根: 幹の根もとからうねって地面を走る
    def root(x0, y0, x1, y1, w=3):
        pts = []
        for t in range(0, 21):
            u = t / 20
            x = x0 + (x1 - x0) * u
            y = y0 + (y1 - y0) * u + math.sin(u * math.pi * 2 + x0) * 4
            pts.append((x, y))
        for (x, y) in pts:
            d.ellipse([x - w, y - w + 1, x + w, y + w - 1], fill=P("0"))
        for (x, y) in pts:
            d.ellipse([x - w + 1, y - w + 2, x + w - 1, y + w - 2], fill=P("d"))
        for (x, y) in pts:
            d.point((x - 1, y - 1), fill=P("e"))
    for x in [30, 120, 210, 292]:
        root(x, 50, x + rnd.randint(-40, 40), rnd.randint(86, 108))
        root(x, 52, x + rnd.randint(-30, 30), rnd.randint(70, 92), 2)
    mushroom_ring(im, rnd)
    dirt_ring(im, rnd, 34, 18, col=("c", "d", "c"))
    # シダ
    def fern(x, y, s=1):
        for k in range(-3, 4):
            ang = k * 0.38
            for t in range(1, 8 * s):
                px = x + int(math.sin(ang) * t * 1.1)
                py = y - int(math.cos(ang) * t * 0.9) + int((t * t) / (14 * s) * (1 if abs(k) > 1 else 0))
                d.point((px, py), fill=P("j" if t < 5 else "k"))
                if t % 2 == 0:
                    d.point((px + (1 if k >= 0 else -1), py), fill=P("i"))
    for _ in range(18):
        x, y = rnd.randint(6, W - 6), rnd.randint(60, H - 2)
        if ((x - FIRE[0]) / 60) ** 2 + ((y - FIRE[1]) / 34) ** 2 > 1:
            fern(x, y, rnd.choice([1, 1, 2]))
    # ちらほらのきのこ・光る胞子
    for _ in range(9):
        x, y = rnd.randint(6, W - 6), rnd.randint(80, H - 4)
        d.line([x, y, x, y - 2], fill=P("h")); d.rectangle([x - 2, y - 4, x + 2, y - 3], fill=P("t")); d.point((x, y - 4), fill=P("s"))
    for x in [30, 120, 210, 292]:
        trunk(im, x, 50 + rnd.randint(-3, 5), rnd.randint(11, 15), rnd)
    canopy_shadow(im, 64, 0.9)
    campfire(im)
    party(im)
    fireflies(im, rnd, 20, col="v")
    finish(im, "D", tint=(8, 22, 34), dark=0.64, moon=(0, 6, 8))


if __name__ == "__main__":
    for f in (scene_now, scene_A, scene_B, scene_C, scene_D):
        f()
        print("ok", f.__name__)
