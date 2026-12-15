"""部品と関節(joints.json)から、しらゆきの骨入りシーン game/rig.tscn を書き出す。

uv run --no-project --with pillow --with numpy tools/build_rig.py [--preview out.png]

- 骨(Bone2D)は関節から関節へ向ける。骨の +x が手足の向き。
- 部品は Polygon2D のメッシュ(格子 GRID ドット)。関節の近くの頂点は隣の骨にも付いていく(ウェイト)。
- 注意: 流し直すと rig.tscn を上書きする。エディタでウェイトを塗り直したあとは流さない。
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
GRID = 4  # メッシュの格子の間隔(ドット)

J = {k: {n: np.array(p, float) for n, p in v.items()}
     for k, v in json.loads((ROOT / "tools" / "joints.json").read_text()).items() if not k.startswith("_")}
INFO = json.loads((GAME / "parts" / "parts.json").read_text())

# 奥 → 手前の描く順
DRAW_ORDER = ["arm_lo_far", "arm_up_far", "shin_far", "thigh_far", "shin_near", "thigh_near",
              "hips", "torso", "head", "arm_lo_near", "arm_up_near"]

# 骨: 名前 → (親, 始点, 終点)。点は "部品.関節"
BONES = {
    "pelvis": (None, "hips.waist", "hips.mid"),
    "chest": ("pelvis", "torso.waist", "torso.neck"),
    "head": ("chest", "head.neck", "head.top"),
}
for s in ("far", "near"):
    BONES[f"arm_up_{s}"] = ("chest", f"arm_up_{s}.shoulder", f"arm_up_{s}.elbow")
    BONES[f"arm_lo_{s}"] = (f"arm_up_{s}", f"arm_lo_{s}.elbow", f"arm_lo_{s}.wrist")
    BONES[f"thigh_{s}"] = ("pelvis", f"thigh_{s}.hip", f"thigh_{s}.knee")
    BONES[f"shin_{s}"] = (f"thigh_{s}", f"shin_{s}.knee", f"shin_{s}.sole")

# 部品 → (主な骨, [(関節, 隣の骨, 半径)])
SKIN = {"torso": ("chest", [("torso.waist", "pelvis", 10)]),
        "hips": ("pelvis", [("hips.waist", "chest", 8), ("hips.hip_far", "thigh_far", 8),
                            ("hips.hip_near", "thigh_near", 8)]),
        "head": ("head", [])}
for s in ("far", "near"):
    SKIN[f"arm_up_{s}"] = (f"arm_up_{s}", [(f"arm_up_{s}.shoulder", "chest", 16),
                                           (f"arm_up_{s}.elbow", f"arm_lo_{s}", 10)])
    SKIN[f"arm_lo_{s}"] = (f"arm_lo_{s}", [(f"arm_lo_{s}.elbow", f"arm_up_{s}", 10)])
    SKIN[f"thigh_{s}"] = (f"thigh_{s}", [(f"thigh_{s}.hip", "pelvis", 10),
                                         (f"thigh_{s}.knee", f"shin_{s}", 12)])
    SKIN[f"shin_{s}"] = (f"shin_{s}", [(f"shin_{s}.knee", f"thigh_{s}", 12)])


def assemble():
    """部品の置き場所(骨格空間での PNG の左上)を、関節どうしを重ねて決める。"""
    off = {"torso": np.zeros(2)}
    pin = lambda part, j, other, oj: off.__setitem__(part, off[other] + J[other][oj] - J[part][j])
    pin("head", "neck", "torso", "neck")
    pin("hips", "waist", "torso", "waist")
    for s in ("far", "near"):
        pin(f"arm_up_{s}", "shoulder", "torso", f"shoulder_{s}")
        pin(f"arm_lo_{s}", "elbow", f"arm_up_{s}", "elbow")
        pin(f"thigh_{s}", "hip", "hips", f"hip_{s}")
        pin(f"shin_{s}", "knee", f"thigh_{s}", "knee")
    J["hips"]["mid"] = (J["hips"]["hip_far"] + J["hips"]["hip_near"]) / 2
    # 原点 = 腰の真下の地面(x は腰、y は足の裏の低い方)
    waist = off["torso"] + J["torso"]["waist"]
    ground = max(off[f"shin_{s}"][1] + J[f"shin_{s}"]["sole"][1] for s in ("far", "near"))
    shift = np.array([-waist[0], -ground])
    return {k: v + shift for k, v in off.items()}


def pt(off, name):
    part, j = name.split(".")
    return off[part] + J[part][j]


def bone_globals(off):
    g = {}
    for b, (_, a, e) in BONES.items():
        p, q = pt(off, a), pt(off, e)
        g[b] = (p, math.atan2(q[1] - p[1], q[0] - p[0]), float(np.linalg.norm(q - p)))
    return g


def bone_path(b):
    chain = []
    while b:
        chain.append(b)
        b = BONES[b][0]
    return "/".join(reversed(chain))


def mesh(part, off):
    a = np.asarray(Image.open(GAME / "parts" / f"{part}.png"))[..., 3] > 0
    h, w = a.shape
    xs, ys = list(range(0, w, GRID)) + [w], list(range(0, h, GRID)) + [h]
    xs, ys = sorted(set(xs)), sorted(set(ys))
    idx, verts, tris = {}, [], []

    def vid(i, j):
        if (i, j) not in idx:
            idx[(i, j)] = len(verts)
            verts.append((xs[i], ys[j]))
        return idx[(i, j)]
    # 外周の4隅を先頭に(エディタで輪郭として見える)
    for c in ((0, 0), (len(xs) - 1, 0), (len(xs) - 1, len(ys) - 1), (0, len(ys) - 1)):
        vid(*c)
    for j in range(len(ys) - 1):
        for i in range(len(xs) - 1):
            if a[ys[j]:ys[j + 1], xs[i]:xs[i + 1]].any():
                v00, v10, v11, v01 = vid(i, j), vid(i + 1, j), vid(i + 1, j + 1), vid(i, j + 1)
                tris += [(v00, v10, v11), (v00, v11, v01)]
    uv = np.array(verts, float)
    pos = uv + off[part]
    own, blends = SKIN[part]
    weights = {own: np.ones(len(pos))}
    for jn, other, r in blends:
        d = np.linalg.norm(pos - pt(off, jn), axis=1)
        wo = 0.5 * np.clip(1 - d / r, 0, 1)
        weights[other] = weights.get(other, 0) + wo
        weights[own] = weights[own] - wo
    weights[own] = np.clip(weights[own], 0, 1)
    tot = sum(weights.values())
    return pos, uv, tris, {b: w / tot for b, w in weights.items()}


def f(x):
    return f"{x:.3f}".rstrip("0").rstrip(".")


def write_tscn(off):
    g = bone_globals(off)
    out = [f'[gd_scene format=3]\n']
    for p in DRAW_ORDER:
        out.append(f'[ext_resource type="Texture2D" path="res://parts/{p}.png" id="t_{p}"]')
    out.append('\n[node name="Shirayuki" type="Node2D"]\n')
    out.append('[node name="Skeleton2D" type="Skeleton2D" parent="."]\n')
    for b, (par, _, _) in BONES.items():
        p, th, ln = g[b]
        if par:
            pp, pth, _ = g[par]
            d = p - pp
            c, s = math.cos(-pth), math.sin(-pth)
            lp, lr = (c * d[0] - s * d[1], s * d[0] + c * d[1]), th - pth
        else:
            lp, lr = tuple(p), th
        c, s = math.cos(lr), math.sin(lr)
        parent = "Skeleton2D" + ("/" + bone_path(par) if par else "")
        out.append(f'[node name="{b}" type="Bone2D" parent="{parent}"]')
        out.append(f'position = Vector2({f(lp[0])}, {f(lp[1])})\nrotation = {f(lr)}')
        out.append(f'rest = Transform2D({f(c)}, {f(s)}, {f(-s)}, {f(c)}, {f(lp[0])}, {f(lp[1])})')
        out.append(f'auto_calculate_length_and_angle = false\nlength = {f(ln)}\nbone_angle = 0.0\n')
    out.append('[node name="Parts" type="Node2D" parent="."]\n')
    for p in DRAW_ORDER:
        pos, uv, tris, w = mesh(p, off)
        vec = lambda a: "PackedVector2Array(" + ", ".join(f"{f(x)}, {f(y)}" for x, y in a) + ")"
        polys = ", ".join(f"PackedInt32Array({a}, {b}, {c})" for a, b, c in tris)
        bones = ", ".join(f'NodePath("{bone_path(b)}"), PackedFloat32Array(' +
                          ", ".join(f(x) for x in wv) + ")" for b, wv in w.items())
        out.append(f'[node name="{p}" type="Polygon2D" parent="Parts"]')
        if p.endswith("_far"):
            out.append('modulate = Color(0.86, 0.88, 0.95, 1)')  # 奥の手足は少し暗く
        out.append(f'texture = ExtResource("t_{p}")\nskeleton = NodePath("../../Skeleton2D")')
        out.append(f'polygon = {vec(pos)}\nuv = {vec(uv)}\npolygons = [{polys}]')
        out.append(f'bones = [{bones}]\ninternal_vertex_count = {len(pos) - 4}\n')
    (GAME / "rig.tscn").write_text("\n".join(out))


def preview(off, path):
    lo = np.min([off[p] for p in off], axis=0) - 4
    hi = np.max([off[p] + (INFO[p]["w"], INFO[p]["h"]) for p in off], axis=0) + 4
    c = Image.new("RGBA", tuple((hi - lo).astype(int)), (120, 120, 120, 255))
    for p in DRAW_ORDER:
        c.alpha_composite(Image.open(GAME / "parts" / f"{p}.png"), tuple((off[p] - lo).astype(int)))
    c = c.resize((c.width * 4, c.height * 4), Image.NEAREST)
    d = ImageDraw.Draw(c)
    for b, (p, th, ln) in bone_globals(off).items():
        a = (p - lo) * 4
        e = a + 4 * ln * np.array([math.cos(th), math.sin(th)])
        d.line([tuple(a), tuple(e)], fill=(0, 200, 80), width=2)
        d.ellipse([a[0] - 4, a[1] - 4, a[0] + 4, a[1] + 4], fill=(230, 40, 40))
    c.save(path)


if __name__ == "__main__":
    off = assemble()
    write_tscn(off)
    print("rig.tscn を書いた。身長", int(-min(o[1] for o in off.values())), "ドット")
    if "--preview" in sys.argv:
        preview(off, sys.argv[sys.argv.index("--preview") + 1])
