"""トロル(5 晩目のボス)。56x64、右向き。案A「ちびっこ」。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_mon_troll.py
出力(../assets/sprites/): troll_{idle,move,attack,hurt,die}.png/.json/.gif、troll.meta.json、_sheet_mon_troll.png
      メモ ../assets/notes/mon_troll.md は別に手で書く(このスクリプトは触らない)。
色は palette_world の文字だけ。接地線 = 画像の下から 3 マス上(y=60)。
attack の json には durations(ms の配列。予備動作 3 コマで約 1.2 秒)も入れる。fps は読めない側の代わり。
"""
import math
from pathlib import Path
from pixlib import Canvas, save_png, save_sheet, save_gif, save_meta, contact_sheet, lint

HERE = Path(__file__).resolve().parent
ASSET = HERE.parent / "assets" / "sprites"
ASSET.mkdir(parents=True, exist_ok=True)
W, H = 56, 64
LIGHT = (0.45, -0.9)   # 光は右上から(焚き火の層は別。絵は暗いまま)


def hsh(x, y):
    return ((x * 73856093) ^ (y * 19349663)) % 97 / 97.0


def shade_ell(c, cx, cy, rx, ry, hi, base, sh, moss=0.0, ph=0.0):
    """影つきの楕円。moss>0 で上側に苔(j 地に i と k)"""
    for y in range(int(cy - ry - 2), int(cy + ry + 3)):
        for x in range(int(cx - rx - 2), int(cx + rx + 3)):
            u, v = (x - cx) / (rx + 0.5), (y - cy) / (ry + 0.5)
            if u * u + v * v > 1:
                continue
            lit = u * LIGHT[0] + v * LIGHT[1]
            col = hi if lit > 0.5 else (sh if lit < -0.7 else base)
            if moss:
                edge = -moss + 0.22 * math.sin(x * 1.25 + ph) + 0.12 * math.sin(x * 2.9 + ph * 2)
                if v < edge:
                    col = "k" if (lit > 0.45 and hsh(x, y) < 0.5) else ("i" if lit < -0.25 or hsh(x, y) < 0.15 else "j")
            c.px(x, y, col)


def tube(c, p0, p1, r0, r1, cols, t_from=0.0):
    """太さが r0→r1 に変わる棒。cols=(明,中,暗)。t_from 以降だけ描く(先端を明るくする用)"""
    x0, y0 = p0; x1, y1 = p1
    dx, dy = x1 - x0, y1 - y0
    L2 = dx * dx + dy * dy or 1
    r = max(r0, r1) + 1
    for y in range(int(min(y0, y1) - r) - 1, int(max(y0, y1) + r) + 2):
        for x in range(int(min(x0, x1) - r) - 1, int(max(x0, x1) + r) + 2):
            t = ((x - x0) * dx + (y - y0) * dy) / L2
            t = 0 if t < 0 else (1 if t > 1 else t)
            if t < t_from:
                continue
            qx, qy = x0 + dx * t, y0 + dy * t
            rr = r0 + (r1 - r0) * t
            ox, oy = x - qx, y - qy
            d = math.hypot(ox, oy)
            if d > rr + 0.2:
                continue
            k = (ox * LIGHT[0] + oy * LIGHT[1]) / max(rr, 1) / 0.99
            c.px(x, y, cols[0] if k > 0.45 else (cols[2] if k < -0.55 else cols[1]))


def part(fn, ol="1"):
    """部品を描く。戻り値 = (本体, 輪郭だけの絵)。輪郭は、すでに絵がある所の上にしか置かない(外周は最後の黒 0 だけ)"""
    c = Canvas(W, H)
    fn(c)
    ring = c.copy().outline(ol, diag=False)
    ring.a[c.a[:, :, 3] > 0] = 0
    return c, ring


def put(dst, pr):
    body, ring = pr
    m = (ring.a[:, :, 3] > 0) & (dst.a[:, :, 3] > 0)
    dst.a[m] = ring.a[m]
    dst.blit(body, 0, 0)


# ---------------- 部品 ----------------
def leg_part(cx, mode, back):
    """cx: 脚の中心x。mode: stand / lift / kneel"""
    base, hi, sh = ("3", "3", "1") if back else ("3", "5", "1")
    def f(c):
        if mode == "stand":
            top, bot = 48, 59
        elif mode == "lift":
            top, bot = 48, 56
        else:
            top, bot = 48, 59
        c.rect(cx - 4, top, cx + 4, bot, base)
        c.rect(cx + 3, top, cx + 4, bot - 2, hi)
        c.rect(cx - 4, top, cx - 3, bot, sh)
        c.rect(cx + 4, bot - 1, cx + 7, bot, base)       # 足先(右へ出る)
        c.rect(cx + 6, bot - 1, cx + 7, bot - 1, hi)
        c.px(cx + 5, bot, sh); c.px(cx + 7, bot, sh)
    return part(f)


def kneel_part(cx):
    def f(c):
        shade_ell(c, cx - 4, 56, 12, 3, "5", "3", "1")
        shade_ell(c, cx + 8, 55, 4, 4, "5", "3", "1")      # ひざ
        c.rect(cx - 17, 54, cx - 13, 58, "3"); c.rect(cx - 17, 58, cx - 13, 58, "1")  # 足の裏
    return part(f)


def torso_part(T, ph=0.0):
    cx, cy, rx, ry = T
    def f(c):
        shade_ell(c, cx, cy, rx, ry, "5", "3", "1", moss=0.32, ph=ph)
        # 腹(h)
        bx, by = cx + rx * 0.42, cy + ry * 0.28
        shade_ell(c, bx, by, rx * 0.46, ry * 0.5, "h", "g", "f")
        shade_ell(c, bx + 1, by + 2, rx * 0.34, ry * 0.3, "g", "g", "g") if False else None
        # 背中の岩のこぶと草
        rxl, ryl = cx - rx * 0.55, cy - ry * 0.78
        shade_ell(c, rxl, ryl, 4, 3, "5", "3", "1")
        shade_ell(c, cx - rx * 0.98 + 3, cy - ry * 0.28, 2.5, 3, "5", "3", "1")
        for i, (dx_, dy_, col) in enumerate(((-1, -3, "k"), (0, -4, "l"), (1, -3, "j"), (2, -2, "k"), (-2, -2, "j"))):
            c.px(rxl + dx_ + 1, ryl + dy_ - 1, col)
            if i in (1, 2): c.px(rxl + dx_ + 1, ryl + dy_, "j")
        # 弱点: 背中の明るい黄色の苔の斑点 3 つ
        for dy_ in (-5, 2, 8):
            dd = dy_ / ry
            ex = cx - rx * math.sqrt(max(0.0, 1 - dd * dd))
            sx, sy = int(round(ex)) + 1, int(round(cy + dy_))
            c.rect(sx, sy, sx + 1, sy + 1, "p")
            c.px(sx, sy, "q")
    return part(f)


def head_part(hc, eyes="open", mouth="closed", ph=0.0):
    hx, hy = hc
    def f(c):
        shade_ell(c, hx - 8, hy - 2, 2, 3, "5", "3", "1")                       # 耳
        c.px(hx - 11, hy - 4, "3"); c.px(hx - 10, hy - 5, "3")
        shade_ell(c, hx, hy, 10, 8, "5", "3", "1", moss=0.42, ph=ph)           # 頭+苔の帽子
        shade_ell(c, hx + 10, hy + 2, 2, 2, "5", "5", "3")                      # 鼻
        c.px(hx + 11, hy + 3, "1")
        c.rect(hx + 2, hy - 2, hx + 9, hy - 2, "0")                             # まゆ
        if eyes == "open":
            c.rect(hx + 3, hy - 1, hx + 4, hy, "n"); c.px(hx + 3, hy - 1, "o")
            c.rect(hx + 7, hy - 1, hx + 8, hy, "n"); c.px(hx + 7, hy - 1, "o")
        elif eyes == "blink":
            c.rect(hx + 3, hy, hx + 4, hy, "0"); c.rect(hx + 7, hy, hx + 8, hy, "0")
        elif eyes == "hurt":
            for q in ((0, 0), (1, 1), (0, 2)):
                c.px(hx + 3 + q[0], hy - 1 + q[1], "0"); c.px(hx + 8 - q[0], hy - 1 + q[1], "0")
        elif eyes == "ko":
            for q in ((0, 0), (2, 0), (1, 1), (0, 2), (2, 2)):
                c.px(hx + 2 + q[0], hy - 1 + q[1], "0"); c.px(hx + 7 + q[0], hy - 1 + q[1], "0")
        if mouth == "closed":
            c.rect(hx + 3, hy + 4, hx + 9, hy + 4, "0")
            for x in (hx + 4, hx + 8):
                c.px(x, hy + 3, "b"); c.px(x, hy + 2, "b")
        else:
            c.rect(hx + 3, hy + 3, hx + 9, hy + 6, "0")
            c.rect(hx + 5, hy + 6, hx + 7, hy + 6, "m"); c.px(hx + 6, hy + 5, "n")
            for x in (hx + 3, hx + 9):
                c.px(x, hy + 3, "b"); c.px(x, hy + 4, "b")
            for x in (hx + 4, hx + 8):
                c.px(x, hy + 6, "b")
    return part(f)


def arm_part(sh, hand, near=True):
    def f(c):
        cols = ("5", "3", "1") if near else ("3", "3", "1")
        tube(c, sh, hand, 4.2, 3.4, cols)
        # 肩の苔
        c.px(sh[0], sh[1] - 4, "j"); c.px(sh[0] - 1, sh[1] - 3, "j"); c.px(sh[0], sh[1] - 3, "k"); c.px(sh[0] + 1, sh[1] - 3, "j")
        c.px(sh[0] - 2, sh[1] - 2, "i")
    return part(f)


def fist_part(hand, near=True):
    def f(c):
        shade_ell(c, hand[0], hand[1], 3, 3, "5" if near else "3", "3" if near else "1", "1")
    return part(f)


def club_part(hand, tip, r1=4.6):
    """棍棒。持ち手(細い)から先(太い)へ。先端は一段明るく(g f e)。"""
    def f(c):
        hx, hy = hand; tx, ty = tip
        kx, ky = hx - (tx - hx) * 0.18, hy - (ty - hy) * 0.18
        tube(c, (kx, ky), (tx, ty), 1.8, r1, ("f", "e", "d"))
        tube(c, (kx, ky), (tx, ty), 1.8, r1, ("g", "f", "e"), t_from=0.78)   # 先を明るく
        # くぎ(こぶ)
        ux, uy = tx - kx, ty - ky
        for t, side in ((0.62, 1), (0.74, -1), (0.88, 1)):
            px_, py_ = kx + ux * t, ky + uy * t
            n = math.hypot(ux, uy) or 1
            c.px(px_ - uy / n * side * (1.8 + 2.6 * t), py_ + ux / n * side * (1.8 + 2.6 * t), "c")
    return part(f, "c")


# ---------------- 1 コマ ----------------
T0 = (22, 39, 14, 14)
H0 = (34, 22)
REST = dict(hand=(37, 40), tip=(47, 54))


def frame(P):
    T = P.get("T", T0); hc = P.get("H", H0)
    cx = T[0]
    hand = P.get("hand", REST["hand"]); tip = P.get("tip", REST["tip"])
    c = Canvas(W, H)
    legs = P.get("legs", "stand")
    if legs == "kneel":
        put(c, kneel_part(cx))
    else:
        put(c, leg_part(cx - 6, "lift" if legs == "L" else "stand", True))
        put(c, leg_part(cx + 6, "lift" if legs == "R" else "stand", False))
    if P.get("club_behind"):
        put(c, club_part(hand, tip, P.get("r1", 4.6)))
    put(c, torso_part(T, P.get("ph", 0.0)))
    sh_near = (cx + 8, T[1] - 7); sh_far = (cx + 5, T[1] - 6)
    hand2 = P.get("hand2")
    if not P.get("club_behind"):
        if hand2 is None:
            put(c, arm_part(sh_far, P.get("fhand", (cx + 14, T[1] + 8)), near=False))
            put(c, fist_part(P.get("fhand", (cx + 14, T[1] + 8)), near=False))
    put(c, head_part(hc, P.get("eyes", "open"), P.get("mouth", "closed"), P.get("ph", 0.0)))
    if not P.get("club_behind"):
        put(c, arm_part(sh_near, hand))
        put(c, club_part(hand, tip, P.get("r1", 4.6)))
        if hand2 is not None:
            put(c, arm_part(sh_far, hand2, near=False))
            put(c, fist_part(hand2, near=False))
        put(c, fist_part(hand))
    return c


def finish(c, dust=()):
    c = c.outline("0", diag=True)
    for x, y, col in dust:
        if c.get(x, y) == ".":
            c.px(x, y, col)
    return c


def lerp(a, b, t):
    return a + (b - a) * t


def lying(t):
    """t=0.55(前のめりに倒れかけ)〜1(うつぶせ)。棍棒は手から落ちて顔の前の地面。"""
    cy = lerp(45, 50, t); ry = lerp(12, 8, t); rx = lerp(14, 15, t)
    hy = lerp(36, 50, t); hxx = lerp(38, 42, t)
    c = Canvas(W, H)
    put(c, club_part((30, 56), (48, 54), 4.0))
    # 足(後ろに出る)
    def legs_(cc):
        cc.rect(2, 52, 9, 58, "1"); cc.rect(2, 52, 4, 58, "3"); cc.rect(5, 58, 8, 58, "1")
    put(c, part(legs_))
    T = (22, int(cy), int(rx), int(ry))
    put(c, torso_part(T, 1.0))
    put(c, head_part((int(hxx), int(hy)), "ko", "open", 1.0))
    def arm_(cc):
        tube(cc, (T[0] + 12, T[1] + 1), (int(hxx) + 7, int(hy) + 6), 4, 3.4, ("5", "3", "1"))
        shade_ell(cc, int(hxx) + 7, int(hy) + 6, 3, 3, "5", "3", "1")
    put(c, part(arm_))
    for x in (11, 17, 23):
        u = (x - T[0]) / (T[2] + 0.5)
        if abs(u) < 1:
            ty = int(round(T[1] - T[3] * math.sqrt(1 - u * u))) + 1
            c.rect(x, ty, x + 1, ty + 1, "p"); c.px(x, ty, "q")
    return c


# ---------------- 動きの表 ----------------
IDLE = [dict(),
        dict(T=(22, 40, 14, 14), H=(34, 23), hand=(37, 41), fhand=(36, 49), eyes="blink")]
# 呼吸: 体と頭が 1px 沈む
MOVE = [dict(legs="L", T=(22, 40, 14, 14), H=(34, 23), hand=(37, 41), tip=(48, 54), fhand=(34, 49)),
        dict(T=(22, 39, 14, 14), H=(34, 22), hand=(37, 40), tip=(47, 54), fhand=(37, 47)),
        dict(legs="R", T=(22, 40, 14, 14), H=(34, 23), hand=(36, 42), tip=(46, 54), fhand=(40, 48)),
        dict(T=(22, 39, 14, 14), H=(34, 22), hand=(37, 40), tip=(47, 54), fhand=(37, 47))]
ATTACK = [
    dict(T=(21, 39, 14, 14), H=(33, 22), hand=(35, 33), tip=(44, 16), hand2=(37, 36), mouth="open"),
    dict(T=(20, 39, 14, 14), H=(31, 21), hand=(30, 27), tip=(30, 8), hand2=(30, 31), mouth="open"),
    dict(T=(19, 39, 14, 14), H=(30, 20), hand=(26, 22), tip=(14, 6), hand2=(24, 26), mouth="open", ph=0.5),
    dict(T=(25, 40, 14, 14), H=(38, 26), hand=(41, 41), tip=(48, 55), hand2=(39, 44), mouth="open", eyes="open"),
    dict(T=(24, 40, 14, 14), H=(37, 25), hand=(40, 41), tip=(47, 54), hand2=(38, 44)),
    dict(T=(23, 39, 14, 14), H=(35, 23), hand=(38, 40), tip=(47, 54), fhand=(37, 47)),
]
DUST = [(42, 59, "8"), (43, 58, "5"), (44, 60, "8"), (53, 59, "8"), (52, 58, "5"), (52, 60, "5"),
        (41, 60, "5"), (54, 57, "8"), (40, 58, "8"), (45, 59, "5"), (51, 57, "5")]
HURT = [dict(T=(19, 40, 14, 14), H=(30, 24), hand=(34, 40), tip=(45, 54), fhand=(33, 47), eyes="hurt", mouth="open"),
        dict(T=(18, 41, 14, 14), H=(28, 26), hand=(33, 41), tip=(44, 54), fhand=(32, 48), eyes="hurt", mouth="open")]
DIE = [dict(T=(19, 40, 14, 14), H=(31, 25), hand=(34, 41), tip=(45, 54), fhand=(33, 47), eyes="hurt", mouth="open"),
       dict(legs="kneel", T=(20, 44, 14, 11), H=(31, 30), hand=(34, 47), tip=(45, 54), fhand=(34, 52), eyes="hurt", mouth="open"),
       dict(legs="kneel", T=(22, 46, 14, 10), H=(36, 36), hand=(40, 50), tip=(47, 54), fhand=(36, 53), eyes="ko", mouth="open", r1=4.2)]

ANIMS = {
    "idle": (2, True, [frame(p) for p in IDLE], None),
    "move": (6, True, [frame(p) for p in MOVE], None),
    "attack": (3, False, None, [400, 400, 400, 140, 220, 320]),
    "hurt": (6, False, [frame(p) for p in HURT], None),
    "die": (4, False, None, None),
}


def main():
    items = []
    atk = [finish(frame(p), DUST if i == 3 else ()) for i, p in enumerate(ATTACK)]
    die = [finish(frame(p)) for p in DIE] + [finish(lying(0.6)), finish(lying(1.0))]
    seqs = {}
    for name, (fps, loop, frs, dur) in ANIMS.items():
        if name == "attack":
            frs = atk
        elif name == "die":
            frs = die
        else:
            frs = [finish(f) for f in frs]
        seqs[name] = frs
        base = f"troll_{name}"
        save_sheet(frs, str(ASSET / f"{base}.png"))
        kw = dict(frame_w=W, frame_h=H, frames=len(frs), fps=fps, loop=loop)
        if dur:
            kw["durations_ms"] = dur
        save_meta(str(ASSET / f"{base}.json"), **kw)
        save_gif(frs, str(ASSET / f"{base}.gif"), fps=fps)
        for i, f in enumerate(frs):
            items.append((f"{name}{i + 1}", f))
    save_meta(str(ASSET / "troll.meta.json"), w=W, h=H, foot_y=3, body_r=16,
              hit_frame={"attack": 4}, club_tip={"x": 48, "y": 60},
              weak_spot="背中(左側)の黄色 p の苔の斑点 3 つ。絵の左端付近 x 7〜10・y 31〜47",
              tint="肌=灰 3/5/1、苔=緑 i/j/k、腹=h/g、目=赤 n(o)、牙=白 b、棍棒=茶 d/e/f(先は g f e の明るい段)、弱点=黄 p/q")
    problems = lint(items)
    print("検査:", problems or "問題なし", "/ コマ数", len(items))
    cs = [(n, c) for n, c in items]
    contact_sheet(cs, str(ASSET / "_sheet_mon_troll.png"), scale=3, cols=6)
    # 端に絵が触れていないか
    for n, c in items:
        a = c.a[:, :, 3] > 0
        if a[0].any() or a[-1].any() or a[:, 0].any() or a[:, -1].any():
            print("縁に触れている:", n)
        ys = a.any(axis=1).nonzero()[0]; xs = a.any(axis=0).nonzero()[0]
        print(f"{n:8s} bbox x{xs.min()}-{xs.max()} y{ys.min()}-{ys.max()} 色{len(c.colors())}")


if __name__ == "__main__":
    main()
