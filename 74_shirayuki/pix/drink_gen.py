"""drink 用のパッチ(patches/drink_*.txt)を作る。
uv run --no-project --with numpy drink_gen.py
- drink_clear: 元の腕・手(s S n N)と、腕に隠れていた裾の端を消し、胴の左右に輪郭を足す(push_gen.py と同じ)
- drink_armF_K / drink_armN_K: 肩から肘・手首へ曲げた腕(K=1..6)。肘は肩・手首から逆運動学で決める
- drink_mug_K: マグカップ(白 b・影 8・縁 3、コーヒーは茶系の色が表に無いので '3')。コマ 4 だけ傾ける
- drink_handF_K / drink_handN_K: カップの左右を持つ手
座標は元の絵のまま(grow なし)
"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
rows = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base, reg = rows("base.txt"), rows("regions.txt")
H, W = base.shape
PATCH = HERE / "patches"


def save(name, g):
    (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")


# ---------- 腕を消す(push_gen.py と同じ) ----------
clear = np.full((H, W), ".", "<U1")
arm = np.isin(reg, list("sSnN"))
clear[arm] = "_"
cs = np.nonzero(reg[50] == "c")[0]
cl, cr = cs.min(), cs.max()
for y in range(51, 55):
    for x in range(W):
        if reg[y, x] == "k" and (x < cl or x > cr):
            clear[y, x] = "_"
for y in range(24, 55):
    xs = [x for x in range(W) if reg[y, x] in "cpkw" and clear[y, x] != "_"]
    if not xs:
        continue
    if y >= 24 and (arm[y, :cl].any() or y >= 51):
        clear[y, min(xs)] = "2"
    if y >= 28 and (arm[y, cr + 1:].any() or y >= 51):
        clear[y, max(xs)] = "2"
save("drink_clear", clear)

# ---------- コマごとの姿勢 ----------
MX = 17                                  # カップの左端の列(口 = 列 19〜20 の真下〜口)
MY = [44, 35, 26, 17, 27, 36]            # カップの上端の行。腹 → 胸 → あご下 → 口(傾ける)→ 下ろす
TILT = [0, 0, 0, 1, 0, 0]
SHF, SHN = (8.0, 29.0), (25.0, 29.0)     # 肩(奥=画像の左、手前=右)
L1, L2 = 15.0, 16.0                      # 上腕・前腕の長さ

MUG = [".3333.",
       "3b33b3",
       "3bbbb3",
       "3bbb83",
       "3bb883",
       ".3333."]
MUGT = ["..3333.",
        ".3b33b3",
        ".3bbbb3",
        "3bbb883",
        "3bb8883",
        ".33333."]
HAND = [".333.",
        "39993",
        "39993",
        "39963",
        "36663",
        ".333."]


def elbow(s, w, side):
    """肩 s・手首 w から、肘(下側の解)を求める。side=-1 は奥(左)、+1 は手前(右)で、外へ少し膨らませる"""
    s, w = np.array(s), np.array(w)
    d = np.linalg.norm(w - s)
    d = min(d, L1 + L2 - 0.5)
    a = (L1 ** 2 - L2 ** 2 + d ** 2) / (2 * d)
    h = np.sqrt(max(L1 ** 2 - a ** 2, 0.0))
    u = (w - s) / max(np.linalg.norm(w - s), 1e-6)
    p = s + u * a
    perp = np.array([-u[1], u[0]])
    cands = [p + perp * h, p - perp * h]
    e = max(cands, key=lambda c: c[1] + side * c[0] * 0.2)   # 下で、外側寄りの解
    return e


def seg_mask(a, b, r, shape):
    m = np.zeros(shape, bool)
    a, b = np.array(a, float), np.array(b, float)
    ab = b - a
    L2_ = max(ab @ ab, 1e-9)
    for y in range(shape[0]):
        for x in range(shape[1]):
            t = np.clip(((np.array([x, y]) - a) @ ab) / L2_, 0, 1)
            if np.linalg.norm(np.array([x, y]) - (a + t * ab)) <= r:
                m[y, x] = True
    return m


def paint(g, m, a, b, fill, outline, shade, cuff=False):
    h, w = m.shape
    def out(y, x):
        return not (0 <= y < h and 0 <= x < w and m[y, x])
    ab = np.array(b, float) - np.array(a, float)
    L2_ = max(ab @ ab, 1e-9)
    for y in range(h):
        for x in range(w):
            if not m[y, x]:
                continue
            if out(y - 1, x) or out(y + 1, x) or out(y, x - 1) or out(y, x + 1):
                g[y, x] = outline
            else:
                g[y, x] = shade if (out(y + 2, x) or out(y, x + 2)) and (out(y + 1, x) is False) and False else fill
    # 影: 輪郭の 1 つ内側の下と右
    for y in range(h):
        for x in range(w):
            if m[y, x] and g[y, x] == fill:
                if (y + 1 < h and m[y + 1, x] and g[y + 1, x] == outline and out(y + 2, x)) or \
                   (x + 1 < w and m[y, x + 1] and g[y, x + 1] == outline and out(y, x + 2)):
                    g[y, x] = shade
    if cuff:   # 手首側の袖口(白)
        for y in range(h):
            for x in range(w):
                if m[y, x] and g[y, x] in (fill, shade):
                    t = ((np.array([x, y]) - np.array(a)) @ ab) / L2_
                    if t > 0.82:
                        g[y, x] = "b" if g[y, x] == fill else "8"


def draw_limb(sh, el, wr, fill="7", outline="2", shade="4"):
    g = np.full((H, W), ".", "<U1")
    m1 = seg_mask(sh, el, 2.5, (H, W))
    paint(g, m1, sh, el, fill, outline, shade)
    # 肩のてっぺんは輪郭を描かない(胴につながる): 肩より上 2 行の輪郭は残す
    m2 = seg_mask(el, wr, 2.5, (H, W))
    g2 = np.full((H, W), ".", "<U1")
    paint(g2, m2, el, wr, fill, outline, shade, cuff=True)
    g[m2] = g2[m2]
    return g


def put_pat(g, pat, x0, y0):
    for j, r in enumerate(pat):
        for i, ch in enumerate(r):
            if ch != "." and 0 <= y0 + j < H and 0 <= x0 + i < W:
                g[y0 + j, x0 + i] = ch


if __name__ == "__main__":
    for k in range(6):
        my, t = MY[k], TILT[k]
        mug = np.full((H, W), ".", "<U1")
        put_pat(mug, MUGT if t else MUG, MX, my)
        hy = my + 4
        hxF, hxN = MX - 4, MX + 5
        handF = np.full((H, W), ".", "<U1"); handN = np.full((H, W), ".", "<U1")
        put_pat(handF, HAND, hxF, hy); put_pat(handN, HAND, hxN, hy)
        wrF, wrN = (hxF + 2, hy + 4), (hxN + 2, hy + 4)
        elF, elN = elbow(SHF, wrF, -1), elbow(SHN, wrN, +1)
        save(f"drink_armF_{k+1}", draw_limb(SHF, elF, wrF))
        save(f"drink_armN_{k+1}", draw_limb(SHN, elN, wrN))
        save(f"drink_mug_{k+1}", mug)
        save(f"drink_handF_{k+1}", handF)
        save(f"drink_handN_{k+1}", handN)
    print("ok")
