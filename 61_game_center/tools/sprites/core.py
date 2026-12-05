"""共通: パレット・1px キャンバス・アイソメ投影・3x5 フォント・文字列テンプレート。

ぜんぶの色は PAL から取る(名前で指定)。塗りは「ピクセルの中心が図形の中にあるか」で
決めるので、縁はアンチエイリアスなしでくっきりする。
"""
import numpy as np
from PIL import Image

# ---- パレット(38色)。夜のゲーセン: 暗い紫・紺の地 + ネオンのマゼンタ・シアン + ジャンル色の3段(明・中・暗)
PAL = {
    "OUT": (18, 12, 30),     # 輪郭
    "BLK": (44, 40, 62),     # 黒い部品(詰襟・タイヤ・画面の縁)
    "N0": (22, 24, 52), "N1": (36, 42, 86), "N2": (60, 72, 132),      # 紺
    "P0": (42, 24, 66), "P1": (68, 42, 104),                          # 紫(床)
    "G0": (84, 86, 112), "G1": (146, 148, 172), "G2": (204, 206, 224), "WHT": (248, 246, 255),
    "MAG": (255, 64, 200), "MAGD": (160, 30, 130),                    # ネオン マゼンタ
    "CYA2": (196, 250, 255), "CYA": (80, 226, 255), "CYAD": (28, 132, 186),  # ネオン シアン / エアホッケー
    "RED2": (255, 118, 104), "RED": (222, 44, 60), "RED0": (128, 20, 46),
    "BLU2": (132, 182, 255), "BLU": (58, 104, 236), "BLU0": (30, 44, 138),
    "GRN2": (156, 242, 128), "GRN": (48, 186, 92), "GRN0": (20, 98, 66),
    "ORA": (252, 134, 32), "ORA0": (164, 72, 24),
    "YEL2": (255, 242, 150), "YEL": (250, 204, 40), "YEL0": (184, 128, 22),
    "PNK2": (255, 212, 236), "PNK": (255, 140, 196),
    "VIO2": (198, 152, 255), "VIO": (138, 70, 222), "VIO0": (78, 34, 132),
    "SKN": (252, 206, 168), "SKN0": (212, 148, 116),
    "BRN": (122, 72, 44),
}
RAINBOW = ["RED", "ORA", "YEL", "GRN", "CYA", "BLU", "VIO", "MAG"]


def rgba(c):
    if c is None:
        return (0, 0, 0, 0)
    return (*PAL[c], 255)


class Spr:
    """透過 RGBA の小さなキャンバス。座標は左上原点、y 下向き。"""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)

    # -- 基本
    def px(self, x, y, c):
        x, y = int(np.floor(x)), int(np.floor(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = rgba(c)

    def on(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and self.a[y, x, 3] > 0

    def col(self, x, y):
        """その画素の色名(無ければ None)"""
        if not self.on(x, y):
            return None
        v = tuple(int(t) for t in self.a[y, x, :3])
        for k, rgb in PAL.items():
            if rgb == v:
                return k
        return None

    def rect(self, x0, y0, x1, y1, c):
        """両端を含む画面の四角"""
        x0, x1 = sorted((int(x0), int(x1)))
        y0, y1 = sorted((int(y0), int(y1)))
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, self.w - 1), min(y1, self.h - 1)
        if x1 >= x0 and y1 >= y0:
            self.a[y0:y1 + 1, x0:x1 + 1] = rgba(c)

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def _mask_poly(self, pts):
        pts = np.asarray(pts, float)
        x0 = max(int(np.floor(pts[:, 0].min())) - 1, 0)
        x1 = min(int(np.ceil(pts[:, 0].max())) + 1, self.w - 1)
        y0 = max(int(np.floor(pts[:, 1].min())) - 1, 0)
        y1 = min(int(np.ceil(pts[:, 1].max())) + 1, self.h - 1)
        if x1 < x0 or y1 < y0:
            return None
        xs = np.arange(x0, x1 + 1) + 0.5 + 1e-3
        ys = np.arange(y0, y1 + 1) + 0.5 + 2e-3
        X, Y = np.meshgrid(xs, ys)
        pos = np.ones_like(X, bool)
        neg = np.ones_like(X, bool)
        n = len(pts)
        for i in range(n):
            ax, ay = pts[i]
            bx, by = pts[(i + 1) % n]
            cr = (bx - ax) * (Y - ay) - (by - ay) * (X - ax)
            pos &= cr >= 0
            neg &= cr <= 0
        return (x0, y0, pos | neg)

    def poly(self, pts, c):
        r = self._mask_poly(pts)
        if r is None:
            return
        x0, y0, m = r
        sub = self.a[y0:y0 + m.shape[0], x0:x0 + m.shape[1]]
        sub[m] = rgba(c)

    def poly_fn(self, pts, fn):
        """多角形の中の各画素で fn(画素中心x, 画素中心y) -> 色名/None を塗る"""
        r = self._mask_poly(pts)
        if r is None:
            return
        x0, y0, m = r
        for j, i in zip(*np.nonzero(m)):
            c = fn(x0 + i + 0.5, y0 + j + 0.5)
            if c:
                self.px(x0 + i, y0 + j, c)

    def ellipse(self, cx, cy, rx, ry, c):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                    self.px(x, y, c)

    def blit(self, o, ox, oy):
        for y in range(o.h):
            for x in range(o.w):
                if o.a[y, x, 3] and 0 <= x + ox < self.w and 0 <= y + oy < self.h:
                    self.a[y + oy, x + ox] = o.a[y, x]

    def tmpl(self, rows, cmap, ox=0, oy=0):
        """文字列の絵を貼る。'.' と ' ' は透明。"""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in ".  ":
                    continue
                self.px(ox + i, oy + j, cmap[ch])

    def outline(self, c="OUT", inner=False, skip_rows_below=None):
        """inner=False: 外側に 1px 輪郭を足す / True: 図形の縁の画素を輪郭色にする"""
        al = self.a[:, :, 3] > 0
        pad = np.pad(al, 1)
        nb_empty = (~pad[:-2, 1:-1]) | (~pad[2:, 1:-1]) | (~pad[1:-1, :-2]) | (~pad[1:-1, 2:])
        nb_full = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
        m = (al & nb_empty) if inner else ((~al) & nb_full)
        if skip_rows_below is not None:
            m[skip_rows_below:, :] = False
        self.a[m] = rgba(c)

    def flip(self):
        o = Spr(self.w, self.h)
        o.a = self.a[:, ::-1].copy()
        return o

    def img(self):
        return Image.fromarray(self.a, "RGBA")


def strip(frames):
    """同じ大きさのコマを横に並べる"""
    w, h = frames[0].w, frames[0].h
    s = Spr(w * len(frames), h)
    for i, f in enumerate(frames):
        s.a[:, i * w:(i + 1) * w] = f.a
    return s


class Iso:
    """足場 w×h の物体の画像の中でのアイソメ投影。

    世界座標: X = gx 方向(1マス=16)、Y = gy 方向(1マス=16)、Z = 上(画素)。
    足場の上の頂点(X=Y=0)が画像の (16*h, H - 8*(w+h)) に来る = 画像の左端・下端が足場の左端・下端。
    床のマスと同じ画素の並びになるように、y は 0.5 ずらす。
    見える面: 正面 = Y が最大の面(左下 SW 向き)、側面 = X が最大の面(右下 SE 向き)、天面。
    """

    def __init__(self, spr, w=1, h=1, ox=None, oy=None):
        self.s = spr
        self.ox = 16 * h if ox is None else ox
        self.oy = (spr.h - 8 * (w + h) - 0.5) if oy is None else oy

    def P(self, X, Y, Z=0):
        return (self.ox + X - Y, self.oy + (X + Y) / 2 - Z)

    def poly3(self, pts, c):
        self.s.poly([self.P(*p) for p in pts], c)

    # 平面上の四角
    def front(self, X0, X1, Z0, Z1, Y, c):
        self.poly3([(X0, Y, Z0), (X1, Y, Z0), (X1, Y, Z1), (X0, Y, Z1)], c)

    def side(self, Y0, Y1, Z0, Z1, X, c):
        self.poly3([(X, Y0, Z0), (X, Y1, Z0), (X, Y1, Z1), (X, Y0, Z1)], c)

    def top(self, X0, X1, Y0, Y1, Z, c):
        self.poly3([(X0, Y0, Z), (X1, Y0, Z), (X1, Y1, Z), (X0, Y1, Z)], c)

    def box(self, X0, Y0, X1, Y1, Z0, Z1, ramp):
        """ramp = (天面, 正面, 側面)"""
        t, f, sd = ramp
        self.front(X0, X1, Z0, Z1, Y1, f)
        self.side(Y0, Y1, Z0, Z1, X1, sd)
        self.top(X0, X1, Y0, Y1, Z1, t)

    # 平面上に関数で模様を描く(fn は平面内の座標を受け取り色名/None を返す)
    def paint_front(self, X0, X1, Z0, Z1, Y, fn):
        pts = [self.P(X0, Y, Z0), self.P(X1, Y, Z0), self.P(X1, Y, Z1), self.P(X0, Y, Z1)]

        def g(cx, cy):
            X = cx - self.ox + Y
            Z = self.oy + (X + Y) / 2 - cy
            return fn(X, Z)
        self.s.poly_fn(pts, g)

    def paint_side(self, Y0, Y1, Z0, Z1, X, fn):
        pts = [self.P(X, Y0, Z0), self.P(X, Y1, Z0), self.P(X, Y1, Z1), self.P(X, Y0, Z1)]

        def g(cx, cy):
            Y = X - (cx - self.ox)
            Z = self.oy + (X + Y) / 2 - cy
            return fn(Y, Z)
        self.s.poly_fn(pts, g)

    def paint_top(self, X0, X1, Y0, Y1, Z, fn):
        pts = [self.P(X0, Y0, Z), self.P(X1, Y0, Z), self.P(X1, Y1, Z), self.P(X0, Y1, Z)]

        def g(cx, cy):
            d = cx - self.ox
            s = 2 * (cy - self.oy + Z)
            return fn((s + d) / 2, (s - d) / 2)
        self.s.poly_fn(pts, g)

    def diamond(self, X0, Y0, X1, Y1, c, Z=0):
        self.top(X0, X1, Y0, Y1, Z, c)

    def vline(self, X, Y, Z0, Z1, c):
        """縦の柱(1px 幅)"""
        x, y0 = self.P(X, Y, Z0)
        _, y1 = self.P(X, Y, Z1)
        self.s.rect(int(np.floor(x)), int(np.floor(y1)), int(np.floor(x)), int(np.floor(y0)) - 1, c)


# ---- 3x5 ドットフォント(必要な字だけ)
FONT = {
    "0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
    "2": ["##.", "..#", ".#.", "#..", "###"], "3": ["##.", "..#", ".#.", "..#", "##."],
    "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "##.", "..#", "##."],
    "x": ["...", "#.#", ".#.", "#.#", "..."], "Z": ["###", "..#", ".#.", "#..", "###"],
    "z": ["...", "###", ".#.", "#..", "###"], "?": ["##.", "..#", ".#.", "...", ".#."],
    "!": [".#.", ".#.", ".#.", "...", ".#."], "+": ["...", ".#.", "###", ".#.", "..."],
    "-": ["...", "...", "###", "...", "..."], "G": [".##", "#..", "#.#", "#.#", ".##"],
    "A": [".#.", "#.#", "###", "#.#", "#.#"], "M": ["#.#", "###", "###", "#.#", "#.#"],
    "E": ["###", "#..", "##.", "#..", "###"], "V": ["#.#", "#.#", "#.#", "#.#", ".#."],
    "S": [".##", "#..", ".#.", "..#", "##."], "P": ["##.", "#.#", "##.", "#..", "#.."],
    "O": [".#.", "#.#", "#.#", "#.#", ".#."], "N": ["#.#", "###", "###", "###", "#.#"],
    "U": ["#.#", "#.#", "#.#", "#.#", "###"], "H": ["#.#", "#.#", "###", "#.#", "#.#"],
    "I": ["###", ".#.", ".#.", ".#.", "###"], "T": ["###", ".#.", ".#.", ".#.", ".#."],
}


def text(spr, s, x, y, c):
    for ch in s:
        g = FONT.get(ch)
        if g:
            for j, row in enumerate(g):
                for i, v in enumerate(row):
                    if v == "#":
                        spr.px(x + i, y + j, c)
        x += 4


def floor_tile_mask():
    """床のひし形(32x16)の画素マスク。上の頂点は列15/16の行0、下は行14。"""
    s = Spr(32, 16)
    Iso(s).diamond(0, 0, 16, 16, "WHT")
    return s.a[:, :, 3] > 0
