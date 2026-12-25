"""run 用の脚の絵(patches/run_leg_N.txt と run_shoe_N.txt)を作る。walk_gen.py の pose() を読み込んで使う(walk_gen は変更しない)。
uv run --no-project --with numpy run_gen.py
6 コマ: 1 右足接地 / 2 右足で蹴る・左ひざ上げ / 3 抜重(右が後ろ・左が前、両足が浮く) / 4〜6 は左右入れ替え
"""
from pathlib import Path
import numpy as np
import walk_gen as wg

HERE = Path(__file__).parent
GROW_R = 5                       # run.toml の grow の右の値。靴先が前へ 6px 出るので右に足す
W = wg.W + GROW_R
H = wg.H
TOP = wg.TOP

# 右の脚の (足首のずれ dx, 持ち上げ h)。左の脚は 3 コマ遅れ
CYC_R = [(5, 0), (0, 0), (-6, 6), (-5, 4), (2, 7), (6, 3)]

def write(n, legs):
    leg = [["_"] * W for _ in range(H - TOP)]
    shoe = [["."] * W for _ in range(H - TOP)]
    for pz in legs:
        for y, d in pz.items():
            for x, (ch, sh) in d.items():
                if 0 <= x < W:
                    leg[y - TOP][x] = ch
                    shoe[y - TOP][x] = ch if sh else "."
    (HERE / "patches" / f"run_leg_{n}.txt").write_text("\n".join("".join(r) for r in leg) + "\n")
    (HERE / "patches" / f"run_shoe_{n}.txt").write_text("\n".join("".join(r) for r in shoe) + "\n")

if __name__ == "__main__":
    for n in range(6):
        r = CYC_R[n]
        l = CYC_R[(n + 3) % 6]
        pr, pl = wg.pose(wg.R, *r), wg.pose(wg.L, *l)
        order = [pr, pl] if r[1] > l[1] else [pl, pr]
        write(n + 1, order)
    print("ok")
