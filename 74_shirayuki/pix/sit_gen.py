"""sit 用のパッチ(patches/sit_*.txt)を作る。
uv run --no-project --with numpy sit_gen.py
- sit_clear: 元の脚・靴(j と o)を全部消す(腰から上は toml の move で下げる)
- sit_leg_N / sit_shoe_N: 座った脚(太ももは右へ水平、すねは下へ)と靴。N はコマの番号
  脚はジーンズの色 0(輪郭)・1(影)・2(本体)で組む。靴の形は元の絵の奥の脚(右の脚)の靴をそのまま写す
  手前の脚 = 画像の左の脚(元の絵でも靴が 2 行低い)。座っても同じ向きにして、奥の脚を 2 行高く・右へ 1 だけずらす
"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
rows = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base, reg = rows("base.txt"), rows("regions.txt")
H, W = base.shape
GROW_R = 10
WW = W + GROW_R
PATCH = HERE / "patches"
D = 12                      # 腰から上を下げる量(toml の move と同じ値)

def save(name, g):
    (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")

# ---------- 消す絵: 元の脚と靴(j と o)。腰の高さ 55 行の裾の端の j(2 ドット)も含む ----------
clear = np.full((H, W), ".", "<U1")
clear[np.isin(reg, list("jo"))] = "_"
save("sit_clear", clear)

# ---------- 靴の型紙: 元の絵の右の脚(奥)の靴まわり 行 87〜93・列 18〜30 ----------
TY0, TY1, TX0, TX1 = 87, 93, 18, 30
CUT = 27        # つま先上げ: 型紙の列 27 以降を 1 行持ち上げる

def template(dx, dy, lift):
    cells = []   # (y, x, 文字, 靴か)
    for ty in range(TY0, TY1 + 1):
        for tx in range(TX0, TX1 + 1):
            ch = base[ty, tx]
            if ch == ".":
                continue
            y = ty + dy - (1 if lift and tx >= CUT else 0)
            cells.append((y, tx + dx, ch, reg[ty, tx] == "o"))
    return cells

# ---------- 脚 ----------
def leg(thigh_rows, thigh_x, shin_rows, shin_x, tmpl, tag_corner=True, crease=None):
    """マスクと文字を返す。太もも=水平の帯、すね=下の帯。tmpl は靴の型紙のセル"""
    y0, y1 = thigh_rows
    x0, x1 = thigh_x
    s0, s1 = shin_rows
    xs0, xs1 = shin_x
    mask = np.zeros((H, WW), bool)
    mask[y0:y1 + 1, x0:x1 + 1] = True
    mask[s0:s1 + 1, xs0:xs1 + 1] = True
    if tag_corner:
        mask[y0, x1] = False            # 膝の前上の角を丸める
    solid = mask.copy()
    for y, x, ch, sh in tmpl:
        solid[y, x] = True
    out = np.full((H, WW), ".", "<U1")
    for y, x in zip(*np.nonzero(mask)):
        edge = False
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            yy, xx = y + dy, x + dx
            if not (0 <= yy < H and 0 <= xx < WW) or not solid[yy, xx]:
                edge = True
        out[y, x] = "0" if edge else "2"
    # 影: 太ももの下の縁の 1 つ上(すねより左の、下が空いている所だけ)、すねは左の縁の 1 つ右
    for y, x in zip(*np.nonzero(mask)):
        if out[y, x] != "2":
            continue
        if y == y1 - 1 and x0 < x < xs0:
            out[y, x] = "1"
        if y >= s0 and x == xs0 + 1:
            out[y, x] = "1"
        if y >= s0 + 2 and x == xs0 + 2 and y % 3 == 0:
            out[y, x] = "1"      # すねの影に少しだけ揺らぎ(元の脚の「11」の混ざり方)
    if crease:                    # 腰とのつなぎ目: 太ももの上の縁は輪郭にせず影の 1 本にする
        for x in range(crease[0], crease[1] + 1):
            if out[y0, x] == "0":
                out[y0, x] = "1"
    return out

def hip_block():
    """腰(ジーンズの上 2 行)。元の絵の 56・57 行の j のドットを D 下へ写す"""
    out = np.full((H, WW), ".", "<U1")
    for y in (56, 57):
        for x in range(W):
            if reg[y, x] == "j":
                out[y + D, x] = base[y, x]
    # 裾(55 行)の右端 2 ドットの j。座っても裾の端の輪郭として残す
    for x in range(W):
        if reg[55, x] == "j":
            out[55 + D, x] = base[55, x]
    return out

def compose(layers):
    g = np.full((H, WW), ".", "<U1")
    for layer in layers:
        m = layer != "."
        g[m] = layer[m]
    return g

def build(n, lift_far, lift_near):
    far_t = template(12, 0, lift_far)
    near_t = template(2, 2, lift_near)
    far = leg((68, 76), (17, 38), (77, 86), (30, 38), far_t)
    near = leg((70, 78), (8, 28), (79, 88), (20, 28), near_t, crease=(9, 26))
    def stamp(layer, tmpl):
        for y, x, ch, sh in tmpl:
            layer[y, x] = ch
        return layer
    far = stamp(far, far_t)
    near = stamp(near, near_t)
    legs = compose([far, hip_block(), near])
    # 靴だけの絵(region o): 型紙の o のドット。手前の脚が奥の脚の上に来る
    shoe = np.full((H, WW), ".", "<U1")
    for tmpl in (far_t, near_t):
        for y, x, ch, sh in tmpl:
            if sh:
                shoe[y, x] = ch
    # 手前の脚の靴が奥のすねを隠す所は、型紙の j のドット(靴の上の縁)が奥の靴を上書きしたまま o にならない。そのまま
    # 腰より上のドットは触らない
    legs[:55 + D] = "."
    save(f"sit_leg_{n}", legs)
    save(f"sit_shoe_{n}", shoe)

# 6 コマ。つま先上げは奥(2・3)→ 手前(5・6)
LIFTS = {1: (0, 0), 2: (1, 0), 3: (1, 0), 4: (0, 0), 5: (0, 1), 6: (0, 1)}
if __name__ == "__main__":
    for n, (lf, ln) in LIFTS.items():
        build(n, lf, ln)
    print("ok")
