"""day93 薪・罠・HUD の絵(ちびっこ。黒い輪郭 0)。
使い方: cd game/tools && uv run --no-project --with pillow --with numpy gen_items_traps_ui.py
出力: ../assets/sprites/{item_*,trap_*,ui_*}.png(動きは .json と .gif も)、_sheet_items_traps_ui.png、
      ../assets/notes/items_traps_ui.md
"""
import math
from pathlib import Path
from pixlib import Canvas, save_png, save_sheet, save_gif, save_meta, contact_sheet, lint

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "sprites"
NOTE = HERE.parent / "assets" / "notes" / "items_traps_ui.md"
OUT.mkdir(parents=True, exist_ok=True); NOTE.parent.mkdir(parents=True, exist_ok=True)

ITEMS = []   # (名前, Canvas) 確認用の一覧
NOTES = []


def fin(c):
    return c.outline("0")


def reg(name, c, note, frames=None):
    ITEMS.append((name, c))
    NOTES.append(f"- `{name}` {c.w}×{c.h}・1コマ・{note}")


# ---------------- 丸太 ----------------
def log(W, H, x0, x1, y0, y1, cap="r", moss=False):
    """1 本の丸太(輪郭つき)。cap=切り口の側"""
    t = Canvas(W, H)
    h = y1 - y0 + 1
    for y in range(y0, y1 + 1):
        col = "f" if y == y0 else ("d" if y == y1 else "e")
        t.rect(x0, y, x1, y, col)
    # 切り口(2 マス幅)
    cx0, cx1 = (x1 - 1, x1) if cap == "r" else (x0, x0 + 1)
    t.rect(cx0, y0, cx1, y1, "g")
    my = (y0 + y1) // 2
    t.px(cx0 if cap == "r" else cx1, my, "e")
    t.px(cx1 if cap == "r" else cx0, y0, "h"); 
    # 反対の端を丸める
    ex = x0 if cap == "r" else x1
    t.px(ex, y0, "."); t.px(ex, y1, ".")
    # 樹皮の線
    bx = x0 + 2 if cap == "r" else x1 - 2
    t.px(bx, my, "c"); t.px(bx + (3 if cap == "r" else -3), y0 + 1 if h > 3 else my, "c")
    if moss:
        t.px(x0 + 3, y0, "j"); t.px(x0 + 4, y0, "k")
    return fin(t)


def wood_pile(W=14, H=10):
    c = Canvas(W, H)
    c.blit(log(W, H, 3, 10, 2, 4, "r"))
    c.blit(log(W, H, 2, 7, 5, 7, "l"))
    c.blit(log(W, H, 6, 11, 5, 7, "r"))
    return c


def glow_ring(base, full):
    c = base.copy()
    ring = base.copy().outline("q")      # 輪郭の外側に 1 マス
    keep = {(x, y) for y in range(c.h) for x in range(c.w) if ring.get(x, y) == "q" and base.get(x, y) == "."}
    for (x, y) in keep:
        if full or (x + y) % 4 == 0:
            c.px(x, y, "q")
    # 切り口のつやを明るく
    for y in range(c.h):
        for x in range(c.w):
            if base.get(x, y) == "g":
                c.px(x, y, "p" if full else "g")
    return c


wood = wood_pile()
reg("item_wood", wood, "地面に落ちた薪 3 本。余白 1 マスは光る版と同じ位置を揃えるため。")
# item_wood が 14x10 で外周が 0 に触れる → 余白が必要なので、glow 用は積み直す(下)
carry = Canvas(14, 12)
carry.blit(log(14, 12, 2, 10, 2, 4, "r"))
carry.blit(log(14, 12, 1, 11, 5, 7, "l"))
carry.blit(log(14, 12, 3, 12, 8, 10, "r"))
for y in range(1, 11):          # 縄
    carry.px(6, y, "g") if carry.get(6, y) not in (".", "0") else None
    carry.px(7, y, "f") if carry.get(7, y) not in (".", "0") else None
carry.px(6, 5, "h"); carry.px(6, 8, "h")
carry.px(4, 1, "e"); carry.px(9, 1, "d")   # 飛び出た小枝
carry = fin(carry) if False else carry
reg("item_wood_carry", carry, "抱える薪の束(縄つき)。頭の上や胸の前に重ねる。")

# 光る薪(同じ絵 + q の縁)。外周 1 マス空けて描き直す
g_base = Canvas(14, 10)
g_base.blit(log(14, 10, 4, 10, 2, 4, "r"))
g_base.blit(log(14, 10, 3, 7, 5, 7, "l"))
g_base.blit(log(14, 10, 6, 10, 5, 7, "r"))
wood_glow = [glow_ring(g_base, False), glow_ring(g_base, True)]
for i, f in enumerate(wood_glow):
    ITEMS.append((f"item_wood_glow_{i}", f))
NOTES.append("- `item_wood_glow` 14×10・2コマ・fps 2・ループ。光る薪。1 コマ目は縁が点々、2 コマ目は縁が全周。位置は item_wood と同じ基準(絵は外周 1 マス内側に小さい)。")

big = Canvas(20, 10)
big.rect(2, 2, 14, 7, "e"); big.rect(2, 2, 14, 2, "f"); big.rect(2, 7, 14, 7, "d"); big.rect(2, 6, 14, 6, "d")
big.px(2, 2, "."); big.px(2, 7, "."); big.px(2, 6, ".")
big.ellipse(16, 4.5, 2, 3, "g"); big.ellipse(16, 4.5, 1, 2, "f"); big.px(16, 4, "e"); big.px(16, 5, "e")
for x, y in ((5, 4), (6, 4), (9, 5), (10, 5), (11, 3), (4, 6)):
    big.px(x, y, "c")
big.px(6, 2, "j"); big.px(7, 2, "k"); big.px(8, 2, "j"); big.px(12, 2, "j")
big.rect(9, 1, 10, 1, "e")      # 枝の出っ張り
big.px(9, 1, "f")
reg("item_log_big", fin(big), "大きな丸太(苔つき・右に切り口)。焚き火の台や運ぶ物。")


# ---------------- 罠 ----------------
def spike_frame(heights):
    c = Canvas(16, 16)
    c.ellipse(8, 12, 7, 3, "d"); c.ellipse(8, 12, 6, 2, "c"); c.ellipse(8, 12, 5, 2, "0")
    for (x, y) in ((2, 13), (3, 14), (13, 14), (14, 13)):
        pass
    layer = Canvas(16, 16)
    spec = [(4, 0.7), (7, 1.0), (10, 0.9), (12, 0.6)]
    for cx, rel in spec:
        th = int(round(heights * rel)) if heights else 0
        if th <= 0:
            continue
        for i in range(th):
            y = 12 - i
            if th >= 4 and i < th - 2:
                layer.px(cx - 1, y, "b"); layer.px(cx, y, "8"); layer.px(cx + 1, y, "5")
            else:
                layer.px(cx, y, "b" if i == th - 1 else "8")
    c.blit(fin(layer))
    # 手前の縁を描き直す(根元が穴に入って見える)
    for y in range(13, 16):
        for x in range(16):
            d = ((x - 8) / 6.5) ** 2 + ((y - 12) / 2.5) ** 2
            if d <= 1:
                c.px(x, y, "0" if d > 0.55 else "c") if False else None
    c.ellipse(8, 13, 6, 1.2, "0")
    for x in (3, 5, 11, 13):
        c.px(x, 14, "d")
    c.px(2, 12, "e"); c.px(14, 12, "e"); c.px(4, 15, "e"); c.px(12, 15, "e")
    return c


spike_idle = spike_frame(2)
spike_pop = [spike_frame(4), spike_frame(10), spike_frame(9), spike_frame(4)]
reg("trap_spike_idle", spike_idle, "棘の罠・待機(地面の穴から先だけ少し見える)。足元=穴の中心 y=12。")
for i, f in enumerate(spike_pop):
    ITEMS.append((f"trap_spike_pop_{i}", f))
NOTES.append("- `trap_spike_pop` 16×16・4コマ・fps 10・ループなし。飛び出して戻る。当たりは 2〜3 コマ目(針が最も高い)。")


def brazier():
    c = Canvas(16, 20)
    # 椀(体)
    widths = {9: (1, 14), 10: (2, 13), 11: (3, 12), 12: (5, 10), 13: (6, 9)}
    for y, (a, b) in widths.items():
        c.rect(a, y, b, y, "2")
        c.rect(a, y, a + 1, y, "a" if y < 12 else "2"); c.rect(b - 1, y, b, y, "1")
    c.rect(2, 10, 13, 10, "3")      # 帯
    c.px(4, 10, "p"); c.px(8, 10, "p"); c.px(11, 10, "p")   # 鋲
    # 脚(三脚)
    c.rect(7, 14, 8, 15, "2"); c.px(8, 14, "1"); c.px(8, 15, "1")
    c.line(6, 15, 3, 17, "2"); c.line(9, 15, 12, 17, "1")
    c.rect(6, 16, 9, 16, "1")
    # 縁と火皿
    c.ellipse(8, 6, 7, 2, "5"); c.ellipse(8, 6, 6, 1, "0")
    for x, col in ((3, "m"), (4, "n"), (5, "o"), (6, "n"), (7, "p"), (8, "o"), (9, "n"), (10, "p"), (11, "n"), (12, "m")):
        c.px(x, 6, col)
    c.px(5, 5, "m"); c.px(9, 5, "n"); c.px(11, 5, "m")
    c.rect(2, 7, 13, 7, "3")     # 縁の手前
    c.px(1, 6, "3"); c.px(14, 6, "3")
    return fin(c)


reg("trap_brazier", brazier(), "火の台(金属の火皿)。炎の根元=(8,6)。上に fx/fire/flame_s を置く。足元 y=17。")


def ward(mode):
    c = Canvas(12, 20)
    for y in range(2, 17):
        if y == 2: a, b = 4, 7
        elif y == 3: a, b = 3, 8
        elif y < 15: a, b = 2, 9
        else: a, b = 1, 10
        c.rect(a, y, b, y, "2")
        c.px(a, y, "a" if y < 15 else "2"); c.px(a + 1, y, "a") if 3 < y < 14 else None
        c.px(b, y, "1"); c.px(b - 1, y, "1") if y > 4 else None
    c.rect(4, 2, 6, 2, "a")
    c.rect(1, 15, 10, 15, "a"); c.rect(1, 16, 10, 16, "1")   # 台座
    c.px(3, 12, "1"); c.px(3, 13, "1"); c.px(4, 14, "1")  # ひび
    glyph = [(5, 4), (6, 4), (4, 5), (7, 5), (3, 6), (5, 6), (6, 6), (8, 6), (4, 7), (7, 7), (5, 8), (6, 8),
             (5, 9), (6, 9), (4, 10), (5, 10), (6, 10), (7, 10), (5, 11), (6, 11), (5, 12), (6, 12), (4, 13), (7, 13)]
    if mode == "idle":
        for x, y in glyph: c.px(x, y, "v")
    elif mode == "a":
        for x, y in glyph: c.px(x, y, "u")
    else:
        for x, y in glyph: c.px(x, y, "v")
        for x, y in ((5, 8), (6, 8), (5, 9), (6, 9), (5, 10), (6, 10), (5, 4), (6, 4)): c.px(x, y, "b")
    c.px(0, 17, "j"); c.px(1, 17, "k"); c.px(10, 17, "j"); c.px(11, 17, "i"); c.px(2, 17, "i")
    return fin(c)


reg("trap_ward", ward("idle"), "結界石(静止)。溝は v。足元 y=17。")
ward_glow = [ward("a"), ward("b")]
for i, f in enumerate(ward_glow):
    ITEMS.append((f"trap_ward_glow_{i}", f))
NOTES.append("- `trap_ward_glow` 12×20・2コマ・fps 2・ループ。溝の光が暗い(u)→ 強い(v+b)の点滅。")


# ---------------- HUD 16x16 ----------------
def shade_bottom(c, col, only=None):
    pts = []
    for y in range(c.h - 1):
        for x in range(c.w):
            if c.get(x, y) not in (".", "0") and c.get(x, y + 1) == "." and (only is None or c.get(x, y) in only):
                pts.append((x, y))
    for x, y in pts:
        c.px(x, y, col)


def ui_fire():
    c = Canvas(16, 16)
    outer = [(8, 1), (10, 4), (12, 6), (13, 9), (12, 12), (9, 14), (6, 14), (3, 12), (2, 9), (4, 6), (6, 4)]
    def sc(k, cx=8, cy=14):
        return [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in outer]
    c.poly(outer, "n"); c.poly(sc(0.78), "o"); c.poly(sc(0.52), "p"); c.poly(sc(0.28, 8, 14.5), "q")
    return fin(c)


def ui_wood():
    c = Canvas(16, 16)
    c.rect(2, 4, 10, 11, "e"); c.rect(2, 4, 10, 5, "f"); c.rect(2, 10, 10, 11, "d")
    c.ellipse(11, 7.5, 2.5, 4, "g"); c.ellipse(11, 7.5, 1.5, 2.5, "f"); c.px(11, 7, "e"); c.px(11, 8, "e")
    for x, y in ((4, 7), (5, 7), (7, 8), (8, 8), (6, 5)):
        c.px(x, y, "c")
    c.px(2, 4, "."); c.px(2, 11, ".")
    c.rect(4, 2, 5, 3, "e"); c.px(4, 2, "f")          # 小枝
    c.px(8, 12, "j"); c.px(9, 12, "k")
    return fin(c)


def ui_sword():
    c = Canvas(16, 16)
    c.line(7, 9, 13, 3, "b"); c.line(7, 10, 13, 4, "5"); c.line(6, 9, 12, 3, "8")
    c.px(14, 2, "b"); c.px(13, 2, "8")
    c.line(4, 8, 8, 12, "p"); c.line(4, 9, 8, 13, "f")      # つば
    c.line(5, 11, 3, 13, "e"); c.line(6, 12, 4, 14, "d")
    c.px(2, 14, "p"); c.px(2, 13, "p")
    return fin(c)


def ui_staff():
    c = Canvas(16, 16)
    c.line(3, 14, 9, 8, "e"); c.line(4, 14, 10, 8, "d")
    c.line(8, 9, 10, 7, "p")                                  # 石座
    c.circle(11, 5, 3, "u"); c.circle(11, 5, 2, "v"); c.px(10, 4, "b"); c.px(11, 4, "b"); c.px(10, 5, "b")
    c.px(13, 6, "u"); c.px(12, 7, "u")
    c.px(14, 2, "q"); c.px(8, 2, "q")
    return fin(c)


def ui_barrier():
    c = Canvas(16, 16)
    outer = [(2, 2), (13, 2), (13, 8), (10, 12), (7.5, 14), (5, 12), (2, 8)]
    c.poly(outer, "v")
    inner = [(4, 4), (11, 4), (11, 8), (9, 11), (7.5, 12), (6, 11), (4, 8)]
    c.poly(inner, "a")
    c.rect(4, 4, 7, 11, "4"); c.poly([(4, 4), (7, 4), (7, 12), (6, 11), (4, 8)], "4")
    c.rect(5, 5, 6, 6, "b"); c.px(5, 7, "b")
    return fin(c)


def ui_beam():
    c = Canvas(16, 16)
    c.poly([(3, 8), (14, 2), (14, 13)], "p")
    c.poly([(4, 8), (14, 4), (14, 11)], "q")
    c.rect(4, 7, 14, 8, "b")
    c.circle(3, 8, 2, "o"); c.circle(3, 8, 1, "q"); c.px(3, 8, "b")
    c.px(8, 3, "q"); c.px(11, 14, "q"); c.px(7, 12, "p")
    return fin(c)


def ui_heal():
    c = Canvas(16, 16)
    c.rect(6, 2, 9, 13, "k"); c.rect(2, 6, 13, 9, "k")
    c.rect(6, 2, 7, 5, "l"); c.rect(2, 6, 5, 7, "l"); c.rect(6, 6, 7, 7, "l")
    c.rect(8, 10, 9, 13, "j"); c.rect(10, 8, 13, 9, "j")
    for x, y in ((13, 3), (12, 3), (14, 3), (13, 2), (13, 4)): c.px(x, y, "b")
    return fin(c)


HEART = [".nnnn..nnnn.", "nnnnnnnnnnnn", "nnnnnnnnnnnn", "nnnnnnnnnnnn", "nnnnnnnnnnnn", ".nnnnnnnnnn.",
         "..nnnnnnnn..", "...nnnnnn...", "....nnnn....", ".....nn....."]


def heart(empty):
    c = Canvas(16, 16)
    t = Canvas.from_text(HEART)
    if empty:
        t2 = Canvas(12, 10)
        for y in range(10):
            for x in range(12):
                if t.get(x, y) != ".":
                    t2.px(x, y, "1")
        t = t2.copy()
        edge = []
        for y in range(10):
            for x in range(12):
                if t.get(x, y) != "." and any(t.get(x + dx, y + dy) == "." for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    edge.append((x, y))
        for x, y in edge: t2.px(x, y, "3")
        t = t2
    c.blit(t, 2, 3)
    if not empty:
        shade_bottom(c, "m")
        for x in range(16):
            for y in range(16):
                if c.get(x, y) == "n" and c.get(x + 1, y) == "." and True:
                    c.px(x, y, "m")
        c.px(4, 4, "s"); c.px(5, 4, "s"); c.px(4, 5, "s")
    return fin(c)


def star():
    c = Canvas(16, 16)
    pts = []
    for i in range(10):
        r = 7.2 if i % 2 == 0 else 3.1
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((7.6 + r * math.cos(a), 8.4 + r * math.sin(a)))
    c.poly(pts, "p")
    shade_bottom(c, "o")
    c.px(8, 3, "q"); c.px(8, 4, "q"); c.px(7, 6, "q"); c.px(8, 6, "q"); c.px(4, 6, "q"); c.px(3, 6, "q")
    return fin(c)


def face(kind):
    if kind == "hero":
        half = ["...eeee", "..eefee", ".eeeeee", ".eeeeee", ".ee9999", ".e99999", ".e90099", ".e90099", ".e96699",
                "..e9999", "...6666", "..nnnnn", ".nnnnnn", "..mmmmm"]
    else:
        half = ["......t", ".....tt", "....ttt", "..tpppp", "ttttttt", ".889999", ".89aa99", ".890099", ".896699",
                "..89999", "...6666", "..ttttt", ".tttttt", "..aaaaa"]
    c = Canvas(16, 16)
    t = Canvas(14, 14)
    for y, h in enumerate(half):
        assert len(h) == 7, h
        for x, ch in enumerate(h + h[::-1]):
            t.px(x, y, ch)
    if kind == "hero":
        t.px(4, 1, "f"); t.px(9, 1, "f")
    else:
        t.px(8, 0, "t"); t.px(9, 0, "t"); t.px(10, 1, "a")
    c.blit(t, 1, 1)
    return fin(c)


def swap():
    c = Canvas(16, 16)
    top = Canvas(16, 16)
    top.rect(1, 3, 9, 4, "v"); top.rect(1, 3, 9, 3, "b"); top.rect(1, 4, 9, 4, "u") if False else None
    top.rect(10, 1, 10, 6, "v"); top.rect(11, 2, 11, 5, "v"); top.rect(12, 3, 12, 4, "v")
    top.rect(10, 1, 12, 1, "b") if False else None
    top.px(10, 1, "b"); top.px(11, 2, "b"); top.px(12, 3, "b")
    for x in range(1, 10): top.px(x, 4, "u")
    top.px(10, 6, "u"); top.px(11, 5, "u"); top.px(12, 4, "u")
    bot = Canvas(16, 16)
    for y in range(16):
        for x in range(16):
            ch = top.get(15 - x, 15 - y)
            if ch != ".":
                bot.px(x, y, {"v": "o", "b": "q", "u": "n"}[ch])
    c.blit(top); c.blit(bot)
    return fin(c)


ui = [("ui_fire", ui_fire(), "火(焚き火の強さ)。炎は橙→黄の 4 層。"),
      ("ui_wood", ui_wood(), "薪(所持数)。切り口が右。"),
      ("ui_sword", ui_sword(), "剣(勇者の武器)。右上向き。"),
      ("ui_staff", ui_staff(), "杖(魔法使いの武器)。先に水色の玉。"),
      ("ui_m_barrier", ui_barrier(), "魔法: 結界。盾形・水色。"),
      ("ui_m_beam", ui_beam(), "魔法: 光線。黄の円錐。"),
      ("ui_m_heal", ui_heal(), "魔法: 回復。緑の十字。"),
      ("ui_heart", heart(False), "ハート(満)。"),
      ("ui_heart_empty", heart(True), "ハート(空)。灰の縁+紺の中身。暗い背景でも縁が見える。"),
      ("ui_star", star(), "レベルの星。"),
      ("ui_face_hero", face("hero"), "勇者の顔。髪の茶・赤いスカーフ。"),
      ("ui_face_mage", face("mage"), "魔法使いの顔。紫の帽子+金の帯。"),
      ("ui_swap", swap(), "切り替えの矢印(青=右へ、橙=左へ)。")]
for n, c, note in ui:
    reg(n, c, note)

# ---------------- 書き出し ----------------
def static(name):
    return dict(ITEMS)[name]

for n, c in ITEMS:
    if n.startswith(("item_wood_glow_", "trap_spike_pop_", "trap_ward_glow_")):
        continue
    save_png(c, OUT / f"{n}.png")
save_png(static("item_wood"), OUT / "item_wood.png")

def anim(name, frames, fps, loop):
    save_sheet(frames, OUT / f"{name}.png")
    save_meta(OUT / f"{name}.json", frame_w=frames[0].w, frame_h=frames[0].h, frames=len(frames), fps=fps, loop=loop)
    save_gif(frames, OUT / f"{name}.gif", fps=fps)

anim("trap_spike_idle", [spike_idle], 1, True)
anim("trap_spike_pop", spike_pop, 10, False)
anim("trap_ward_glow", ward_glow, 2, True)
anim("item_wood_glow", wood_glow, 2, True)

contact_sheet(ITEMS, OUT / "_sheet_items_traps_ui.png", scale=5, cols=8)
msgs = lint(ITEMS)
print("lint:", msgs or "OK", "/ 絵", len(ITEMS))
NOTE.write_text("# items_traps_ui メモ\n\n" + "\n".join(NOTES) + "\n", encoding="utf-8")
