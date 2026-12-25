"""jump(ジャンプ)用のパッチ(patches/jump_*.txt)と anims/jump.toml を作る。
uv run --no-project --with pillow --with numpy jump_gen.py
座標は grow 後(GX, GY を足した大きさ)。パッチはすべて絵全体の大きさで、(0, 0) に貼る。
- jump_clear_N:   元の腕・手(s S n N)と、腕に隠れていた裾の端を消し、胴の左右に輪郭を足す(体の上下に合わせてずらす)
- jump_armL/R_N, jump_handL/R_N: 肩から手へまっすぐ伸ばした腕と拳(空中のコマ)
- jump_leg_N / jump_shoe_N: 脚。腰から上と一緒に上下し、足首までの脛を伸ばす/縮める。膝は前(右)へ、足先は後ろへ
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
GX, GY = 3, 14                           # grow = [GX, GY, GX, 0]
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
    dict(name="しゃがむ(1)", y=1, lag=-1, foot=0, knee=(1, 1), ankle=(0, 0), toes=0, arms=None, hold=1, air=False),
    dict(name="しゃがむ(2) 腕を後ろへ", y=2, lag=-1, foot=0, knee=(2, 2), ankle=(0, 0), toes=0, arms=None, backhands=True, hold=2, air=False),
    dict(name="踏み切る(足先で蹴って伸びる)", y=-2, lag=0, foot=0, knee=(0, 0), ankle=(0, 0), toes=0, arms=((1, 27), (33, 27)), hold=1, air=False),
    dict(name="上昇(脚が後ろに伸びる)", y=-6, lag=1, foot=-4, knee=(0, 0), ankle=(-1, -1), toes=1, arms=((1, 15), (33, 15)), hold=1, air=True),
    dict(name="頂点(腕を上げ膝を曲げる)", y=-8, lag=0, foot=-11, knee=(2, 2), ankle=(-2, -2), toes=0, arms=((2, 2), (32, 2)), hold=2, air=True),
    dict(name="下降(1)", y=-7, lag=-1, foot=-9, knee=(1, 2), ankle=(-1, -1), toes=0, arms=((1, 10), (33, 10)), hold=1, air=True),
    dict(name="下降(2)", y=-5, lag=-1, foot=-5, knee=(1, 1), ankle=(0, 0), toes=0, arms=((1, 20), (33, 20)), hold=1, air=True),
    dict(name="着地直前(足先を下へ)", y=-3, lag=-1, foot=-1, knee=(0, 0), ankle=(0, 0), toes=2, arms=((1, 28), (33, 28)), hold=1, air=True),
]
FPS = 10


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
        save(f"jump_clear_{n}", make_clear(rg, y))
        ops.append(f'{{ patch = "jump_clear_{n}", x = 0, y = 0 }}')
        col, rg = state_fn(ops)
        for tag, a, (hx, hy), r_arm, r_hand in (("L", LEFT, fr["arms"][0], "s", "n"), ("R", RIGHT, fr["arms"][1], "S", "N")):
            arm, hand = blank(), blank()
            draw_arm(arm, hand, a, hx, hy, y, rg)
            save(f"jump_arm{tag}_{n}", arm)
            save(f"jump_hand{tag}_{n}", hand)
            ops.append(f'{{ patch = "jump_arm{tag}_{n}", x = 0, y = 0, region = "{r_arm}" }}')
            ops.append(f'{{ patch = "jump_hand{tag}_{n}", x = 0, y = 0, region = "{r_hand}" }}')
    col, rg = state_fn(ops)
    leg, shoe = make_legs(col, rg, fr)
    save(f"jump_leg_{n}", leg)
    save(f"jump_shoe_{n}", shoe)
    ops.append(f'{{ patch = "jump_leg_{n}", x = 0, y = 0, region = "j" }}')
    ops.append(f'{{ patch = "jump_shoe_{n}", x = 0, y = 0, region = "o" }}')
    return ops


def parse_ops(strs):
    import tomllib
    return tomllib.loads("ops = [" + ",".join(strs) + "]")["ops"]


HEADER = """# ジャンプ 8 コマ(右向き、1 回きり。ループしない)。しゃがむ → 踏み切る → 上昇 → 頂点 → 下降 → 着地直前
# 体(腰から上 = upper)の上下(+ が下): 1 → 2 → -2 → -6 → -8 → -7 → -5 → -3。頂点の高さは 8px(体の 1/12)
#   しゃがみは胴を 1px ずつ(2 コマで 2px)沈める。踏み切りは足先を地面に残したまま脛を伸ばす(ここだけ地面の検査が効く)
# 髪先(t,T)とヘッドホン(p)は体に遅れる: 上がるときは下に残り(+1)、頂点で 0、落ちるときは上に残る(-1)。コマごとの変化は 1px まで
# 腕: しゃがみは元のまま(2 コマ目だけ手を後ろへ 1px)。空中は肩から手へまっすぐ。頂点で V 字に上げ、着地直前に横へ戻す
# 脚: 腰から上と一緒に動き、脛を伸び縮みさせる(jump_gen.py の pose)。頂点で脛を 3 行縮めて膝を前へ 2px、足先は後ろへ 2px
#   着地直前は靴を縦に 2 行伸ばして足先を下へ向ける(足の裏は地面の 1 行上)
# 検査(外したもの):
#   [先端] を外した: 空中で手(n,N)が 1 コマに 10px 以上動くため(腕を上げ下げする動きそのもの)。
#          代わりに jump_gen.py が髪先(t,T)だけを体に対して 1px 以内かを自分で確かめる(通っている)
#   [体] は上限を 4 に上げた: 踏み切り(+2 → -2)と上昇(-2 → -6)で 4px 動くため。
#          隣のコマとの間で体が 4px を超えて動くことはない
#   [止める] [地面] [色] [部位] は外していない。[地面] は空中のコマ(air = true)だけ免除
# パッチは jump_gen.py(pix/ 直下)が作る。toml もそこから書き出すので、直すときは jump_gen.py の FRAMES を直す
skip = ["先端"]
grow = [%d, %d, %d, 0]    # 腕が横へ出るので左右に %dpx、上昇と万歳で頭の上へ %dpx
fps = %d
guides = { eye = %d, waist = %d }

[check]
max_body = 4
""" % (GX, GY, GX, GX, GY, FPS, 13 + GY, 56 + GY)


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
    (HERE / "anims" / "jump.toml").write_text("\n".join(out))

    # 髪先(t,T)が体に対して 1px 以内か
    sys.path.insert(0, str(HERE.parent / "tools" / "pixkit"))
    import bake
    frames = [core.build(base, reg, parse_ops(ops), CFG) for ops in frame_ops_all]
    names = [f"{i + 1}" + (" (空中)" if f["air"] else "") for i, f in enumerate(FRAMES)]
    cfg = dict(CFG)
    cfg["groups"] = {**CFG["groups"], "tips": "tT"}
    cfg["check"] = {**CFG["check"], "max_body": 4}
    msgs = [m for m in bake.lint(frames, cfg, GROUND, names) if m.startswith("[先端]")]
    print("髪先(t,T)の検査:", "通った" if not msgs else msgs)


if __name__ == "__main__":
    main()
