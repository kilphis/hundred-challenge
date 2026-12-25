"""walk 用の脚の絵(patches/walk_leg_N.txt と walk_shoe_N.txt)を、元の脚から作る。
uv run --no-project --with numpy walk_gen.py
元の脚(腰の下 y=68 から靴まで)を、足首に向けてずらし(shear)、持ち上げた分だけ脛を縮めて貼り直す。
"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
rows = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base, reg = rows("base.txt"), rows("regions.txt")
H, W = base.shape
TOP, GROUND = 68, 95          # 脚の絵を描き替える最初の行 / 接地する足の裏の行
SPLIT = 17                    # これ以下が画像の左の脚、これより右が右の脚

# 元の脚の切り出し(左右の脚ごとに、行ごとの (x, 文字, 靴か) の一覧)
def src_leg(xmin, xmax):
    shoe_rows = [y for y in range(TOP, H) if (reg[y, xmin:xmax + 1] == "o").any()]
    st, sb = min(shoe_rows), max(shoe_rows)
    leg = {y: [(x, base[y, x], reg[y, x] == "o") for x in range(xmin, xmax + 1) if base[y, x] != "."] for y in range(TOP, sb + 1)}
    return st, sb, leg

L = src_leg(0, SPLIT)
R = src_leg(SPLIT + 1, W - 1)

def pose(leg, dx, h):
    """leg=(shoe_top, shoe_bottom, rows)。足首を dx ずらし、足を h 行持ち上げる。接地の足の裏は GROUND に置く。
    返す: {y: {x: (文字, 靴か)}}"""
    st, sb, rows_ = leg
    shoe_h = sb - st + 1
    out_st = GROUND - h - shoe_h + 1       # 靴の上の行
    shin_n_out = out_st - TOP
    shin_n_src = st - TOP
    out = {}
    for i in range(shin_n_out):
        y = TOP + i
        sy = TOP + min(shin_n_src - 1, int(i * shin_n_src / shin_n_out))   # 脛の行を最近傍で伸び縮み
        s = round(dx * (i + 1) / (shin_n_out + 1))                          # 腰で 0、足首で dx
        for x, ch, _ in rows_[sy]:
            out.setdefault(y, {})[x + s] = (ch, False)
    for k in range(shoe_h):
        y, sy = out_st + k, st + k
        for x, ch, sh in rows_[sy]:
            out.setdefault(y, {})[x + dx] = (ch, sh)
    return out

def write(n, legs):
    """legs: 手前に描く順の pose のリスト。貼る絵(脚)と靴だけの絵を書く"""
    leg = [["_"] * W for _ in range(H - TOP)]
    shoe = [["."] * W for _ in range(H - TOP)]
    for pz in legs:
        for y, d in pz.items():
            for x, (ch, sh) in d.items():
                if 0 <= x < W:
                    leg[y - TOP][x] = ch
                    shoe[y - TOP][x] = ch if sh else "."
    Wp = W
    (HERE / "patches" / f"walk_leg_{n}.txt").write_text("\n".join("".join(r) for r in leg) + "\n")
    (HERE / "patches" / f"walk_shoe_{n}.txt").write_text("\n".join("".join(r) for r in shoe) + "\n")

# 8 コマ。(右の脚の dx, 持ち上げ h), (左の脚の dx, 持ち上げ h)
# 右の脚が先に前へ出る(接地)。左の脚は半周遅れ
CYC = [(3, 0), (2, 0), (0, 0), (-2, 0), (-3, 1), (-2, 3), (1, 4), (3, 2)]
if __name__ == "__main__":
    for n in range(8):
        r = CYC[n]
        l = CYC[(n + 4) % 8]
        pr, pl = pose(R, *r), pose(L, *l)
        order = [pr, pl] if r[1] > l[1] else [pl, pr]   # 高く上げた脚を手前(あとから描く)
        write(n + 1, order)
    print("ok")
