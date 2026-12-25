"""think 用のパッチ(patches/think_*.txt)を作る。
uv run --no-project --with numpy think_gen.py
- think_clear: 右(画像右)の腕の下半分と手を消し、胴の右の輪郭を足す(左の腕はそのまま垂らす)
- think_arm : 肘から顎へ上がる前腕(袖口の白つき)。部位 S
- think_hand: 顎に当てる手。部位 N
座標は base と同じ(grow なし)。
"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
rows = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base, reg = rows("base.txt"), rows("regions.txt")
H, W = base.shape
PATCH = HERE / "patches"
save = lambda name, g: (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")

ELBOW_Y = 44       # これより下の袖(S)は消す。肘はここ
HAND_X, HAND_Y = 19, 17
FORE_TOP, FORE_BOT = 22, 47

# ---- 消す絵 ----
clear = np.full((H, W), ".", "<U1")
S, N = (reg == "S"), (reg == "N")
for y in range(H):
    for x in range(W):
        if N[y, x] or (S[y, x] and y >= ELBOW_Y):
            clear[y, x] = "_"
cs = np.nonzero(reg[50] == "c")[0]
cr = cs.max()
for y in range(51, 55):
    for x in range(cr + 1, W):
        if reg[y, x] == "k":
            clear[y, x] = "_"
for y in range(ELBOW_Y, 55):          # 胴の右の輪郭
    xs = [x for x in range(W) if reg[y, x] in "ckw" and clear[y, x] != "_"]
    if xs and y >= 48:
        clear[y, max(xs)] = "2"
save("think_clear", clear)

# ---- 前腕: 袖口(白)から肘へ、右下へ斜めに降りる帯 ----
arm = np.full((H, W), ".", "<U1")
cx0, cx1 = 21.5, 27.0
for y in range(FORE_TOP, FORE_BOT + 1):
    cx = cx0 + (cx1 - cx0) * min(1, (y - FORE_TOP) / (ELBOW_Y - FORE_TOP))
    l = round(cx) - 3
    if y < FORE_TOP + 2:
        pat = "1bbb81"     # 袖口(シャツの白)
    elif y == FORE_BOT:
        pat = "111111"     # 肘の底
    else:
        pat = "177741"
    for i, ch in enumerate(pat):
        arm[y, l + i] = ch
save("think_arm", arm)

# ---- 手: 顎の下に拳を当てる ----
hand = np.full((H, W), ".", "<U1")
pat = [".3333.",
       "399993",
       "399963",
       "366663",
       ".3333."]
for j, r in enumerate(pat):
    for i, ch in enumerate(r):
        if ch != ".":
            hand[HAND_Y + j, HAND_X + i] = ch
save("think_hand", hand)
print("ok")
