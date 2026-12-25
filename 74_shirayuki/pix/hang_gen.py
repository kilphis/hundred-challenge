"""hang(棒にぶら下がる)用のパッチ(patches/hang_*.txt)を作る。
uv run --no-project --with numpy hang_gen.py
座標は grow 後(GX, GY を足した大きさ)。パッチはすべて絵全体の大きさで、(0, 0) に貼る。
- hang_clear: 元の腕・手(s S n N)と、腕に隠れていた裾の端を消し、胴の左右に輪郭を足す(push_gen と同じ考え)
- hang_arm_N / hang_hand_N: 頭の上へまっすぐ上げた両腕と、棒を握った拳。手は全コマ同じ位置(棒に固定)、肩だけ体と一緒に ±1px
- hang_leg_N / hang_shoe_N: だらんと垂れた脚。腰は体と同じ、足先は体と逆へ 1px(1 コマ遅れの振り子)
"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
PATCH = HERE / "patches"
rows = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base0, reg0 = rows("base.txt"), rows("regions.txt")
H0, W0 = base0.shape
GX, GY = 2, 10                          # grow = [GX, GY, GX, 0]
W, H = W0 + 2 * GX, H0 + GY
pad = lambda g: np.pad(g, ((GY, 0), (GX, GX)), constant_values=".")
base, reg = pad(base0), pad(reg0)

BODY_DX = [0, 1, 0, -1]                 # 体の左右(コマごと)。往復
FOOT_DX = [1, 0, -1, 0]                 # 足先の左右(体の 1 コマ前と逆向き)


def save(name, g):
    (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")


def blank(fill="."):
    return np.full((H, W), fill, "<U1")


# ---------- 腕を消す(push_gen と同じ) ----------
clear = blank()
arm = np.isin(reg, list("sSnN"))
clear[arm] = "_"
cs = np.nonzero(reg[50 + GY] == "c")[0]
cl, cr = cs.min(), cs.max()
for y in range(51 + GY, 55 + GY):
    for x in range(W):
        if reg[y, x] == "k" and (x < cl or x > cr):
            clear[y, x] = "_"
OUT = "2"
for y in range(24 + GY, 55 + GY):
    xs = [x for x in range(W) if reg[y, x] in "cpkw" and clear[y, x] != "_"]
    if not xs:
        continue
    if arm[y, :cl].any() or y >= 51 + GY:
        clear[y, min(xs)] = OUT
    if arm[y, cr + 1:].any() or y >= 51 + GY:
        clear[y, max(xs)] = OUT
save("hang_clear", clear)

# ---------- 腕と拳 ----------
FIST = [".333.",
        "39993",
        "39693",
        "36663",
        ".333."]
HAND_TOP = 5                             # 拳の上端の行(grow 後)。棒の高さ = 拳の真ん中。絵の上に 5 行の余白(PAD の 2 を足すと 7)
CUFF = 2                                 # 拳の下の白い袖口(シャツ)の行数
SHOULDER = 28 + GY                       # 腕が胴に付く行(肩の下端)
# 左(奥) = 肩から x=ARM_X[0]、右(手前)
LEFT = dict(hx=GX + 3, sx=GX + 6, outline="1", fill="4", shade="1", reg="s")
RIGHT = dict(hx=GX + 32, sx=GX + 28, outline="2", fill="7", shade="4", reg="S")
KINK = 30                                # この行(grow 後)より下で、腕が肩へ寄る(髪の横を避けるため)


def arm_cx(a, y, bdx):
    """行 y での腕の中心。上(拳)は hx で固定、KINK から肩(sx + bdx)へ寄る"""
    top = a["hx"]
    bot = a["sx"] + bdx
    if y <= KINK:
        return top
    t = min(1.0, (y - KINK) / (SHOULDER - KINK))
    return int(round(top + (bot - top) * t))


def draw_arm(canvas, a, bdx):
    y0 = HAND_TOP + len(FIST) + CUFF       # 袖口の下から袖が始まる行
    for y in range(y0, SHOULDER + 1):
        cx = arm_cx(a, y, bdx)
        # 腕の太さ 5: 輪郭・本体・本体・影・輪郭(上腕は 6 に太らせる)
        wide = y >= KINK
        cols = list(range(cx - 2, cx + 3))
        pat = [a["outline"], a["fill"], a["fill"], a["shade"], a["outline"]]
        if wide:
            cols = list(range(cx - 2, cx + 4))
            pat = [a["outline"], a["fill"], a["fill"], a["fill"], a["shade"], a["outline"]]
        for x, ch in zip(cols, pat):
            canvas[y, x] = ch
    # 袖口(白いシャツ)
    cx = a["hx"]
    for k in range(CUFF):
        y = HAND_TOP + len(FIST) + k
        cols = list(range(cx - 2, cx + 3))
        pat = [a["outline"], "b", "b", "8", a["outline"]]
        for x, ch in zip(cols, pat):
            canvas[y, x] = ch


def draw_fist(canvas, a):
    cx = a["hx"]
    for j, r in enumerate(FIST):
        for i, ch in enumerate(r):
            if ch != ".":
                canvas[HAND_TOP + j, cx - 2 + i] = ch


# ---------- 脚 ----------
LEG_TOP, GROUND = 55 + GY, 95 + GY      # 腰(ジーンズの最初の行)と、元の足の裏の行


def write_leg(n, bdx, fdx):
    leg = blank()
    shoe = blank()
    # 元の脚(j, o)があった所を、まず透明にする
    orig = np.isin(reg, list("jo"))
    orig[:LEG_TOP] = False
    leg[orig] = "_"
    for y in range(LEG_TOP, GROUND + 1):
        u = (y - LEG_TOP) / (GROUND - LEG_TOP)
        s = int(round(bdx + (fdx - bdx) * u))
        for x in range(W):
            if reg[y, x] in "jo":
                nx = x + s
                if 0 <= nx < W:
                    leg[y, nx] = base[y, x]
                    shoe[y, nx] = base[y, x] if reg[y, x] == "o" else "."
    save(f"hang_leg_{n}", leg)
    save(f"hang_shoe_{n}", shoe)


for n in range(4):
    bdx, fdx = BODY_DX[n], FOOT_DX[n]
    # 左右の腕と拳は region が違うので別のパッチにする
    for a, tag in ((LEFT, "L"), (RIGHT, "R")):
        ac, hc = blank(), blank()
        draw_arm(ac, a, bdx)
        draw_fist(hc, a)
        save(f"hang_arm{tag}_{n + 1}", ac)
        save(f"hang_hand{tag}_{n + 1}", hc)
    write_leg(n + 1, bdx, fdx)
print("ok")
