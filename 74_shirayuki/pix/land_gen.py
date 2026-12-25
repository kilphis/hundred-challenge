"""land(着地)用のパッチ(patches/land_*.txt)と anims/land.toml を作る。
uv run --no-project --with pillow --with numpy land_gen.py
座標は grow 後(GX, GY を足した大きさ)。パッチはすべて絵全体の大きさで、(0, 0) に貼る。
- land_clear_N:   元の腕・手(s S n N)と、腕に隠れていた裾の端を消し、胴の左右に輪郭を足す(体の上下に合わせてずらす)
- land_armL/R_N, land_handL/R_N: 肩から手へまっすぐ伸ばした腕と拳(空中のコマ)
- land_leg_N / land_shoe_N: 脚。腰から上と一緒に上下し、足首までの脛を伸ばす/縮める。膝は前(右)へ、足先は後ろへ
toml もここで書く(コマの表 FRAMES が唯一の元)。最後に髪先(t, T)の動きだけ、体に対して 1px 以内かを自分で確かめる。
"""
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "tools" / "pixkit"))
import core  # noqa: E402

PATCH = HERE / "patches"
base0, reg0 = core.read_grid(HERE / "base.txt"), core.read_grid(HERE / "regions.txt")
H0, W0 = base0.shape
GX, GY = 3, 0                            # grow = [GX, GY, GX, 0]
W, H = W0 + 2 * GX, H0 + GY
pad = lambda g: np.pad(g, ((GY, 0), (GX, GX)), constant_values=".")
base, reg = pad(base0), pad(reg0)
CFG = core.parts()
GROUND = 95 + GY
UPPER = set("htTfepcsSknNw")             # 腰から上。脚の絵はここを上書きしない
HEAD = set("hteTfp")                     # 腕はここを上書きしない(頭・髪・首の物の後ろに回る)

# ---------- コマの表 ----------
# y: 体(腰から上)の上下。+ が下。lag: 髪先・ヘッドホンが体に遅れる量(+ は下に残る)。コマごとの変化は 1px まで
# foot: 足の裏の高さ(0 = 地面、- が上)。脛の長さは y と foot の差で決まる(dL = foot - y)
# knee: 膝を前(右)へ出す量(左脚, 右脚)。ankle: 足首を左右へずらす量(- は後ろ)。toes: 靴を縦に伸ばす行数(足先を下へ)
# arms: None なら元の腕のまま。((左手 x, y), (右手 x, y)) は元の絵の座標(体の上下は y に足される)
FRAMES = [
    dict(name="接地(足を伸ばす・腕は横)", y=0, lag=-1, foot=0, knee=(0, 0), ankle=(0, 0), toes=1, arms=((1, 28), (33, 28)), hold=1, air=False),
    dict(name="沈み始め(膝が前へ・腕が下がる)", y=1, lag=-1, foot=0, knee=(1, 1), ankle=(0, 0), toes=0, arms=((1, 36), (33, 36)), hold=1, air=False),
    dict(name="いちばん沈む(膝を曲げる)", y=2, lag=-1, foot=0, knee=(3, 2), ankle=(0, 0), toes=0, arms=((2, 43), (32, 43)), hold=2, air=False),
    dict(name="戻り始め", y=1, lag=0, foot=0, knee=(1, 1), ankle=(0, 0), toes=0, arms=None, hold=1, air=False),
    dict(name="立ち姿に戻る", y=0, lag=1, foot=0, knee=(0, 0), ankle=(0, 0), toes=0, arms=None, hold=2, air=False),
]
FPS = 8


def save(name, g):
    (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")


def blank(fill="."):
    return np.full((H, W), fill, "<U1")


# ---------- 腕と拳 ----------
FIST = [".333.",
        "39993",
        "39693",
        "36663",
        ".333."]
LEFT = dict(sx=6.5, outline="1", fill="4", shade="1")
RIGHT = dict(sx=28.5, outline="2", fill="7", shade="4")
SHOULDER_Y = 30
R_ARM = 2.6                              # 腕の半径(幅 5 ドット)


def draw_arm(arm, hand, a, hx, hy, off_y, state_reg):
    """肩 (sx, 30) から手 (hx, hy) へ、太さ 5 の腕。arm と hand のパッチ(絵全体)に描く。off_y は体の上下"""
    px, py = a["sx"] + GX, SHOULDER_Y + GY + off_y
    qx, qy = hx + GX, hy + GY + off_y
    d = np.array([qx - px, qy - py], float)
    L = np.hypot(*d)
    u = d / L
    ex, ey = qx - u[0] * 1.5, qy - u[1] * 1.5      # 拳の下に隠れる分だけ縮める
    yy, xx = np.mgrid[0:H, 0:W]
    ax, ay = ex - px, ey - py
    seg2 = ax * ax + ay * ay
    t = np.clip(((xx - px) * ax + (yy - py) * ay) / seg2, 0, 1)
    dist = np.hypot(xx - (px + t * ax), yy - (py + t * ay))
    mask = dist <= R_ARM
    mask &= ~np.isin(state_reg, list(HEAD))
    pm = np.pad(mask, 1)
    inner = pm[1:-1, 1:-1]
    boundary = inner & ~(pm[:-2, 1:-1] & pm[2:, 1:-1] & pm[1:-1, :-2] & pm[1:-1, 2:])
    shade = inner & ~boundary & (np.roll(boundary, -1, 1) | np.roll(boundary, -1, 0))
    # 手首から先の袖口(白いシャツ)
    along = np.hypot(xx - qx, yy - qy)
    cuff = inner & ~boundary & (along >= 3.0) & (along < 5.0)
    for y, x in zip(*np.nonzero(mask)):
        ch = a["outline"] if boundary[y, x] else (a["shade"] if shade[y, x] else a["fill"])
        if cuff[y, x]:
            ch = "8" if shade[y, x] else "b"
        arm[y, x] = ch
    cx, cy = int(round(qx)), int(round(qy))
    for j, r in enumerate(FIST):
        for i, ch in enumerate(r):
            if ch != "." and 0 <= cy - 2 + j < H and 0 <= cx - 2 + i < W:
                hand[cy - 2 + j, cx - 2 + i] = ch


def make_clear(state_reg, off):
    """元の腕を消し、裾の端を切り、胴の左右に輪郭を足す。off は体が動いた分も含めた行の足し。"""
    clear = blank()
    arm = np.isin(state_reg, list("sSnN"))
    clear[arm] = "_"
    cs = np.nonzero(state_reg[50 + GY + off] == "c")[0]
    cl, cr = cs.min(), cs.max()
    for y in range(51 + GY + off, 55 + GY + off):
        for x in range(W):
            if state_reg[y, x] == "k" and (x < cl or x > cr):
                clear[y, x] = "_"
    for y in range(24 + GY + off, 55 + GY + off):
        xs = [x for x in range(W) if state_reg[y, x] in "cpkw" and clear[y, x] != "_"]
        if not xs:
            continue
        if arm[y, :cl].any() or y >= 51 + GY + off:
            clear[y, min(xs)] = "2"
        if arm[y, cr + 1:].any() or y >= 51 + GY + off:
            clear[y, max(xs)] = "2"
    return clear


# ---------- 脚 ----------
SPLIT = 17 + GX
SRC_TOP = 55 + GY


def src_leg(xmin, xmax):
    """脚の元の絵: (靴の上の行, 靴の下の行, {行: [(x, 文字, 靴か)]})。ジーンズ(j)と靴(o)だけ"""
    shoe_rows = [y for y in range(SRC_TOP, H) if (reg[y, xmin:xmax + 1] == "o").any()]
    st, sb = min(shoe_rows), max(shoe_rows)
    rows_ = {y: [(x, base[y, x], reg[y, x] == "o") for x in range(xmin, xmax + 1)
                 if reg[y, x] in "jo"] for y in range(SRC_TOP, sb + 1)}
    return st, sb, rows_


LEGL, LEGR = src_leg(0, SPLIT), src_leg(SPLIT + 1, W - 1)


def pose(leg, off, foot, dx, knee, toes):
    """腰の高さ(55 + off)から足の裏(元の底 + foot)まで、脛を伸び縮みさせて貼り直す。
    足首を dx ずらし(腰で 0)、膝を knee だけ前へ。toes 行だけ靴を縦に伸ばす。返す: {y: {x: (文字, 靴か)}}"""
    st, sb, rows_ = leg
    shoe_h = sb - st + 1
    out_h = shoe_h + toes
    out_sb = sb + foot
    out_st = out_sb - out_h + 1
    top = SRC_TOP + off
    n_out, n_src = out_st - top, st - SRC_TOP
    assert n_out > 0, (n_out, off, foot)
    out = {}
    for i in range(n_out):
        y = top + i
        sy = SRC_TOP + min(n_src - 1, int(i * n_src / n_out))
        u = (i + 1) / (n_out + 1)
        s = round(dx * u + knee * np.sin(np.pi * u))
        for x, ch, _ in rows_[sy]:
            out.setdefault(y, {})[x + s] = (ch, False)
    for k in range(out_h):
        y = out_st + k
        sy = st + min(shoe_h - 1, int(k * shoe_h / out_h))
        for x, ch, sh in rows_[sy]:
            out.setdefault(y, {})[x + dx] = (ch, sh)
    return out


def make_legs(state_col, state_reg, fr):
    leg, shoe = blank(), blank()
    orig = np.isin(state_reg, list("jo"))
    leg[orig] = "_"
    poses = [pose(LEGL, fr["y"], fr["foot"], fr["ankle"][0], fr["knee"][0], fr["toes"]),
             pose(LEGR, fr["y"], fr["foot"], fr["ankle"][1], fr["knee"][1], fr["toes"])]
    for pz in poses:
        for y, d in pz.items():
            for x, (ch, sh) in d.items():
                if 0 <= x < W and 0 <= y < H and state_reg[y, x] not in UPPER:
                    leg[y, x] = ch
                    shoe[y, x] = ch if sh else "."
    return leg, shoe


# ---------- コマを組む ----------
def frame_ops(n, fr, state_fn):
    """コマ n(1 始まり)の ops を文字列の一覧で返し、パッチも書く。state_fn(ops) = その ops まで焼いた (col, reg)"""
    y, ops = fr["y"], []
    ops.append(f'{{ move = "upper", dy = {y}, fill = "clear" }}')
    if fr["lag"]:
        ops.append(f'{{ move = "tTp", dy = {fr["lag"]} }}')
    if fr.get("backhands"):
        ops.append('{ move = "nN", dx = -1, dy = 1, fill = "clear" }')
    off = y + (1 if fr.get("backhands") else 0) * 0
    if fr["arms"]:
        col, rg = state_fn(ops)
        save(f"land_clear_{n}", make_clear(rg, y))
        ops.append(f'{{ patch = "land_clear_{n}", x = 0, y = 0 }}')
        col, rg = state_fn(ops)
        for tag, a, (hx, hy), r_arm, r_hand in (("L", LEFT, fr["arms"][0], "s", "n"), ("R", RIGHT, fr["arms"][1], "S", "N")):
            arm, hand = blank(), blank()
            draw_arm(arm, hand, a, hx, hy, y, rg)
            save(f"land_arm{tag}_{n}", arm)
            save(f"land_hand{tag}_{n}", hand)
            ops.append(f'{{ patch = "land_arm{tag}_{n}", x = 0, y = 0, region = "{r_arm}" }}')
            ops.append(f'{{ patch = "land_hand{tag}_{n}", x = 0, y = 0, region = "{r_hand}" }}')
    col, rg = state_fn(ops)
    leg, shoe = make_legs(col, rg, fr)
    save(f"land_leg_{n}", leg)
    save(f"land_shoe_{n}", shoe)
    ops.append(f'{{ patch = "land_leg_{n}", x = 0, y = 0, region = "j" }}')
    ops.append(f'{{ patch = "land_shoe_{n}", x = 0, y = 0, region = "o" }}')
    return ops


def parse_ops(strs):
    import tomllib
    return tomllib.loads("ops = [" + ",".join(strs) + "]")["ops"]


HEADER = """# 着地 5 コマ(右向き、1 回きり。ループしない)。接地 → 沈み始め → いちばん沈む → 戻り始め → 立ち姿
# 体(腰から上 = upper)の上下(+ が下): 0 → 1 → 2 → 1 → 0。沈みは 2px、隣のコマとの差は 1px ずつ。止める時間 1:1:2:1:2(いちばん沈むを長く = 重さ)
#   足の裏は全コマで地面の行(foot = 0)。脛は land_gen.py の pose で伸び縮みさせ、膝を前へ(1 → 3 → 1px)出す
# 髪先(t,T)とヘッドホン(p)は体に 1 コマ遅れる: 体が下がる間は上に残り(-1)、戻るときは下に残る(+1)。コマごとの変化は 1px まで(-1,-1,-1,0,+1)
# 腕: 接地で横へ(ジャンプ最後の姿勢の続き)→ 下がりながら体の横へ → 元の腕。手は肩から手へまっすぐ描く
# 検査(外したもの):
#   [先端] を外した: 腕を横から体の横へ下ろすあいだ、手(n,N)が 1 コマに 7〜8px 動くため(腕を下げる動きそのもの)。
#          代わりに land_gen.py が髪先(t,T)だけを体に対して 1px 以内かを自分で確かめる
#   [体] [止める] [地面] [色] [部位] は外していない(足の裏は全コマ地面の行)
# パッチは land_gen.py(pix/ 直下)が作る。toml もそこから書き出すので、直すときは land_gen.py の FRAMES を直す
skip = ["先端"]
grow = [%d, %d, %d, 0]    # 腕が横へ出るので左右に %dpx(上へは足さない)
fps = %d
guides = { eye = %d, waist = %d }
""" % (GX, GY, GX, GX, FPS, 13 + GY, 56 + GY)


def main():
    base_ops = []
    out = [HEADER]
    frame_ops_all = []
    for n, fr in enumerate(FRAMES, 1):
        def state_fn(ops, _base_col=base, _base_reg=reg):
            return core.build(_base_col, _base_reg, parse_ops(ops), CFG)
        ops = frame_ops(n, fr, state_fn)
        frame_ops_all.append(ops)
        out.append(f"# {n}: {fr['name']}")
        out.append("[[frame]]")
        out.append(f"hold = {fr['hold']}")
        if fr["air"]:
            out.append("air = true")
        out.append("ops = [\n  " + ",\n  ".join(ops) + "\n]\n")
    (HERE / "anims" / "land.toml").write_text("\n".join(out))

    # 髪先(t,T)が体に対して 1px 以内か
    sys.path.insert(0, str(HERE.parent / "tools" / "pixkit"))
    import bake
    frames = [core.build(base, reg, parse_ops(ops), CFG) for ops in frame_ops_all]
    names = [f"{i + 1}" + (" (空中)" if f["air"] else "") for i, f in enumerate(FRAMES)]
    cfg = dict(CFG)
    cfg["groups"] = {**CFG["groups"], "tips": "tT"}
    cfg["check"] = {**CFG["check"], "max_body": 1}
    msgs = [m for m in bake.lint(frames, cfg, GROUND, names) if m.startswith("[先端]") and "(継ぎ目)" not in m]  # 1 回きりなので 5→1 の継ぎ目は見ない
    print("髪先(t,T)の検査:", "通った" if not msgs else msgs)


if __name__ == "__main__":
    main()
