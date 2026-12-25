"""step 用の脚のパッチ(patches/step_leg_N.txt, step_shoe_N.txt)を作る。
uv run --no-project --with numpy step_gen.py
walk_gen.py の元の脚(L=画像の左, R=画像の右=前に出す脚)を、足の裏の行 sole・足首のずれ dx・膝の出 knee で貼り直す。
sole が小さいほど足が高い(靴の高さは変えず、脛を縮める)。walk_gen / push_gen は変更しない。
"""
from pathlib import Path
import numpy as np
import walk_gen as wg

HERE = Path(__file__).parent
GROW_R = 6                       # step.toml の grow の右の値
W = wg.W + GROW_R
H, TOP = wg.H, wg.TOP

def pose(leg, sole, dx, knee):
    st, sb, rows_ = leg
    shoe_h = sb - st + 1
    out_st = sole - shoe_h + 1
    n_out, n_src = out_st - TOP, st - TOP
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

def write(n, poses):
    leg = [["_"] * W for _ in range(H - TOP)]
    shoe = [["."] * W for _ in range(H - TOP)]
    for pz in poses:
        for y, d in pz.items():
            for x, (ch, sh) in d.items():
                if 0 <= x < W and 0 <= y < H:
                    leg[y - TOP][x] = ch
                    shoe[y - TOP][x] = ch if sh else "."
    for name, g in ((f"step_leg_{n}", leg), (f"step_shoe_{n}", shoe)):
        (HERE / "patches" / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")

# 段の高さ 10。足の裏の行: 地面 95、段の上面 85(F2〜F3 の絵の中)。F4 以降は Godot が絵を 10 上げるので、段の上は 95。
# (右脚 sole,dx,knee) / (左脚 sole,dx,knee)
CYC = [
    ((95, 0, 0),  (95, 0, 0)),     # 1 立つ
    ((89, 2, 3),  (95, 0, 0)),     # 2 右ひざを上げる
    ((85, 5, 3),  (95, 0, 0)),     # 3 右足を段に乗せる(段の上面 85)
    ((95, 4, 1),  (90, -4, 0)),    # 4 押し上げる(右足は段の上=95、左足は後ろで浮く)
    ((95, 3, 0),  (92, -1, 2)),    # 5 左足を引き寄せる
    ((95, 0, 0),  (95, 0, 0)),     # 6 立つ(基準に戻る)
]
if __name__ == "__main__":
    for n, (r, l) in enumerate(CYC, 1):
        pr, pl = pose(wg.R, *r), pose(wg.L, *l)
        order = [pl, pr] if r[0] < l[0] else [pr, pl]     # 高く上げた脚を手前に描く
        write(n, order)
    print("ok")
