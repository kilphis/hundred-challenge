"""盾ゴブリン goblin(24x28)と水の精 spirit(24x32)の動くコマ。右向き。案A ちびっこ。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_mon_goblin_spirit.py
出力: ../assets/sprites/{goblin,spirit}_<動き>.png/.json/.gif、{goblin,spirit}.meta.json、
      _sheet_mon_goblin_spirit.png(拡大の一覧。暗い背景 #161b2f の上)、../assets/notes/mon_goblin_spirit.md
絵は内側のキャンバスに描き、黒い輪郭 `0` を 1px で外側に足す(pad=1)。
ゴブリン: 内側 22x26(足の裏は内側 y=24 → 完成の下から 3 マス上)。精: 内側 22x30。
"""
import math
from pathlib import Path
from pixlib import Canvas, save_png, save_sheet, save_gif, save_meta, contact_sheet, lint

HERE = Path(__file__).resolve().parent
ASSET = HERE.parent / "assets" / "sprites"
NOTES = HERE.parent / "assets" / "notes"
ASSET.mkdir(parents=True, exist_ok=True); NOTES.mkdir(parents=True, exist_ok=True)
DARK = (0x16, 0x1b, 0x2f, 255)


# =====================================================================
# 盾ゴブリン(描く座標は足の裏 y=23。合成のとき +1 下げて内側 y=24 にする)
# =====================================================================
GW, GH = 22, 26


def g_head(p):
    c = Canvas(GW, GH)
    c.ellipse(8, 8, 5, 5, "j")
    for y in range(GH):
        for x in range(GW):
            if c.get(x, y) == "j":
                if y <= 4: c.px(x, y, "k")
                elif y >= 12: c.px(x, y, "i")
    # とがった耳(後ろ上へ)
    c.poly([(4, 5), (-0.5, 1), (0.5, 4), (4, 8)], "j")
    c.px(1, 2, "k"); c.px(2, 4, "k"); c.px(2, 3, "k")
    # 鼻
    c.rect(13, 9, 15, 10, "j"); c.px(15, 9, "k"); c.px(14, 11, "i")
    k = p.get("eyes", "open")
    if k == "open":
        c.rect(10, 6, 11, 7, "q"); c.px(11, 6, "0"); c.px(11, 7, "0")
        for q in ((9, 5), (10, 5), (11, 5), (12, 6)): c.px(q[0], q[1], "0")   # ずる賢い眉
    elif k == "blink":
        c.rect(10, 7, 11, 7, "0")
        for q in ((9, 5), (10, 5), (11, 5), (12, 6)): c.px(q[0], q[1], "0")
    elif k == "hurt":
        for q in ((10, 6), (11, 7), (10, 8)): c.px(q[0], q[1], "0")
    elif k == "ko":
        for q in ((10, 6), (12, 6), (11, 7), (10, 8), (12, 8)): c.px(q[0], q[1], "0")
    if p.get("mouth", "grin") == "grin":
        c.rect(9, 11, 12, 11, "0"); c.px(13, 10, "0"); c.px(11, 12, "b")
    else:
        c.rect(10, 11, 12, 12, "0"); c.px(11, 12, "n")
    return c


def g_torso(p):
    c = Canvas(GW, GH)
    c.rect(4, 14, 9, 20, "d"); c.rect(4, 14, 9, 14, "e"); c.rect(4, 18, 9, 18, "c")
    c.rect(3, 15, 3, 18, "i")                      # 後ろの腕
    c.rect(4, 19, 9, 20, "c"); c.rect(4, 20, 9, 20, "d")
    return c


def g_legs(p):
    c = Canvas(GW, GH)
    L = p.get("legs", "stand")
    def leg(x, lift, front):
        top = 20
        if lift:
            c.rect(x, top, x + 1, 21, "j"); c.rect(x - 1, 22, x + 1, 22, "i")
        else:
            c.rect(x, top, x + 1, 22, "j"); c.px(x, 21, "i")
            c.rect(x - 1, 23, x + (2 if front else 1), 23, "i")
    leg(5, L == "L", False); leg(8, L == "R", True)
    return c


def g_shield(p):
    c = Canvas(GW, GH)
    c.rect(10, 13, 17, 22, "e")
    c.rect(11, 14, 11, 21, "f"); c.rect(13, 14, 13, 21, "d"); c.rect(16, 14, 16, 21, "d")
    c.rect(10, 16, 17, 16, "3"); c.rect(10, 20, 17, 20, "3")
    c.rect(10, 13, 17, 22, "3", fill=False)
    c.rect(11, 13, 16, 13, "5")
    c.rect(13, 17, 14, 18, "5"); c.px(13, 18, "3"); c.px(14, 18, "3"); c.px(13, 17, "b")
    for x, y in ((10, 13), (17, 13), (10, 22), (17, 22)): c.px(x, y, ".")
    return c


def g_stick(p):
    c = Canvas(GW, GH)
    m = p.get("stick", "up")
    def knob(cx, cy):
        c.rect(cx - 1, cy - 1, cx + 1, cy + 1, "e"); c.rect(cx - 1, cy - 1, cx, cy - 1, "f"); c.rect(cx - 1, cy + 1, cx + 1, cy + 1, "d")
    if m == "up":
        c.rect(17, 7, 17, 12, "e"); knob(17, 5); c.px(18, 7, "d")
    elif m == "back":
        c.line(12, 12, 8, 3, "e"); knob(8, 1)
    elif m == "fwd":
        c.line(12, 12, 17, 7, "e"); knob(18, 6)
    elif m == "thrust":
        tx = p.get("tx", 19)
        c.rect(12, 12, tx - 2, 12, "e"); c.rect(12, 13, tx - 2, 13, "d"); knob(tx, 12)
    elif m == "none":
        pass
    return c


def g_hand(p):
    c = Canvas(GW, GH)
    m = p.get("stick", "up")
    if m == "up": c.rect(16, 12, 17, 13, "j")
    elif m in ("back", "fwd", "thrust"): c.rect(11, 12, 12, 13, "j"); c.px(12, 12, "k")
    else: c.rect(11, 15, 12, 16, "j")
    return c


def g_frame(p):
    dx, dy = p.get("dx", 0), p.get("dy", 0)
    out = Canvas(GW, GH)
    out.blit(g_legs(p), 0, 1)
    stick = g_stick(p)
    if p.get("stick") == "back":
        out.blit(stick, dx, dy + 1)
    out.blit(g_torso(p), dx, dy + 1)
    out.blit(g_head(p), dx, dy + 1)
    if p.get("stick") != "back":
        out.blit(stick, p.get("sdx", dx), dy + 1)
    out.blit(g_shield(p), dx + p.get("sx", 0), dy + p.get("sy", 0) + 1)
    out.blit(g_hand(p), dx + (p.get("sx", 0) if p.get("stick", "up") == "up" else 0), dy + 1)
    return out.outline("0", diag=True, pad=1)


def g_lying(p):
    """倒れた姿(後ろ=左へ仰向け)。足の裏の線は y=23"""
    out = Canvas(GW, GH)
    st = p.get("shield", "fall")
    if st == "flat":                 # 盾は地面に平たく
        out.ellipse(18, 22, 3, 1, "e"); out.rect(15, 23, 21, 23, "3"); out.rect(16, 21, 20, 21, "5"); out.px(18, 22, "5")
    c = Canvas(GW, GH)
    c.ellipse(5, 20, 4, 3, "j"); c.rect(3, 17, 7, 17, "k")
    c.poly([(2, 18), (-0.5, 13), (0.5, 17), (3, 20)], "j"); c.px(1, 15, "k")      # 耳が上へ
    for q in ((5, 19), (7, 19), (6, 20), (5, 21), (7, 21)): c.px(q[0], q[1], "0")  # ×
    c.px(3, 22, "n")
    c.rect(9, 18, 13, 22, "d"); c.rect(9, 18, 13, 18, "e"); c.rect(11, 18, 11, 22, "c")
    c.rect(14, 19, 17, 20, "j"); c.rect(14, 22, 17, 22, "j"); c.rect(18, 19, 18, 20, "i"); c.rect(18, 22, 18, 22, "i")
    c.rect(9, 16, 11, 17, "j")                                                    # 手
    out.blit(c, 0, 1)
    if st == "fall":                 # 盾が宙で倒れかけ
        sh = Canvas(GW, GH)
        sh.poly([(15, 13), (21, 14), (21, 20), (15, 21)], "e")
        sh.line(15, 13, 21, 14, "5"); sh.line(15, 21, 21, 20, "3"); sh.line(21, 14, 21, 20, "3"); sh.line(15, 13, 15, 21, "3")
        sh.rect(17, 16, 18, 18, "5")
        out.blit(sh, 0, 1)
    # 棒は地面に転がる
    out.rect(2, 25, 10, 25, "e"); out.rect(1, 24, 2, 26, "f"); out.rect(2, 26, 10, 26, "d")
    return out.outline("0", diag=True, pad=1)


GOB = {
    "idle": (3, True, [dict(), dict(dy=1, eyes="open", sx=0), ]),
    "move": (8, True, [dict(legs="L", dy=1), dict(), dict(legs="R", dy=1), dict()]),
    "attack": (8, False, [dict(stick="back", dx=-1, dy=1, eyes="open"),
                          dict(stick="thrust", tx=17, dx=0, sx=0),
                          dict(stick="thrust", tx=20, dx=1, sx=1, sdx=0, mouth="open"),
                          dict(stick="up", dx=0)]),
    "hurt": (6, False, [dict(eyes="hurt", mouth="open", dx=-1, sx=-1, stick="up"),
                        dict(eyes="hurt", mouth="open", dx=-1, dy=1, sx=-1, stick="up")]),
}
GOB_IDLE_BLINK = None


def gob_frames():
    fr = {}
    for act, (fps, loop, poses) in GOB.items():
        fr[act] = (fps, loop, [g_frame(p) for p in poses])
    # idle は 2 コマ(2 コマ目で目を細める)
    fr["idle"][2][1] = g_frame(dict(dy=1, eyes="blink"))
    # die: のけぞり → 盾を放して崩れる → 倒れる → 落ち着く
    die = [g_frame(dict(eyes="ko", mouth="open", dx=-1, sx=1, stick="up")),
           g_frame(dict(eyes="ko", mouth="open", dx=-1, dy=3, sx=4, sy=1, stick="none", legs="L")),
           g_lying(dict(shield="fall")),
           g_lying(dict(shield="flat"))]
    fr["die"] = (6, False, die)
    return fr


# =====================================================================
# 水の精(内側 22x30、尾の先は y=26、水たまりは y=27-28)
# =====================================================================
SW, SH = 22, 30


def s_body(p):
    """雫の体: 上に小さなとがり、丸い胴、下は尾。p: bob, sway(尾の流れ), sq(つぶれ -1〜+1)"""
    c = Canvas(SW, SH)
    sq = p.get("sq", 0)
    sway = p.get("sway", 0)
    cx, cy = 11, 12
    rx, ry = 7.5 + sq * 1.2, 7 - sq * 1.0
    tail_top = cy + ry - 2
    mask = {}
    for y in range(0, SH):
        for x in range(0, SW):
            on = False; ctr = cx
            d = ((x - cx) / (rx + 0.5)) ** 2 + ((y - cy) / (ry + 0.5)) ** 2
            if d <= 1: on = True
            if y < cy - ry + 2 and y >= cy - ry - 3:             # 上のとがり
                t = (y - (cy - ry - 3)) / 4.0
                if abs(x - cx - sway * 0.3) <= 0.6 + t * 2.2: on = True
            if y > tail_top and y <= 26 - p.get("tailcut", 0):    # 尾
                t = (y - tail_top) / (26 - tail_top)
                hw = 5.0 * (1 - t) ** 1.2 + 0.4
                ctr = cx + sway * (t ** 1.4) * 3
                if abs(x - ctr) <= hw: on = True
            if on: mask[(x, y)] = True
    for (x, y) in mask:
        col = "7"
        if (x - cx) + (y - cy) * 0.6 > 3.5: col = "4"
        if y >= 18 and (x - cx - sway * 0.6) > 0: col = "4"
        if y >= 23: col = "4"
        if y >= 25 or ((x, y + 1) not in mask and y > 17): col = "u"
        c.px(x, y, col)
    # つやと芯の光
    for q in ((6, 8), (6, 9), (7, 7), (8, 6), (7, 10)): c.px(q[0], q[1], "b" if q in ((6, 8), (7, 7)) else "v")
    c.px(14, 20, "v"); c.px(cx + int(sway * 0.5), 3, "v")
    return c


def s_face(c, p):
    e = p.get("eyes", "open")
    if e == "open":
        for x in (11, 15):
            c.rect(x, 11, x + 1, 13, "0"); c.px(x, 11, "b")
        for q in ((12, 15), (13, 16), (14, 16), (15, 15)): c.px(q[0], q[1], "0")
    elif e == "blink":
        for x in (11, 15): c.rect(x, 13, x + 1, 13, "0")
        for q in ((12, 15), (13, 16), (14, 16), (15, 15)): c.px(q[0], q[1], "0")
    elif e == "hurt":
        for x in (11, 15):
            for q in ((0, 0), (1, 1), (0, 2)) if x == 11 else ((1, 0), (0, 1), (1, 2)): c.px(x + q[0], 11 + q[1], "0")
        c.rect(13, 16, 14, 17, "0")
    elif e == "joy":
        for x in (11, 15):
            c.px(x, 12, "0"); c.px(x + 1, 11, "0"); c.px(x + 2, 12, "0")
        for q in ((12, 15), (13, 16), (14, 16), (15, 15)): c.px(q[0], q[1], "0")
    elif e == "ko":
        for x in (11, 15):
            for q in ((0, 0), (2, 0), (1, 1), (0, 2), (2, 2)): c.px(x + q[0] - 0, 11 + q[1], "0")


def small_hand(c, x, y):
    t = Canvas(5, 5)
    t.rect(1, 1, 3, 3, "7"); t.px(1, 1, "."); t.px(3, 3, "4"); t.px(2, 3, "4"); t.px(3, 2, "4"); t.px(2, 2, "b")
    t = t.outline("0")
    c.blit(t, x - 2, y - 2)


def s_frame(p, extra=None):
    out = Canvas(SW, SH)
    body = s_body(p)
    dx, dy = p.get("dx", 0), p.get("bob", 0)
    base = Canvas(SW, SH)
    base.blit(body, 0, 0)
    s_face(base, p)
    out.blit(base, dx, dy)
    h = p.get("hands", "down")
    if h == "down":
        small_hand(out, 3 + dx, 16 + dy); small_hand(out, 19 + dx, 17 + dy)
    elif h == "out":
        small_hand(out, 2 + dx, 14 + dy); small_hand(out, 20 + dx, 15 + dy)
    elif h == "up":
        small_hand(out, 2 + dx, 7 + dy); small_hand(out, 20 + dx, 7 + dy)
    elif h == "high":
        small_hand(out, 2 + dx, 4 + dy); small_hand(out, 20 + dx, 4 + dy)
    elif h == "in":
        small_hand(out, 5 + dx, 16 + dy); small_hand(out, 17 + dx, 16 + dy)
    if extra:
        extra(out)
    return out.outline("0", diag=True, pad=1)


def drop(c, x, y, big=False):
    t = Canvas(4, 5)
    t.rect(1, 2, 2, 3, "v"); t.px(1, 1, "v"); t.px(2, 2, "b") if big else t.px(2, 3, "7")
    if big: t.rect(1, 1, 2, 1, "v"); t.rect(0, 2, 3, 3, "v"); t.px(1, 2, "b"); t.px(1, 0, "7") if False else None
    t = t.outline("0")
    c.blit(t, x - 1, y - 1)


def puddle(c, x, y, w):
    t = Canvas(w + 2, 4)
    t.ellipse((w + 1) / 2 - 0.5, 1.5, w / 2, 1, "7"); t.rect(1, 2, w, 2, "4")
    t = t.outline("0")
    c.blit(t, x, y)


def cast_fx(stage):
    def f(c):
        if stage == 1:                      # 手の上に小さな雫が集まる
            drop(c, 4, 2); drop(c, 18, 2); drop(c, 11, 0)
        elif stage == 2:                    # 当たりのコマ: 水が頭の上と前へ弾ける
            drop(c, 11, 1, big=True); drop(c, 4, 1); drop(c, 18, 1); drop(c, 1, 6); drop(c, 21, 6)
            drop(c, 21, 12); drop(c, 20, 18); drop(c, 1, 12)
            for x in (7, 8, 14, 15): c.px(x, 0, "v")
        elif stage == 3:                    # 雫が降る
            drop(c, 2, 4); drop(c, 20, 5); drop(c, 1, 10); drop(c, 21, 11); drop(c, 7, 0); drop(c, 15, 1)
    return f


def die_burst(stage):
    def f(c):
        if stage == 2:
            for (x, y) in ((5, 8), (17, 8), (11, 3), (4, 16), (18, 16), (8, 19), (14, 19)):
                drop(c, x, y, big=(x == 11))
        elif stage == 3:
            for (x, y) in ((4, 14), (18, 13), (8, 21), (14, 22)): drop(c, x, y)
            puddle(c, 5, 25, 11)
    return f


def spirit_frames():
    fr = {}
    sway_i = (0, 1, 0, -1)
    fr["idle"] = (4, True, [s_frame(dict(bob=b, sway=s, sq=q, eyes=e))
                            for b, s, q, e in ((0, 0, 0, "open"), (1, 1, -0.5, "open"), (1, 0, 0.3, "blink"), (0, -1, 0.5, "open"))])
    mv = [dict(dx=0, bob=0, sway=-2, sq=0.3, hands="out"), dict(dx=1, bob=-1, sway=-3, sq=-0.5, hands="out"),
          dict(dx=0, bob=0, sway=-2, sq=0.3, hands="out"), dict(dx=-1, bob=1, sway=-1, sq=0.5, hands="out")]
    fr["move"] = (8, True, [s_frame(p) for p in mv])
    fr["cast"] = (7, False, [s_frame(dict(bob=2, sq=0.8, hands="in", eyes="open")),
                             s_frame(dict(bob=3, sq=-0.4, hands="up", eyes="open", tailcut=3), cast_fx(1)),
                             s_frame(dict(bob=3, sq=-0.8, hands="high", eyes="joy", sway=1, tailcut=3), cast_fx(2)),
                             s_frame(dict(bob=2, sq=0.3, hands="up", eyes="open", sway=-1, tailcut=2), cast_fx(3))])
    fr["hurt"] = (6, False, [s_frame(dict(dx=-1, sq=1, eyes="hurt", hands="out", sway=2, bob=1)),
                             s_frame(dict(dx=-2, sq=0.5, eyes="hurt", hands="out", sway=1, bob=2))])
    d0 = s_frame(dict(dx=-1, sq=1, eyes="ko", hands="out", sway=2, bob=1))
    d1 = s_frame(dict(dx=0, sq=-1, eyes="ko", hands="out", sway=0, bob=0, tailcut=6))
    d2 = s_frame(dict(sq=-1, eyes="ko", tailcut=20), die_burst(2))  # 体は消え、雫だけ
    d2 = Canvas(SW, SH); die_burst(2)(d2); d2.blit(s_small(), 0, 0); d2 = d2.outline("0", diag=True, pad=1)
    d3 = Canvas(SW, SH); die_burst(3)(d3); d3 = d3.outline("0", diag=True, pad=1)
    fr["die"] = (6, False, [d0, d1, d2, d3])
    return fr


def s_small():
    """弾ける直前に残る小さな水の玉"""
    c = Canvas(SW, SH)
    c.ellipse(11, 13, 3, 3, "7"); c.px(10, 12, "b"); c.px(12, 15, "4"); c.px(11, 15, "4")
    return c


# =====================================================================
# 書き出し
# =====================================================================
def write(name, table):
    items = []
    for act, (fps, loop, frames) in table.items():
        base = f"{name}_{act}"
        save_sheet(frames, str(ASSET / f"{base}.png"))
        save_meta(str(ASSET / f"{base}.json"), frame_w=frames[0].w, frame_h=frames[0].h,
                  frames=len(frames), fps=fps, loop=loop)
        save_gif(frames, str(ASSET / f"{base}.gif"), fps=fps, scale=4, bg=DARK)
        for i, f in enumerate(frames): items.append((f"{base}{i}", f))
    return items


gob = gob_frames()
spi = spirit_frames()
gi = write("goblin", gob)
si = write("spirit", spi)

# シールドの当たり(絵の左上から px。完成 24x28 の座標、待機の位置)
save_meta(str(ASSET / "goblin.meta.json"), w=24, h=28, foot_y=3, body_r=7,
          hit_frame={"attack": 3},
          shield={"x": 11, "y": 15, "w": 8, "h": 10},
          tint="緑の肌 j/k/i・革の服 d/e/c・木の盾 e/f(鉄の縁 3/5)・目 q(明るい黄)",
          note="shield は idle の位置。体の向き(右)に付く。attack の突きで 2 px 前へ出る。die の 3 コマ目以降は盾なし")
save_meta(str(ASSET / "spirit.meta.json"), w=24, h=32, foot_y=3, body_r=7, flying=True,
          hit_frame={"cast": 3},
          tint="水色 7/4/v・青緑 u・白 b・輪郭 0。浮いているので足元の影はゲーム側で地面に落とす",
          note="尾の先は下から 6 マス上(浮いている)。die の 3 コマ目は体が弾けた雫だけ、4 コマ目は水たまり")

allitems = gi + si
contact_sheet(allitems, str(ASSET / "_sheet_mon_goblin_spirit.png"), scale=4, cols=9, bg=DARK)
print("検査:", lint(allitems) or "問題なし", "/ コマ数", len(allitems))
print("サイズ:", {(f.w, f.h) for _, f in gi}, {(f.w, f.h) for _, f in si})
print("色数 goblin:", len(set().union(*[f.colors() for _, f in gi])), "spirit:", len(set().union(*[f.colors() for _, f in si])))

(NOTES / "mon_goblin_spirit.md").write_text(
    "# mon_goblin_spirit のメモ\n\n"
    "- goblin: 24x28 右向き。idle 2 / move 4 / attack 4(当たり 3 コマ目、突きで体が 1px・棒が前へ) / hurt 2 / die 4(3 コマ目から仰向け)。"
    "`goblin.meta.json` の `shield` は idle 時の盾の矩形(絵の左上から px)。attack 3 コマ目は盾が +1px 前へ。前から来た剣は盾の矩形で防ぎ、後ろ・魔法は通す。die は盾が外れるので盾の判定なし。\n"
    "- spirit: 24x32 右向き・浮遊(`flying: true`)。idle 4 / move 4 / cast 4(当たり 3 コマ目) / hurt 2 / die 4(3 コマ目は雫が散る、4 コマ目は水たまり=`splash` を重ねる)。"
    "尾の先は下から約 6 マス上。地面の影はゲーム側で足元(下から 3 マス)に別に置くこと。\n"
    "- 両方とも黒い輪郭 `0` 1px・目は明るい色(ゴブリン q、精は白の反射 b)。暗い背景 #161b2f の上で見える。\n",
    encoding="utf-8")
