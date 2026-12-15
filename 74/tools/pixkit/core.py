"""文字の絵(1文字=1ドット)を読む・描く・操作する。pixkit の共通部分。

文字の絵: 各行が同じ長さ。'.' は透明、それ以外は pix/palette.txt の文字。
部位の地図(regions.txt): 同じ大きさで、各ドットがどの部位か(pix/parts.toml の文字)。
"""
import tomllib
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PIX = ROOT / "pix"


def read_grid(path):
    rows = [r for r in Path(path).read_text().splitlines() if r and not r.startswith("#")]
    w = max(len(r) for r in rows)
    return np.array([list(r.ljust(w, ".")) for r in rows], "<U1")


def write_grid(path, g):
    Path(path).write_text("\n".join("".join(r) for r in g) + "\n")


def palette():
    pal = {}
    for line in (PIX / "palette.txt").read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        ch, hx = line.split()[:2]
        pal[ch] = tuple(int(hx[i:i + 2], 16) for i in (1, 3, 5))
    return pal


def parts():
    return tomllib.loads((PIX / "parts.toml").read_text())


def chars_of(name, cfg):
    """グループ名なら、その部位の文字の集まり。そうでなければ name 自体が部位の文字の並び。"""
    return set(cfg["groups"].get(name, name))


def render(g, pal):
    img = np.zeros((*g.shape, 4), np.uint8)
    for ch, rgb in pal.items():
        m = g == ch
        img[m, :3] = rgb
        img[m, 3] = 255
    return img


def scaled(img, s):
    return Image.fromarray(img).resize((img.shape[1] * s, img.shape[0] * s), Image.NEAREST)


# ---- コマを作る操作 ----

def op_move(col, reg, op, cfg):
    """部位を (dx, dy) ずらす。空いた所は fill="stretch"(既定)なら、
    ずらした向きの逆隣のドットを引き伸ばして埋める。"clear" なら透明にする。"""
    sel = np.isin(reg, list(chars_of(op["move"], cfg)))
    dx, dy = op.get("dx", 0), op.get("dy", 0)
    h, w = col.shape
    nc, nr = col.copy(), reg.copy()
    ys, xs = np.nonzero(sel)
    # 先に元の場所を埋める
    for y, x in zip(ys, xs):
        sy, sx = y - dy, x - dx  # 逆隣
        if op.get("fill", "stretch") == "stretch" and 0 <= sy < h and 0 <= sx < w and not sel[sy, sx]:
            nc[y, x], nr[y, x] = col[sy, sx], reg[sy, sx]
        else:
            nc[y, x], nr[y, x] = ".", "."
    for y, x in zip(ys, xs):
        ty, tx = y + dy, x + dx
        if 0 <= ty < h and 0 <= tx < w and col[y, x] != ".":
            nc[ty, tx], nr[ty, tx] = col[y, x], reg[y, x]
    return nc, nr


def op_patch(col, reg, op, cfg):
    """pix/patches/<名前>.txt を (x, y) に貼る。'.' は触らない、'_' は透明にする。"""
    p = read_grid(PIX / "patches" / f"{op['patch']}.txt")
    return paste(col, reg, p, op["x"], op["y"], op.get("region"))


def op_put(col, reg, op, cfg):
    """数ドットだけ直す: put = [[x, y, "文字"], ...]"""
    col, reg = col.copy(), reg.copy()
    for x, y, ch in op["put"]:
        col[y, x] = "." if ch == "_" else ch
        if ch == "_":
            reg[y, x] = "."
        elif op.get("region"):
            reg[y, x] = op["region"]
    return col, reg


def paste(col, reg, p, x0, y0, region):
    col, reg = col.copy(), reg.copy()
    for (j, i), ch in np.ndenumerate(p):
        y, x = y0 + j, x0 + i
        if ch == "." or not (0 <= y < col.shape[0] and 0 <= x < col.shape[1]):
            continue
        if ch == "_":
            col[y, x], reg[y, x] = ".", "."
        else:
            col[y, x] = ch
            if region:
                reg[y, x] = region
            elif reg[y, x] == ".":
                reg[y, x] = "?"
    return col, reg


OPS = {"move": op_move, "patch": op_patch, "put": op_put}


def build(base, regions, ops, cfg):
    col, reg = base.copy(), regions.copy()
    for op in ops:
        kind = next(k for k in OPS if k in op)
        col, reg = OPS[kind](col, reg, op, cfg)
    return col, reg
