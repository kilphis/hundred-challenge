"""push 用のパッチ(patches/push_*.txt)を作る。
uv run --no-project --with numpy push_gen.py
- push_clear: 元の腕・手(s S n N)と、腕に隠れていた裾の端を消し、胴の左右に輪郭を足す
- push_armF/handF/armN/handN: 前へ伸ばした腕と手(grow 後の座標)。奥の腕 F、手前の腕 N
- push_leg_N / push_shoe_N: 脚(足首を斜めにずらす。膝は前の脚だけ少し前へ出す)
"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
rows = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base, reg = rows("base.txt"), rows("regions.txt")
H, W = base.shape
GROW_R = 8
WW = W + GROW_R
TOP, GROUND, SPLIT = 68, 95, 17
PATCH = HERE / "patches"

def save(name, g):
    (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")

# ---------- 腕を消す ----------
clear = np.full((H, W), ".", "<U1")
arm = np.isin(reg, list("sSnN"))
clear[arm] = "_"
# 腕に隠れていた裾(k)の端を切る: 胴の幅は行 50 の c の範囲
cs = np.nonzero(reg[50] == "c")[0]
cl, cr = cs.min(), cs.max()
for y in range(51, 55):
    for x in range(W):
        if reg[y, x] == "k" and (x < cl or x > cr):
            clear[y, x] = "_"
# 胴の左右の輪郭('2')。左は肩(24)から、右は袖があった 28〜54 行
OUT = "2"
for y in range(24, 55):
    xs = [x for x in range(W) if reg[y, x] in "cpkw" and clear[y, x] != "_"]
    if not xs:
        continue
    if y >= 24 and (arm[y, :cl].any() or y >= 51):
        clear[y, min(xs)] = OUT
    if y >= 28 and (arm[y, cr + 1:].any() or y >= 51):
        clear[y, max(xs)] = OUT
save("push_clear", clear)

# ---------- 前へ伸ばした腕 ----------
def band(canvas, x0, x1, ytop0, ytop1, th, fill, outline, shade):
    """左 x0 → 右 x1 へ、上端が ytop0 → ytop1 に下がる袖。厚さ th(輪郭・本体・影・輪郭)"""
    for x in range(x0, x1 + 1):
        t = (x - x0) / max(1, x1 - x0)
        yt = round(ytop0 + (ytop1 - ytop0) * t)
        for k in range(th):
            ch = outline if k in (0, th - 1) else (shade if k == th - 2 else fill)
            canvas[yt + k, x] = ch

def hand(canvas, x0, y0):
    pat = [".333.",
           "39993",
           "39993",
           "39963",
           "36663",
           ".333."]
    for j, r in enumerate(pat):
        for i, ch in enumerate(r):
            if ch != ".":
                canvas[y0 + j, x0 + i] = ch

HH = 44   # 腕の絵の高さ(行 0〜43 だけ使う)
# 奥の腕 F: 胴の右の外(x>=29)から出る。手前の腕 N: 肩(x=22)から胴の前を通る
F = np.full((HH, WW), ".", "<U1"); Fh = np.full((HH, WW), ".", "<U1")
N_ = np.full((HH, WW), ".", "<U1"); Nh = np.full((HH, WW), ".", "<U1")
tmp = np.full((HH, WW), ".", "<U1")
band(tmp, 29, 36, 24, 26, 5, "4", "1", "4")
F[:, 29:] = tmp[:, 29:]
for x in range(29, 37):          # 袖口の白(シャツ)
    pass
F[24:29, 36] = ["1", "b", "b", "8", "1"]
hand(Fh, 37, 24)
tmp = np.full((HH, WW), ".", "<U1")
band(tmp, 22, 33, 28, 31, 5, "7", "2", "4")
N_ = tmp
N_[31:36, 33] = ["2", "b", "b", "8", "2"]
hand(Nh, 34, 31)
save("push_armF", F); save("push_handF", Fh); save("push_armN", N_); save("push_handN", Nh)

# ---------- 脚 ----------
def src_leg(xmin, xmax):
    shoe_rows = [y for y in range(TOP, H) if (reg[y, xmin:xmax + 1] == "o").any()]
    st, sb = min(shoe_rows), max(shoe_rows)
    leg = {y: [(x, base[y, x], reg[y, x] == "o") for x in range(xmin, xmax + 1) if base[y, x] != "."] for y in range(TOP, sb + 1)}
    return st, sb, leg
L = src_leg(0, SPLIT); R = src_leg(SPLIT + 1, W - 1)

def pose(leg, dx, knee):
    """足首を dx ずらす。knee>0 なら、すねの途中を前(右)へ膝ぶんだけ出す(前の脚)"""
    st, sb, rows_ = leg
    shoe_h = sb - st + 1
    out_st = GROUND - shoe_h + 1
    n_out = out_st - TOP; n_src = st - TOP
    out = {}
    for i in range(n_out):
        y = TOP + i
        sy = TOP + min(n_src - 1, int(i * n_src / n_out))
        u = (i + 1) / (n_out + 1)
        s = round(dx * u + knee * np.sin(np.pi * u))
        for x, ch, _ in rows_[sy]:
            out.setdefault(y, {})[x + s] = (ch, False)
    for k in range(shoe_h):
        y, sy = out_st + k, st + k
        for x, ch, sh in rows_[sy]:
            out.setdefault(y, {})[x + dx] = (ch, sh)
    return out

def write_leg(n, poses):
    leg = [["_"] * WW for _ in range(H - TOP)]
    shoe = [["."] * WW for _ in range(H - TOP)]
    for pz in poses:
        for y, d in pz.items():
            for x, (ch, sh) in d.items():
                if 0 <= x < WW:
                    leg[y - TOP][x] = ch
                    shoe[y - TOP][x] = ch if sh else "."
    save(f"push_leg_{n}", leg); save(f"push_shoe_{n}", shoe)

P = [3, 2, 1, 0, 1, 2]       # 足を後ろへ引く(接地)→ 前へずるずる出す、の三角波
if __name__ == "__main__":
    for n in range(6):
        dr = 1 + P[n]                 # 右の脚(前)の足首
        dl = -4 + P[(n + 3) % 6]      # 左の脚(後ろ)の足首
        write_leg(n + 1, [pose(L, dl, 0), pose(R, dr, 2)])
    print("ok")
