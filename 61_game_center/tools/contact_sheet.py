# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy"]
# ///
"""確認用の画像を2枚作る: uv run tools/contact_sheet.py
- assets/contact_sheet.png : assets/img/*.png を 3 倍にして縦に並べたもの
- assets/scene_preview.png : 床 8x8・奥の壁・筐体・客を SPEC の座標の決まりで合成した店の一場面(2 倍)
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
IMG = ROOT / "assets" / "img"


def load(name):
    return Image.open(IMG / name).convert("RGBA")


def checker(w, h, a=(40, 40, 48), b=(52, 52, 62), n=6):
    im = Image.new("RGBA", (w, h), a)
    d = ImageDraw.Draw(im)
    for y in range(0, h, n):
        for x in range(0, w, n):
            if (x // n + y // n) % 2:
                d.rectangle([x, y, x + n - 1, y + n - 1], fill=b)
    return im


def contact_sheet(scale=3):
    files = sorted(p for p in IMG.glob("*.png"))
    rows = []
    for p in files:
        im = Image.open(p).convert("RGBA")
        rows.append((p.name, im.resize((im.width * scale, im.height * scale), Image.NEAREST)))
    W = max(r[1].width for r in rows) + 180
    # 2 列に分ける
    half = (len(rows) + 1) // 2
    cols = [rows[:half], rows[half:]]
    colw = [max(r[1].width for r in c) + 180 for c in cols]
    H = max(sum(r[1].height + 10 for r in c) for c in cols) + 10
    sheet = checker(sum(colw), H)
    d = ImageDraw.Draw(sheet)
    x0 = 0
    for c, cw in zip(cols, colw):
        y = 10
        for name, im in c:
            d.text((x0 + 6, y + 2), name, fill=(230, 230, 240))
            sheet.alpha_composite(im, (x0 + 170, y))
            y += im.height + 10
        x0 += cw
    sheet.save(ROOT / "assets" / "contact_sheet.png")


def frame(im, k, fw):
    return im.crop((k * fw, 0, (k + 1) * fw, im.height))


def scene(scale=2):
    N = 8
    OX, OY = 8 * 16 + 24, 56
    W, H = 2 * 16 * N + 48, 16 * N + 56 + 40
    bg = Image.new("RGBA", (W, H), (10, 8, 20, 255))

    def top(gx, gy):
        return (gx - gy) * 16 + OX, (gx + gy) * 8 + OY

    floor = load("floor.png")
    wl, wr = load("wall_l.png"), load("wall_r.png")
    # 床: 紫のカーペット、真ん中の通路を青、角にチェッカー、手前に入口マット
    for gy in range(N):
        for gx in range(N):
            k = 0
            if gx in (3, 4):
                k = 1
            if gx >= 6 and gy >= 5:
                k = 2
            if gy == N - 1 and gx in (3, 4):
                k = 3
            sx, sy = top(gx, gy)
            bg.alpha_composite(frame(floor, k, 32), (sx - 16, sy))
    # 壁(左の辺 gx=0 と 右の辺 gy=0)。下端 = sy+8
    for gy in range(N):
        sx, sy = top(0, gy)
        bg.alpha_composite(frame(wl, gy % 4, 16), (sx - 16, sy + 8 - 40))
    for gx in range(N):
        sx, sy = top(gx, 0)
        bg.alpha_composite(frame(wr, (gx + 1) % 4, 16), (sx, sy + 8 - 40))

    items = []  # (並べ替えの鍵, 描く関数)

    def put_machine(mid, gx, gy, w, h, flip=False, k=0):
        im = load(f"m_{mid}.png")
        fw = 16 * (w + h)
        f = frame(im, k, fw)
        if flip:
            f = f.transpose(Image.FLIP_LEFT_RIGHT)
            w, h = h, w
        sx, sy = top(gx, gy)
        left, bottom = sx - 16 * h, sy + 8 * (w + h)
        items.append(((gx + w - 1) + (gy + h - 1), 1, lambda: bg.alpha_composite(f, (left, bottom - f.height))))

    def put_cust(t, gx, gy, k, flip=False):
        im = frame(load(f"cust_{t}.png"), k, 16)
        if flip:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        cx, cy = top(gx + 0.5, gy + 0.5)
        items.append((gx + gy, 2, lambda: bg.alpha_composite(im, (int(cx) - 8, int(cy) + 2 - 24))))

    # 奥の列(正面が左下を向く)
    put_machine("fighter", 1, 0, 1, 1)
    put_machine("shooter", 2, 0, 1, 1, k=1)
    put_machine("crane", 5, 0, 1, 1, k=2)
    put_machine("racing", 6, 0, 2, 1)
    # 左の壁ぞい(反転して右下を向く)
    put_machine("dance", 0, 1, 2, 1, flip=True)
    put_machine("rhythm", 0, 4, 1, 1, flip=True, k=1)
    put_machine("vending", 0, 6, 1, 1, flip=True)
    # 島
    put_machine("medal", 5, 3, 2, 1)
    put_machine("hockey", 1, 5, 2, 1)
    put_machine("photo", 6, 5, 2, 1, flip=True)
    put_machine("puzzle", 7, 2, 1, 1)
    put_machine("plant", 2, 7, 1, 1)
    put_machine("bench", 5, 7, 1, 1)
    put_machine("bigcrane", 1, 3, 2, 1)
    # 客: 遊んでいる(反転した筐体の前は背中向きそのまま、左下向きの筐体の前は背中向きを反転)
    put_cust("gamer", 1, 1, 8, flip=True)          # 格闘の前(gy+1)
    put_cust("student", 2, 1, 9, flip=True)        # シューティングの前
    put_cust("schoolgirl", 1, 4, 8)               # 反転したリズム(0,4)の右(gx+1)
    put_cust("office", 4, 4, 0)
    put_cust("kid", 3, 6, 2)
    put_cust("elder", 4, 2, 5)
    put_cust("schoolgirl", 3, 2, 1)
    put_cust("kid", 5, 4, 8, flip=True)            # メダルの前

    for _, _, fn in sorted(items, key=lambda t: (t[0], t[1])):
        fn()
    # 看板(下端中央が入口の前のマスの中心)
    sg = load("sign.png")
    cx, cy = top(N + 0.6, N - 2.4)
    bg.alpha_composite(sg, (int(cx) - 24, int(cy) - 32))
    bg = bg.resize((W * scale, H * scale), Image.NEAREST)
    bg.save(ROOT / "assets" / "scene_preview.png")


if __name__ == "__main__":
    contact_sheet()
    scene()
    print("ok")
