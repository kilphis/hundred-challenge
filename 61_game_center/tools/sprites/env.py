"""床・壁・看板"""
import math
from .core import Spr, Iso, strip, text


# ---------------- 床 32x16 × 4
def _hash(i, j, k=0):
    v = (i * 73856093) ^ (j * 19349663) ^ (k * 83492791)
    return (v & 0xFFFF) / 0xFFFF


def floor_tile(kind):
    s = Spr(32, 16)
    iso = Iso(s)

    if kind in (0, 1):
        base, dot_cols = ("P1", ["MAG", "CYA", "YEL", "P0"]) if kind == 0 else ("N1", ["CYA", "MAG", "WHT", "N0"])
        edge = "P0" if kind == 0 else "N0"

        # ネオンの紙吹雪のカーペット: 小さな点と短い線を、マスの縁にかからないように散らす
        marks = [(4, 5, 0), (11, 3, 1), (7, 11, 2), (12, 12, 0), (3, 13, 3), (13, 7, 3), (8, 6, 3)]

        def fn(X, Y):
            # マスの上側の2辺(X≈0, Y≈0)を少し暗くして目地にする
            if X < 0.9 or Y < 0.9:
                return edge
            for mx, my, k in marks:
                if abs(X - mx) < 1.0 and abs(Y - my) < 1.0:
                    return dot_cols[k]
            return base
        iso.paint_top(0, 16, 0, 16, 0, fn)
    elif kind == 2:
        def fn(X, Y):
            a = int(X // 8) + int(Y // 8)
            return "G2" if a % 2 == 0 else "BLK"
        iso.paint_top(0, 16, 0, 16, 0, fn)
    else:
        def fn(X, Y):
            if X < 1.2 or X > 14.8 or Y < 1.2 or Y > 14.8:
                return "YEL0"
            if X < 2.4 or X > 13.6 or Y < 2.4 or Y > 13.6:
                return "RED0"
            # 入口マット: 斜めの溝
            return "RED" if int((X + Y) // 3) % 2 == 0 else "RED0"
        iso.paint_top(0, 16, 0, 16, 0, fn)
    return s


def floor():
    return strip([floor_tile(k) for k in range(4)])


# ---------------- 壁 16x40 × 4
# wall_l: マスの左上の辺(X=0 の面、右下=SE を向く)。画像の左端 = 左の頂点、下端 = 左の頂点の y(sy+8)。
# wall_r: マスの右上の辺(Y=0 の面、左下=SW を向く)。画像の左端 = 上の頂点、下端 = 右の頂点の y(sy+8)。
WALL_H = 32


def wall(side, kind):
    s = Spr(16, 40)
    if side == "l":
        iso = Iso(s, ox=16, oy=31.5)
        base, dark, lite, neon, neon_d = "N1", "N0", "N2", "MAG", "MAGD"
    else:
        iso = Iso(s, ox=0, oy=31.5)
        base, dark, lite, neon, neon_d = "N2", "N1", "G0", "CYA", "CYAD"

    def fn(u, Z):
        # u: 辺に沿った 0..16、Z: 高さ
        if Z < 3:
            return "OUT" if Z < 1 else dark           # 幅木
        if Z > WALL_H - 2:
            return lite                                # 上のふち
        c = base
        if int(u) % 8 == 0:
            c = dark                                   # 壁板の目地
        if kind == 1:
            # ネオン管: 高さ 22 にまっすぐ1本 + その下に波
            if abs(Z - 22) < 0.8:
                return neon
            if abs(Z - 22) < 1.8:
                return neon_d
            w = 14 + 2.2 * math.sin((u if side == "r" else 16 - u) / 16 * 2 * math.pi)
            if abs(Z - w) < 0.7:
                return "CYA" if side == "l" else "MAG"
        elif kind == 2:
            # ポスター: 枠 + ゲームの絵(星と山)
            if 3 <= u <= 13 and 9 <= Z <= 27:
                if u < 4 or u > 12 or Z < 10 or Z > 26:
                    return "YEL" if side == "r" else "ORA"
                if (u - 8) ** 2 / 9 + (Z - 21) ** 2 / 9 < 1:
                    return "YEL2"                       # 月
                if Z < 10 + 6 - abs(u - 7) * 1.0:
                    return "VIO"                        # 山
                if Z < 14:
                    return "VIO0"
                return "RED" if side == "l" else "BLU"
        elif kind == 3:
            # 窓: 夜の街
            if 2 <= u <= 14 and 8 <= Z <= 28:
                if u < 3 or u > 13 or Z < 9 or Z > 27 or abs(u - 8) < 0.5:
                    return "G1" if side == "r" else "G0"
                bld = [(3, 15), (5, 19), (7, 13), (9, 21), (11, 16), (13, 18)]
                for bu, bh in bld:
                    if bu <= u < bu + 2.5 and Z < bh:
                        if int(Z) % 3 == 1 and int(u * 2) % 3 == 0:
                            return "YEL"
                        return "N0"
                if int(u * 7 + Z * 3) % 23 == 0:
                    return "WHT"                         # 星
                return "BLU0"
        return c

    if side == "l":
        iso.paint_side(0, 16, 0, WALL_H, 0, lambda Y, Z: fn(16 - Y, Z))
    else:
        iso.paint_front(0, 16, 0, WALL_H, 0, fn)
    return s


def walls(side):
    return strip([wall(side, k) for k in range(4)])


# ---------------- 看板 48x32(下端中央が地面の点)
def sign():
    s = Spr(48, 32)
    # 脚
    s.rect(14, 24, 15, 30, "G0")
    s.rect(32, 24, 33, 30, "G0")
    s.rect(11, 30, 18, 31, "BLK")
    s.rect(29, 30, 36, 31, "BLK")
    # 板
    s.rect(2, 1, 45, 24, "N0")
    # ネオンの枠(二重)
    for x in range(3, 45):
        s.px(x, 2, "MAG"); s.px(x, 23, "MAG")
    for y in range(2, 24):
        s.px(3, y, "MAG"); s.px(44, y, "MAG")
    for x in range(5, 43):
        if x % 2 == 0:
            s.px(x, 4, "CYA"); s.px(x, 21, "CYA")
    for y in range(4, 22):
        if y % 2 == 0:
            s.px(5, y, "CYA"); s.px(42, y, "CYA")
    # コイン
    s.ellipse(14.5, 12.5, 6.2, 6.2, "YEL0")
    s.ellipse(14.0, 12.0, 5.2, 5.2, "YEL")
    s.ellipse(14.0, 12.0, 3.2, 3.2, "YEL0")
    s.ellipse(13.6, 11.6, 2.4, 2.4, "YEL2")
    s.rect(13, 10, 14, 13, "YEL0")
    s.px(11, 8, "WHT"); s.px(10, 9, "WHT")
    # 星
    cx, cy = 32.0, 12.5
    pts = []
    for k in range(10):
        r = 7.5 if k % 2 == 0 else 3.2
        a = -math.pi / 2 + k * math.pi / 5
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    # 星は凸でないので三角に分けて塗る
    for k in range(10):
        s.poly([(cx, cy), pts[k], pts[(k + 1) % 10]], "YEL2" if k % 2 == 0 else "ORA")
    s.px(32, 12, "WHT")
    # 小さな光の粒
    for (x, y) in [(23, 6), (24, 18), (40, 7), (7, 18)]:
        s.px(x, y, "WHT")
    s.outline("OUT")
    return s
