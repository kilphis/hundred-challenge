"""影スライム `slime`(20x16)とコウモリ `bat`(24x20)の動くコマ。右向き。案A「ちびっこ」。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_mon_slime_bat.py
出力(../assets/sprites/): slime_<動き>.png/.json/.gif, bat_<動き>.png/.json/.gif,
  slime.meta.json, bat.meta.json, _sheet_mon_slime_bat.png
絵は「黒い輪郭 1px」を足す前の素の絵(スライム 18x14 / コウモリ 22x18)を描き、最後に pad=1 の輪郭で 20x16 / 24x20 にする。
接地線: 体(輪郭の内側)のいちばん下の行 = 画像の下から 3 行目(y = H-3)。
"""
import math
from pathlib import Path
from pixlib import Canvas, save_png, save_sheet, save_gif, save_meta, contact_sheet, lint

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "sprites"
OUT.mkdir(parents=True, exist_ok=True)
DARK = (0x16, 0x1b, 0x2f, 255)


# ====================== 影スライム ======================
SW, SH = 18, 14
BASE = 12  # 体の底の行(輪郭の前)。輪郭を足すと下から 3 行目になる


def blob_mask(parts, base):
    """parts = [(cx, cy, rx, ry)] の楕円の和集合を、y<=base で切った真偽表"""
    m = [[False] * SW for _ in range(SH)]
    for y in range(SH):
        if y > base:
            continue
        for x in range(SW):
            for (cx, cy, rx, ry) in parts:
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    m[y][x] = True
    return m


def slime_frame(parts, base=BASE, eyes="open", ex=0, ey=0, extra=None, puddle=False, shade_rows=3, mouth=True):
    c = Canvas(SW, SH)
    m = blob_mask(parts, base)
    ys = [y for y in range(SH) if any(m[y])]
    if not ys:
        return c.outline("0", diag=True, pad=1)
    top, bot = min(ys), max(ys)
    hgt = bot - top + 1
    for y in range(SH):
        for x in range(SW):
            if not m[y][x]:
                continue
            right_empty = (x + 1 >= SW) or not m[y][x + 1]
            below_empty = (y + 1 >= SH) or not m[y + 1][x] or y >= base
            shade = (y > bot - shade_rows) or (right_empty and y >= top + hgt * 0.45)
            if hgt <= 4:
                shade = y == bot
            c.px(x, y, "1" if shade else "t")
    xs = [x for x in range(SW) if any(m[y][x] for y in range(SH))]
    lx, rx_ = min(xs), max(xs)
    # ハイライト(左上のつや)
    if hgt >= 7:
        hx = lx + 3
        c.px(hx, top + 2, "a"); c.px(hx + 1, top + 2, "a"); c.px(hx - 1, top + 3, "a")
    elif hgt >= 4:
        c.px(lx + 3, top, "a"); c.px(lx + 4, top, "a")
    # 目(右向き=体の右寄り)。目の中心は体の高さの 4 割あたり
    if eyes != "none":
        cx = (lx + rx_) / 2 + 2 + ex
        cy = top + hgt * 0.38 + ey
        e1 = int(round(cx - 2)); e2 = int(round(cx + 2)); y0 = int(round(cy))
        if eyes == "open":
            for e in (e1, e2):
                c.rect(e, y0, e + 1, y0 + 2, "q"); c.px(e + 1, y0 + 2, "0")
        elif eyes == "wide":
            for e in (e1, e2):
                c.rect(e, y0 - 1, e + 1, y0 + 2, "q"); c.px(e + 1, y0 + 1, "0")
        elif eyes == "squint":   # > <  怒り・痛み
            for e in (e1, e2):
                c.px(e, y0, "q"); c.px(e + 1, y0 + 1, "0"); c.px(e, y0 + 2, "q")
                c.px(e, y0 + 1, "0")
        elif eyes == "shut":     # 閉じた線
            for e in (e1, e2):
                c.rect(e, y0 + 1, e + 1, y0 + 1, "0")
        elif eyes == "dim":      # 溶けるとき、半分の目
            for e in (e1, e2):
                c.rect(e, y0 + 1, e + 1, y0 + 1, "q")
        if mouth and eyes in ("open", "wide") and hgt >= 8:
            c.px(int(round(cx)), y0 + 4, "0"); c.px(int(round(cx)) + 1, y0 + 4, "0")
            c.px(int(round(cx)) - 1, y0 + 3, "0"); c.px(int(round(cx)) + 2, y0 + 3, "0")
    if extra:
        extra(c)
    return c.outline("0", diag=True, pad=1)


def sl(cx, rx, ry, base=BASE):
    """1 つの丸いスライム。底は base、楕円の中心は底から 0.5ry 上"""
    return [(cx, base - 0.5 * ry, rx, ry)]


def drops(*pts):
    def f(c):
        for (x, y) in pts:
            c.px(x, y, "t")
    return f


SLIME = {
    "idle": (3, True, [
        slime_frame(sl(9, 7.4, 7.4)),
        slime_frame(sl(9, 8.0, 6.6), ex=0, ey=0.6),
    ]),
    "move": (8, True, [
        slime_frame(sl(8.5, 8.3, 5.6), eyes="open", ex=-1),                       # ため(平たい)
        slime_frame(sl(9.5, 6.0, 6.5, BASE - 2), eyes="wide", ex=1),               # とび出し(縦に伸びる)
        slime_frame(sl(10, 6.4, 6.4, BASE - 3), eyes="open", ex=1, ey=-0.3),       # 空中
        slime_frame(sl(9.5, 8.5, 5.4), eyes="open", ex=0),                         # 着地(つぶれる)
    ]),
    "attack": (8, False, [
        slime_frame(sl(7, 6.4, 7.2), eyes="squint", ex=-2, ey=0.5),                # 予備動作(後ろへ縮む)
        slime_frame([(5.8, BASE - 3.6, 5.0, 4.6), (11.6, BASE - 3.8, 4.8, 5.0), (9, BASE - 3.5, 5, 3.4)],
                    base=BASE - 1, eyes="wide", ex=2, ey=-0.5, shade_rows=2),      # 体当たり(前へ伸びる)
        slime_frame(sl(10, 8.0, 5.8), eyes="open", ex=1),                           # もどる
    ]),
    "hurt": (6, False, [
        slime_frame(sl(8, 8.2, 5.8), eyes="squint", ex=-1, extra=drops((1, 4), (2, 6))),
        slime_frame(sl(8.5, 8.8, 4.8), eyes="squint", ex=-1, ey=0.5, extra=drops((0, 5), (1, 3), (16, 6))),
    ]),
    "die": (5, False, [
        slime_frame(sl(9, 8.6, 4.6), eyes="shut", ex=0, ey=0.4),
        slime_frame(sl(9, 8.8, 3.4), eyes="dim", ey=0.2, mouth=False),
        slime_frame([(9, BASE - 0.4, 8.8, 1.9), (8, BASE - 2.1, 4.2, 2.0)], eyes="dim", ey=0.1, shade_rows=1, mouth=False,
                    extra=drops((3, BASE - 3))),
        slime_frame([(9, BASE - 0.1, 8.5, 1.4), (13, BASE - 0.2, 2.6, 1.5)], eyes="none", shade_rows=1,
                    extra=lambda c: (c.px(8, 7, "q"), c.px(11, 8, "q"), c.px(5, 6, "t"), c.px(6, 11, "a"), c.px(12, 11, "a"))),
    ]),
}


# ====================== コウモリ ======================
BW, BH = 22, 18
HCX = 10.5  # 頭の中心 x(左右の鏡の中心)


def wing(c, tips, root=(13, 9), bottom=(13, 12)):
    """右の翼を描き、鏡に映して左の翼も描く。膜は紫 t、骨は紺 1。"""
    w = Canvas(BW, BH)
    pts = [root]
    for i, t in enumerate(tips):
        if i > 0:
            a, b = tips[i - 1], t
            mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            dx, dy = root[0] - mx, root[1] - my
            d = math.hypot(dx, dy) or 1
            pts.append((mx + dx / d * 2.2, my + dy / d * 2.2))   # 切れ込み
        pts.append(t)
    pts.append(bottom)
    w.poly(pts, "t")
    for t in tips:
        w.line(root[0], root[1], t[0], t[1], "1")
    c.blit(w, 0, 0)
    c.blit(w.flip(), 0, 0)


WINGS = {
    "up":    [(15, 1), (19, 1), (21, 5)],
    "mid":   [(18, 4), (21, 7), (20, 11)],
    "down":  [(19, 9), (20, 13), (17, 16)],
    "swept": [(17, 0), (19, 2), (20, 5)],
    "flat":  [(18, 9), (21, 11), (19, 13)],
    "limp":  [(16, 6), (18, 9), (16, 12)],
}


def bat_fly(wings="mid", dx=0, dy=0, eyes="open", fang=True, claw=False, hy=7):
    c = Canvas(BW, BH)
    wing(c, WINGS[wings])
    # 体
    c.ellipse(HCX, hy + 4.2, 2.6, 2.2, "1")
    c.px(9, hy + 6, "1"); c.px(12, hy + 6, "1")
    # 耳
    e = Canvas(BW, BH)
    e.poly([(7.2, hy - 6), (10.6, hy - 3.2), (7.2, hy - 1.0)], "2")
    e.poly([(8, hy - 5), (9.6, hy - 3.2), (8, hy - 2)], "r")
    c.blit(e, 0, 0); c.blit(e.flip(), 0, 0)
    # 頭(大きい)
    c.ellipse(HCX, hy, 4.4, 3.8, "2")
    for x in range(BW):                    # 頭の下側に影 1 段
        if c.get(x, hy + 3) == "2": c.px(x, hy + 3, "1")
    c.px(8, hy - 2, "t"); c.px(9, hy - 3, "t")   # つや(紫)
    # 目(少し右寄り)
    ex = 0
    if eyes == "open":
        for x0 in (8, 12):
            c.rect(x0 + 1, hy - 1, x0 + 2, hy + 1, "n"); c.px(x0 + 1, hy - 1, "o"); c.px(x0 + 2, hy + 1, "m")
    elif eyes == "x":
        for x0 in (8, 12):
            for (a, b) in ((0, -1), (2, -1), (1, 0), (0, 1), (2, 1)):
                c.px(x0 + a, hy + b, "n")
    elif eyes == "hurt":
        for x0 in (8, 12):
            c.px(x0, hy - 1, "n"); c.px(x0 + 1, hy, "n"); c.px(x0, hy + 1, "n")
    if fang:
        c.px(10, hy + 2, "b"); c.px(12, hy + 2, "b"); c.px(11, hy + 2, "0")
    if claw:  # 前へ伸ばした足の爪
        c.rect(15, hy + 5, 17, hy + 5, "1"); c.px(18, hy + 5, "b"); c.px(18, hy + 6, "b")
        c.rect(14, hy + 6, 15, hy + 6, "1")
    out = Canvas(BW, BH)
    out.blit(c, dx, dy)
    return out.outline("0", diag=True, pad=1)


def bat_hang(sway=0, eyes="open", ear=0):
    """さかさにぶら下がり、翼でからだをくるんだ姿(頭が下)"""
    c = Canvas(BW, BH)
    # 足の爪(上の端、ここでぶら下がる)
    c.px(9 + sway, 0, "8"); c.px(13 + sway, 0, "8")
    c.rect(9 + sway, 1, 9 + sway, 1, "1"); c.rect(13 + sway, 1, 13 + sway, 1, "1")
    # 翼のマント(紫)
    cl = Canvas(BW, BH)
    cl.ellipse(HCX, 7, 5.2, 5.6, "t")
    cl.rect(5, 2, 16, 3, "t")
    for y in range(2, 13):
        cl.px(HCX + 0.5, y, "1") if False else None
    cl.line(8, 3, 8, 11, "1"); cl.line(13, 3, 13, 11, "1")    # 骨の筋
    cl.line(HCX - 0.5, 4, HCX - 0.5, 12, "2")
    cl.px(5, 9, "2"); cl.px(16, 9, "2")
    c.blit(cl, sway, 0)
    # 頭(下)
    c.ellipse(HCX, 13, 3.9, 3.3, "2")
    c.px(8, 11, "t"); c.px(9, 10, "t")
    # 耳(下向き)
    for sgn in (-1, 1):
        ex0 = HCX + sgn * 3.0
        c.poly([(ex0 - sgn * 0.8, 14.5), (ex0 + sgn * 1.4, 14.5), (ex0 + sgn * 1.0, 16.8 + ear)], "2")
        c.px(round(ex0 + sgn * 0.3 - 0.0), 15, "r")
    if eyes == "open":
        for x0 in (8, 12):
            c.rect(x0 + 1, 12, x0 + 2, 13, "n"); c.px(x0 + 1, 12, "o")
    else:
        for x0 in (8, 12):
            c.rect(x0 + 1, 13, x0 + 2, 13, "0")
    c.px(10, 15, "b"); c.px(12, 15, "b")
    return c.outline("0", diag=True, pad=1)


BAT = {
    "idle": (3, True, [bat_hang(0, "open"), bat_hang(1, "shut", ear=0)]),
    "move": (10, True, [
        bat_fly("up", dy=1), bat_fly("mid", dy=0), bat_fly("down", dy=-1), bat_fly("mid", dy=0),
    ]),
    "attack": (8, False, [
        bat_fly("up", dx=-2, dy=-1, eyes="open"),                       # 予備動作(翼を上げて身を引く)
        bat_fly("swept", dx=3, dy=2, claw=True),                         # 急降下してかすめる
        bat_fly("mid", dx=1, dy=0),                                      # もどる
    ]),
    "hurt": (6, False, [
        bat_fly("limp", dx=-1, dy=1, eyes="hurt", fang=False),
        bat_fly("up", dx=-2, dy=2, eyes="hurt", fang=False),
    ]),
    "die": (5, False, [
        bat_fly("up", dx=-1, dy=1, eyes="x", fang=False),
        bat_fly("limp", dx=0, dy=3, eyes="x", fang=False),
        bat_fly("up", dx=0, dy=2, eyes="x", fang=False),
        bat_fly("flat", dx=0, dy=3, eyes="x", fang=False),
    ]),
}


# ====================== 書き出し ======================
def write(name, table):
    items = []
    for act, (fps, loop, frames) in table.items():
        base = f"{name}_{act}"
        save_sheet(frames, str(OUT / f"{base}.png"))
        save_meta(str(OUT / f"{base}.json"), frame_w=frames[0].w, frame_h=frames[0].h,
                  frames=len(frames), fps=fps, loop=loop)
        save_gif(frames, str(OUT / f"{base}.gif"), fps=fps, scale=6, bg=DARK)
        for i, f in enumerate(frames):
            items.append((f"{base}{i}", f))
    return items


items = write("slime", SLIME) + write("bat", BAT)

save_meta(str(OUT / "slime.meta.json"), w=20, h=16, foot_y=3, body_r=7,
          hit_frame={"attack": 2},
          tint="体=紫 t(影は紺 1、つやは青 a)・輪郭 0・目=淡い黄 q(瞳は 0)。右向き。hit_frame は 1 始まりのコマ番号")
save_meta(str(OUT / "bat.meta.json"), w=24, h=20, foot_y=3, body_r=6, flying=True, fly_height=12,
          hit_frame={"attack": 2},
          tint="頭=紺 2・体と骨=紺 1・翼の膜=紫 t・耳の内側=桃 r・目=赤 n(ハイライト o)・牙=白 b。右向き(目が少し右寄り)。"
               "idle はさかさにぶら下がる。体の中心は画像の中ほど(y≈10)。hit_frame は 1 始まり")

contact_sheet(items, str(OUT / "_sheet_mon_slime_bat.png"), scale=4, cols=8, bg=DARK)

# ---- 検査
problems = lint(items)
for n, f in items:
    exp = (20, 16) if n.startswith("slime") else (24, 20)
    if (f.w, f.h) != exp:
        problems.append(f"[大きさ] {n}: {f.w}x{f.h}")
    ys = [y for y in range(f.h) for x in range(f.w) if f.a[y, x, 3]]
    if ys and max(ys) > f.h - 2:
        problems.append(f"[はみ出し] {n}: 最下行 {max(ys)}")
print("検査:", problems or "問題なし", "/ コマ数", len(items))
