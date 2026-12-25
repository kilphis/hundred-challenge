"""wave 用のパッチ(patches/wave_*.txt)を作る。
uv run --no-project --with numpy wave_gen.py
- wave_clear: 手前の腕(右手。部位 S・N)と、腕に隠れていた裾の右端を消し、胴の右に輪郭を足す
- wave_arm_K / wave_hand_K (K=1..4): 肩の高さまで上げた腕(上腕は横へ、前腕は上へ)と手。
  手首から先だけを左右に振る(手首の x が 0, +1, 0, -1)。肘より下は動かさない
座標は grow = [0, 0, 8, 0](右に 8px)のあとのもの
"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
rows = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base, reg = rows("base.txt"), rows("regions.txt")
H, W = base.shape
GROW_R = 8
WW = W + GROW_R
PATCH = HERE / "patches"


def save(name, g):
    (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")


# ---------- 手前の腕を消す ----------
clear = np.full((H, WW), ".", "<U1")
arm = np.isin(reg, list("SN"))
clear[:H, :W][arm] = "_"
# 腕に隠れていた裾(k)の右端を切る: 胴の幅は行 50 の c の範囲
cs = np.nonzero(reg[50] == "c")[0]
cr = cs.max()
for y in range(51, 55):
    for x in range(cr + 1, W):
        if reg[y, x] == "k":
            clear[y, x] = "_"
# 胴の右の輪郭('2')。袖があった行(28〜54)
for y in range(28, 55):
    xs = [x for x in range(W) if reg[y, x] in "cpkw" and clear[y, x] != "_"]
    if xs and (arm[y, cr + 1:].any() or y >= 51):
        clear[y, max(xs)] = "2"
save("wave_clear", clear)

# ---------- 上げた腕 ----------
# 上腕: 肩(x=24)から右へ。行 SH0〜SH1。肘の外側が EX1。前腕: 肘の上から、手首(行 WY)まで
SH0, SH1 = 27, 31          # 上腕の行(厚さ 5)
X0 = 24                    # 肩の側。ここは胴の中なので輪郭を描かない
EC = 33                    # 肘の列の中心(前腕の下端の中心)
WY = 19                    # 手首の袖口の行(カフスの上の行)
WRIST = [0, 1, 0, -1]      # 手首の x のずれ(コマ 1〜4)。隣のコマとの差は 1px まで


def arm_mask(d):
    m = np.zeros((H, WW), bool)
    m[SH0:SH1 + 1, X0:EC + 3] = True
    # 前腕: 下(行 SH0)の中心 EC → 上(行 WY)の中心 EC+d。幅 5
    for y in range(WY, SH0 + 1):
        t = (SH0 - y) / (SH0 - WY)
        c = EC + round(d * t)
        m[y, c - 2:c + 3] = True
    return m


def draw_arm(d):
    m = arm_mask(d)
    g = np.full((H, WW), ".", "<U1")
    sh = SH1 + 0
    for y in range(H):
        for x in range(WW):
            if not m[y, x]:
                continue
            def out(yy, xx):
                return not (0 <= yy < H and 0 <= xx < WW and m[yy, xx])
            edge = out(y - 1, x) or out(y + 1, x) or out(y, x + 1) or (out(y, x - 1) and x > X0)
            if edge:
                g[y, x] = "2"
            elif out(y + 1, x) or (y + 1 < H and g[y + 1, x] == "2") or out(y, x + 1):
                g[y, x] = "4"
            else:
                g[y, x] = "7"
    # 影: 輪郭の 1 つ内側(下と右)を '4' に。2 周目で決める
    for y in range(H):
        for x in range(WW):
            if m[y, x] and g[y, x] == "7":
                below = y + 1 < H and m[y + 1, x] and (y + 2 >= H or not m[y + 2, x])
                right = x + 1 < WW and m[y, x + 1] and (x + 2 >= WW or not m[y, x + 2])
                if below or right:
                    g[y, x] = "4"
    # 袖口(カフス): 手首の行から 2 行。中心 EC+d、幅 5
    c = EC + d
    g[WY, c - 2:c + 3] = list("2bb82"[0:5]) if False else list("2bbb2")
    g[WY + 1, c - 2:c + 3] = list("28882")
    return g


def draw_hand(d):
    g = np.full((H, WW), ".", "<U1")
    pat = [".333.",
           "39993",
           "39993",
           "39963",
           "36663",
           ".333."]
    c = EC + d
    y0 = WY - len(pat)       # 手の下の行が、手首の行のすぐ上
    for j, r in enumerate(pat):
        for i, ch in enumerate(r):
            if ch != ".":
                g[y0 + j, c - 2 + i] = ch
    return g


if __name__ == "__main__":
    for n, d in enumerate(WRIST, 1):
        save(f"wave_arm_{n}", draw_arm(d))
        save(f"wave_hand_{n}", draw_hand(d))
    print("ok")
