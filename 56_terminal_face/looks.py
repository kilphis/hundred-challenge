"""ドット絵ふうの顔。丸い目2つと分厚い唇を、少ない色数の陰影で描く。

見た目の調整は LOOKS だけを触ればよい。色の並び(ramp)は 輪郭 → 影 → 光 の順。
大きさの単位は face.py と同じ u(顔全体が 幅83u × 高さ73u に収まる)。
"""

import numpy as np
from PIL import Image

from express import Expr


def _hex(s: str) -> np.ndarray:
    return np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in s.split()], dtype=float)


LOOKS = {
    "A": dict(
        name="氷の目と紫の唇",
        eye=_hex("1d2a5c 3f63b0 6fa3dc a6d6f2 dcf6fb ffffff"), lid=_hex("2a1650 4b2a86 6d45b5 9470d8 bda0f0"),
        lip=_hex("2a0f4a 55208a 8238c0 ad5fe0 d596f5 f8dcff"),
        eye_rx=16, eye_ry=18, eye_x=18, eye_p=2.0, pupil=(4.5, 7.5, 4), rest_lid=0.0,
        lip_rx=31, lip_ry=14, lip_p=2.4, bow=0.22, teeth=False),
    "B": dict(
        name="眠たいまぶた",
        eye=_hex("4a2a4a 9a7090 d8b0c0 f2d8dc fff2ee ffffff"), lid=_hex("06343a 0f5f62 1f8d88 4cbcae 93e2cf"),
        lip=_hex("4a0a3a 8a1660 c42c86 ea5aa8 fb98c8 ffe0ee"),
        eye_rx=17, eye_ry=16, eye_x=19, eye_p=2.0, pupil=(5.5, 5.5, 3), rest_lid=0.38,
        lip_rx=27, lip_ry=15, lip_p=2.0, bow=0.30, teeth=False),
    "C": dict(
        name="四角い目と歯",
        eye=_hex("0c3a2c 1f7a55 4fb57c 92dfa2 d2f8c8 ffffff"), lid=_hex("3a2408 7a4c10 b57a20 deaa48 f8d890"),
        lip=_hex("0a1a4a 16358a 2a5cc4 4f8cea 8cbcfb dcefff"),
        eye_rx=16, eye_ry=16, eye_x=19, eye_p=4.0, pupil=(5, 5, 2), rest_lid=0.0,
        lip_rx=32, lip_ry=14, lip_p=4.0, bow=0.0, teeth=True),
    "D": dict(
        name="くっついた目と金の唇",
        eye=_hex("3a1f5a 7450a0 ab88d0 d4bcec f2e6fc ffffff"), lid=_hex("3a0f2a 702048 a83c68 d46a8c f4a8b8"),
        lip=_hex("4a2a06 8a5410 c48620 eab63c fbdc78 fff8d0"),
        eye_rx=15, eye_ry=20, eye_x=14.5, eye_p=2.0, pupil=(4, 4, 8), rest_lid=0.0,
        lip_rx=24, lip_ry=14, lip_p=2.0, bow=0.15, teeth=False),
}

PUPIL = np.array([20.0, 16, 34])
MOUTH = np.array([46.0, 8, 30])
TONGUE = np.array([214.0, 84, 110])
TOOTH = np.array([240.0, 240, 226])
LIGHT = np.array([-0.42, -0.62, 0.66])  # 左上の手前から照らす


def _ramp(ramp, shade, edge, steps):
    """明るさ 0〜1 を ramp の色に丸める。edge は輪郭の色。steps=1 は陰影なし(ベタ塗り)。"""
    body = ramp[1:]
    if steps == 1:
        return np.broadcast_to(body[len(body) // 2], shade.shape + (3,)).copy()
    idx = np.clip((shade * len(body)).astype(int), 0, len(body) - 1)
    out = body[idx]
    out[edge] = ramp[0]
    return out


def _dist(f):
    """等高線 f=1 までの、おおよそのドット距離(外が正)。"""
    gy, gx = np.gradient(f)
    return (f - 1) / np.maximum(np.hypot(gx, gy), 1e-6)


def _super(x, y, rx, ry, p):
    return (np.abs(x / rx) ** p + np.abs(y / ry) ** p + 1e-9) ** (1 / p)


def draw_look(face, W: int, H: int, look: dict, steps: int = 0) -> Image.Image:
    """face.py の draw と同じく、黒(0,0,0)は端末の地色。steps=1 で陰影なし。"""
    out = np.zeros((H, W, 3))
    u = min(W / 83, H / 73)
    Y, X = np.mgrid[0:H, 0:W] + 0.5
    X, Y = (X - W / 2) / u, (Y - H / 2) / u
    line = 1.0  # 輪郭の太さ(ドット)
    ex = getattr(face, "ex", None) or Expr()
    happy = min(max((ex.corner_l + ex.corner_r) / 2, 0.0), 1.0)

    # ---- 唇: 外側の形と口の穴の間を、ふくらんだ管として陰影をつける ----
    jaw = face.jaw
    my = 19
    puck = ex.pucker
    rx = look["lip_rx"] * (1 - 0.12 * jaw) * (1 + 0.08 * happy) * (1 - 0.42 * puck)
    ry = (look["lip_ry"] + 2.5 * jaw) * (1 - 0.18 * happy)
    # 口角: 左右の上がり具合をなめらかにつなぎ、口全体を弓なりに曲げる
    side = np.clip(X / rx * 0.5 + 0.5, 0, 1)
    curl = ex.corner_l * (1 - side) + ex.corner_r * side
    x, y = X, Y - my + 9 * curl * (np.minimum((X / rx) ** 2, 1.3) - 0.3)
    part = max(jaw, 0.34 * ex.teeth)  # 口の穴の開き。歯を見せると、あごを閉じていても開く
    dip = look["bow"] * np.exp(-((x / (rx * 0.22)) ** 2))  # 上唇のまん中のくぼみ
    f_out = _super(x, y, rx, ry * np.where(y < 0, 1 - dip, 1.0), look["lip_p"])
    slit = y - 1.2 * (1 - puck) * np.cos(x / rx * 5)  # 閉じた口の線は少し波打つ
    f_in = _super(x, slit, rx * (0.66 + 0.1 * ex.teeth - 0.28 * puck), 0.5 + 8.5 * part + 2.5 * puck * (1 - jaw), look["lip_p"])
    d_out, d_in = _dist(f_out), _dist(f_in)
    lip = (d_out < 0) & (d_in >= 0)
    t = np.clip(d_in / np.maximum(d_in - d_out, 1e-6), 0, 1) * 2 - 1  # -1=口の穴側 1=外側
    gy, gx = np.gradient(f_out)
    g = np.maximum(np.hypot(gx, gy), 1e-6)
    shade = LIGHT[0] * t * gx / g + LIGHT[1] * t * gy / g + LIGHT[2] * np.sqrt(1 - t * t)
    col = _ramp(look["lip"], np.clip(shade * 0.62 + 0.34, 0, 1), (d_out > -line) | (d_in < line * 0.6), steps)
    out[lip] = col[lip]
    hole = (d_out < 0) & (d_in < 0)
    out[hole] = MOUTH
    if part > 0.1:
        if jaw > 0.3:
            out[hole & (_super(x, y - 9 * jaw - 2, rx * 0.4, 6 * jaw, 2) < 1)] = TONGUE
        if look["teeth"] or ex.teeth > 0.35:
            gap = np.abs((x / 5.0) % 1 - 0.5) > 0.4
            out[hole & (slit < -8.5 * part + 5.5) & ~gap] = TOOTH

    # ---- 目: 球の陰影 + 黒目。まぶたが上から下りて閉じる ----
    wide = max(face.wide, 0.8 * ex.up)
    erx, ery = look["eye_rx"] * (1 + 0.06 * wide), look["eye_ry"] * (1 + 0.08 * wide)
    ey = -36 + look["eye_ry"] * 1.08
    prx, pry, poff = look["pupil"]
    ps = 1 - 0.4 * wide
    for side, blink in ((-1, face.blink_l), (1, face.blink_r)):
        x, y = X - side * look["eye_x"], Y - ey
        f = _super(x, y, erx, ery, look["eye_p"])
        d = _dist(f)
        eye = d < 0
        nx, ny = x / erx, y / ery
        shade = LIGHT[0] * nx + LIGHT[1] * ny + LIGHT[2] * np.sqrt(np.clip(1 - f * f, 0, 1))
        shade, edge = np.clip(shade * 0.72 + 0.28, 0, 1), d > -line
        col = _ramp(look["eye"], shade, edge, steps)
        px = x + side * 2 - 6.5 * ex.gaze_x  # 黒目は少し内側に寄せ、視線で動かす
        py = y - poff - 6 * ex.gaze_y
        col[_super(px, py, prx * ps, pry * ps, 2) < 1] = PUPIL
        col[_super(px + 1.6 * ps, py + pry * ps * 0.45, 1.3, 1.3, 2) < 1] = look["eye"][-1]
        # まぶた。ふだんの下り具合(rest_lid)から、閉じきり(1)まで
        # 眉のかわりに、怒ると内側・困ると外側が下がるようにまぶたを傾ける
        inner = -side * nx
        rest = max(look["rest_lid"] * (1 - wide), 0.24 * abs(ex.brow))
        lid = rest + (1 - rest) * blink
        if lid > 0.02:
            edge_y = -ery + 2 * ery * lid * 0.86 + 2.5 * (1 - nx * nx) * (2 * lid - 1)
            edge_y = edge_y - 0.42 * ery * ex.brow * inner * (1 - blink)
            cover = y < edge_y
            lc = _ramp(look["lid"], shade, edge | (np.abs(y - edge_y) < 0.9 / u), steps)
            col[cover] = lc[cover]
            if blink > 0.75:  # 閉じきったら、下に残った白目もまぶたの色にする
                col[~cover] = lc[~cover]
        if happy > 0.1 and blink <= 0.75:  # 笑うと、ほおに押されて下まぶたが丸く上がる
            low_y = ery * (1 - 0.6 * happy) + 5 * happy * nx * nx
            lc = _ramp(look["lid"], shade, edge | (np.abs(y - low_y) < 0.9 / u), steps)
            col[y > low_y] = lc[y > low_y]
        out[eye] = col[eye]

    if not face.found:
        out *= 0.45
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
