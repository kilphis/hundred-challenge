"""紙人形: 骨の向きは動画から、長さはキャラに合わせて、部品の紙を毎コマ動かす。

座標は day44 の 48x48 のドット(y は下向き)。z は負が手前。
"""
import json
from pathlib import Path

import numpy as np
import rerun as rr

from defs import DOLL_CHAR, DOLL_LEN as L, LAYERS, NECK_MAX
from trails import trail

PARTS = Path(__file__).with_name("parts.json")
# (自分側の名前, 肩, ひじ, 手首, 腰, ひざ, 足首, 画面での左右)。左右は踊っている人から見た側
SIDES = [("left", 5, 7, 9, 11, 13, 15, 1), ("right", 6, 8, 10, 12, 14, 16, -1)]
BACK_GAP = 0.05                              # 裏の絵を、表の紙の奥へずらす量
UP, DOWN = -np.pi / 2, np.pi / 2             # 部品の絵が向いている角度


def unit(v):
    return v / (np.linalg.norm(v) or 1.0)


def angle(v):
    return float(np.arctan2(v[1], v[0]))


def retarget(k, root):
    """動画の関節 k(26,2)を、付け根の腰 root から組み直す。"""
    spine = unit(k[18] - k[19])
    neck = root + spine * L["spine"]
    hd = unit(k[17] - k[18])
    bend = np.arctan2(spine[0] * hd[1] - spine[1] * hd[0], spine @ hd)
    limit = np.radians(NECK_MAX)
    j = {"waist": root + spine * L["waist"], "neck": neck, "spine": angle(spine),
         "tilt": angle(spine) + float(np.clip(bend, -limit, limit))}
    across = unit(k[5] - k[6])
    for side, sh, el, wr, hip, kn, an, sg in SIDES:
        s = {"sh": neck + across * L["shoulder"] * sg, "hip": root + np.array([L["hip"] * sg, 0])}
        s["el"] = s["sh"] + unit(k[el] - k[sh]) * L["upper"]
        s["hd"] = s["el"] + unit(k[wr] - k[el]) * L["fore"]
        s["kn"] = s["hip"] + unit(k[kn] - k[hip]) * L["thigh"]
        s["ft"] = s["kn"] + unit(k[an] - k[kn]) * L["shin"]
        j[side] = s
    return j


def poses(kp):
    """全コマ分。腰の移動(踏み込み・しゃがみ)も、キャラの大きさに縮めて残す。"""
    scale = L["spine"] / np.median(np.linalg.norm(kp[:, 18] - kp[:, 19], axis=1))
    home = np.median(kp[:, 19], axis=0)
    return [retarget(k, np.array([24.0, 34.0]) + (k[19] - home) * scale) for k in kp]


def sheet(pixels):
    """ドット1つを四角1枚にした、1枚の紙。"""
    p = np.array(pixels, dtype=float)
    corners = np.array([[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]])
    xy = (p[:, None, :2] + corners).reshape(-1, 2)
    tris = (np.arange(len(p))[:, None, None] * 4 + np.array([[0, 1, 2], [0, 2, 3]])).reshape(-1, 3)
    c = p[:, 2].astype(np.uint32)
    rgb = np.stack([c >> 16, (c >> 8) & 255, c & 255], axis=1).astype(np.uint8)
    return rr.Mesh3D(vertex_positions=np.c_[xy, np.zeros(len(xy))], triangle_indices=tris,
                     vertex_colors=np.repeat(rgb, 4, axis=0))


def log_sheets(prefix="doll", char=DOLL_CHAR, floor=True):
    """紙の形は一度だけ記録する。"""
    data = json.loads(PARTS.read_text())
    parts, rear = data[char], data[char + "_back"]
    for name in ("hairback", "head", "torso", "skirt"):
        rr.log(f"{prefix}/{name}", sheet(parts[name]), static=True)
        # 紙の裏には背中側の絵を貼る。裏から見ると左右が逆になるので x を反転し、同じ紙の子として付けて少し奥へ
        mirrored = [[-x, y, c] for x, y, c in rear[name]]
        rr.log(f"{prefix}/{name}/back", sheet(mirrored), static=True)
        rr.log(f"{prefix}/{name}/back", rr.Transform3D(translation=[0, 0, BACK_GAP]), static=True)
    for side, *_ in SIDES:
        for name in ("upper", "fore", "thigh", "shin"):
            rr.log(f"{prefix}/{side}_{name}", sheet(parts[name]), static=True)
    if floor:
        line = [[[-8, 44.5, 0], [56, 44.5, 0]]]
        rr.log(f"{prefix}/floor", rr.LineStrips3D(line, colors=[(70, 70, 100)], radii=0.2), static=True)


def place(path, at, theta, layer):
    rr.log(path, rr.Transform3D(translation=[at[0], at[1], -layer],
                                rotation_axis_angle=rr.RotationAxisAngle([0, 0, 1], radians=theta)))


def log_pose(j, prefix="doll"):
    """1コマ分の位置と向き。"""
    body = j["spine"] - UP
    place(f"{prefix}/torso", j["waist"], body, LAYERS["torso"])
    place(f"{prefix}/skirt", j["waist"], body, LAYERS["skirt"])
    for name in ("head", "hairback"):
        place(f"{prefix}/{name}", j["neck"], j["tilt"] - UP, LAYERS[name])
    for n, (side, *_) in enumerate(SIDES):
        s = j[side]
        for name, a, b in [("upper", "sh", "el"), ("fore", "el", "hd"),
                           ("thigh", "hip", "kn"), ("shin", "kn", "ft")]:
            # 左右が同じ奥行きだと重なった所がちらつくので、少しだけずらす
            place(f"{prefix}/{side}_{name}", s[a], angle(s[b] - s[a]) - DOWN, LAYERS[name] + n * 0.03)


def log_stick(prefix, side, hand, path, end, color, trail_len):
    """手(hand)から path[end] までの光る棒と、その残像。"""
    z = -LAYERS["stick"]
    rod = [[[*hand, z], [*path[end], z]]]
    rr.log(f"{prefix}/{side}_stick", rr.LineStrips3D(rod, colors=[color], radii=0.9))
    rr.log(f"{prefix}/{side}_core", rr.LineStrips3D(np.array(rod) - [0, 0, 0.9], colors=[(255, 255, 255)], radii=0.35))
    if end:
        seg, col, rad = trail(path, end, trail_len, color, 0.7)
        flat = np.dstack([seg, np.full(seg.shape[:2], z)])
        rr.log(f"{prefix}/{side}_trail", rr.LineStrips3D(flat, colors=col, radii=rad))
