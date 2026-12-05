"""筐体 m_<id>.png。正面は左下(SW)= Y が最大の面。4コマ = 待機中の画面のちらつき。"""
import math
from .core import Spr, Iso, strip, RAINBOW

# 1コマの大きさと足場
MACHINES = {
    "fighter": (1, 1, 56), "shooter": (1, 1, 56), "puzzle": (1, 1, 40), "rhythm": (1, 1, 52),
    "pinball": (1, 1, 48), "crane": (1, 1, 60), "racing": (2, 1, 56), "dance": (2, 1, 60),
    "medal": (2, 1, 56), "hockey": (2, 1, 36), "photo": (2, 1, 64), "bigcrane": (2, 1, 64),
    "change": (1, 1, 48), "vending": (1, 1, 52), "bench": (1, 1, 28), "plant": (1, 1, 40),
}

RED = ("RED2", "RED", "RED0")
BLU = ("BLU2", "BLU", "BLU0")
GRN = ("GRN2", "GRN", "GRN0")
ORA = ("YEL", "ORA", "ORA0")
YEL = ("YEL2", "YEL", "YEL0")
PNK = ("PNK2", "PNK", "MAGD")
VIO = ("VIO2", "VIO", "VIO0")
CYA = ("CYA2", "CYA", "CYAD")
GRY = ("G2", "G1", "G0")
DRK = ("G0", "BLK", "N0")


def new(mid):
    w, h, H = MACHINES[mid]
    s = Spr(16 * (w + h), H)
    iso = Iso(s, w, h)
    # 足場の影(床より暗いひし形)
    iso.diamond(0, 0, 16 * w, 16 * h, "N0")
    return s, iso, w, h, H


def finish(s):
    s.outline("OUT", inner=True)
    return s


def bezel_screen(iso, X0, X1, Z0, Z1, Y, fn, bez="OUT"):
    iso.front(X0 - 1, X1 + 1, Z0 - 1, Z1 + 1, Y, bez)
    iso.paint_front(X0, X1, Z0, Z1, Y, fn)


def neon_edge_front(iso, X, Y, Z0, Z1, c):
    iso.vline(X, Y, Z0, Z1, c)


# ---------------- アップライト筐体(格闘・シューティング)
def upright(mid, f, ramp, neon, screen_fn, marquee_fn):
    s, iso, *_ = new(mid)
    # 本体
    iso.box(1, 0, 15, 11, 0, 34, ramp)
    # 下の蹴込み(少し引っ込んだ黒)と コイン投入口
    iso.front(2, 14, 0, 2, 11, "OUT")
    iso.front(6, 10, 4, 10, 11, "BLK")
    iso.front(7, 8, 6, 8, 11, "ORA" if f % 2 == 0 else "YEL")
    iso.front(9, 10, 6, 8, 11, "ORA" if f % 2 == 1 else "YEL")
    # 操作パネル(手前にせり出す)
    iso.box(1, 11, 15, 15, 12, 15, ("G1", ramp[2], "OUT"))
    p = iso
    # レバーとボタン(パネルの天面)
    lx, ly = p.P(4.5, 13, 15)
    iso.s.px(lx, ly - 1, "OUT"); iso.s.px(lx, ly - 2, ramp[1] if ramp[1] != "RED" else "RED2")
    iso.s.px(lx + 1, ly - 2, "WHT")
    for k, c in enumerate(["CYA", "YEL", "MAG"]):
        bx, by = p.P(8 + 2.2 * k, 13.2, 15)
        iso.s.px(bx, by, c)
    # 画面(少し引っ込める: 縁を黒で)
    bezel_screen(iso, 3, 13, 16, 29, 11, lambda X, Z: screen_fn(X - 3, Z - 16, f))
    # マーキー(上の看板、光る)
    iso.box(1, 0, 15, 12, 30, 37, (ramp[0], ramp[1], ramp[2]))
    iso.paint_front(2, 14, 31, 36, 12, lambda X, Z: marquee_fn(X - 2, Z - 31, f))
    # 側面のネオンの線とサイドアート
    iso.paint_side(0, 11, 2, 30, 15, lambda Y, Z: neon if abs(Z - (6 + Y * 1.6)) < 0.8 else None)
    iso.paint_side(0, 11.6, 31, 36, 15, lambda Y, Z: neon if abs(Z - 33.5) < 0.6 else None)
    # 正面の左のふちにネオン
    neon_edge_front(iso, 1, 11, 2, 30, neon)
    return finish(s)


def fighter(f):
    def screen(u, v, f):
        # u: 0..10 横, v: 0..13 縦(下から)
        if v < 2:
            return "VIO0"
        if v < 3:
            return "G0"
        # 背景: 夕焼けの街
        bg = "N1" if v > 8 else "VIO0"
        if 8 < v < 10 and int(u) % 3 == 0:
            bg = "N2"
        # 体力ゲージ
        if v > 11.2:
            if u < 4.6:
                return "YEL" if u > 4.6 - (4 - f % 2) else "RED0"
            if u > 5.4:
                return "YEL" if u < 5.4 + (4 - (f // 2)) else "RED0"
            return "OUT"
        # 2人の小さなキャラ(2x5)
        a = [2.5, 3.5, 3.0, 4.0][f]
        b = [7.5, 6.5, 7.0, 6.0][f]
        if a <= u < a + 1.6 and 3 <= v < 8:
            return "RED2" if v > 6 else "RED"
        if b <= u < b + 1.6 and 3 <= v < 8:
            return "BLU2" if v > 6 else "BLU"
        # 突きのこぶし
        if f in (1, 3) and a + 1.6 <= u < a + 3.0 and 5.5 <= v < 6.5:
            return "RED2"
        if f == 3 and abs(u - (a + 3.6)) < 0.8 and abs(v - 6) < 1.2:
            return "WHT"   # ヒットの光
        return bg

    def marquee(u, v, f):
        # 「VS」の代わりに稲妻のジグザグ
        if abs(v - 2.5 - 1.5 * math.sin(u * 1.4 + f)) < 0.7:
            return "YEL2" if f % 2 == 0 else "WHT"
        return "RED0" if v < 1 else ("ORA" if v > 4 else "RED")
    return upright("fighter", f, RED, "MAG", screen, marquee)


def shooter(f):
    stars = [(1, 3), (4, 11), (8, 6), (6, 1), (9, 12), (2, 8), (5, 4)]

    def screen(u, v, f):
        # 星が下へ流れる
        for sx, sy in stars:
            if int(u) == sx and int((v + f * 2) % 13) == sy:
                return "WHT" if (sx + f) % 3 else "CYA"
        # 自機
        cx = [4.5, 5.5, 6.0, 5.0][f]
        if abs(u - cx) < 0.6 and 1 <= v < 4:
            return "CYA2"
        if abs(u - cx) < 1.7 and 1 <= v < 2.5:
            return "CYA"
        # 弾
        if abs(u - cx) < 0.5 and int(v) in ((5 + f * 2) % 12, (9 + f * 2) % 12):
            return "YEL"
        # 敵の編隊
        for k in range(3):
            ex = 1.5 + k * 3.5 + [0, 0.7, 1.2, 0.7][f]
            if abs(u - ex) < 1.1 and 9.5 <= v < 11.2:
                return "RED" if k != 1 else "MAG"
        return "N0" if v < 6 else "BLU0"

    def marquee(u, v, f):
        # 惑星と流れ星
        if (u - 9) ** 2 + (v - 2.5) ** 2 * 1.4 < 5:
            return "BLU2" if v > 2.5 else "CYA"
        if abs(v - (4 - u * 0.4)) < 0.5 and int(u) == (2 + f * 2) % 8:
            return "WHT"
        return "BLU0" if v > 1 else "N0"
    return upright("shooter", f, BLU, "CYA", screen, marquee)


# ---------------- 落ち物パズル(テーブル筐体: 画面が天面)
def puzzle(f):
    s, iso, *_ = new("puzzle")
    # 台の脚(中央の太い柱)
    iso.box(4, 4, 12, 12, 0, 12, ("GRN0", "GRN0", "N0"))
    iso.front(5, 11, 2, 10, 12, "OUT")
    iso.front(6, 10, 3, 9, 12, "GRN0")
    # 天板
    iso.box(1, 1, 15, 15, 12, 19, GRN)
    iso.paint_front(1, 15, 12, 19, 15, lambda X, Z: "GRN2" if abs(Z - 16) < 0.6 else None)
    iso.paint_side(1, 15, 12, 19, 15, lambda Y, Z: "CYA" if abs(Z - 16) < 0.6 else None)
    # 天面の画面: 6列 × 5段 のブロック、ピースが手前(Y+)へ落ちる
    cols = ["RED", "YEL", "BLU", "MAG", "CYA", "ORA"]
    pile = {(0, 4): 0, (1, 4): 2, (2, 4): 2, (4, 4): 3, (5, 4): 1, (0, 3): 4, (4, 3): 5, (5, 3): 5, (5, 2): 0}
    piece_y = [0, 1, 2, 3][f]

    def scr(X, Y):
        # 画面は X 3..13, Y 2.5..12.5 、2単位で1マス
        if not (3 <= X < 13 and 2.5 <= Y < 12.5):
            if 2 <= X < 14 and 1.6 <= Y < 13.4:
                return "OUT"
            if Y >= 13.4 and 4 <= X < 12:
                # 手前のボタン
                if abs(X - 5) < 0.9:
                    return "RED"
                if abs(X - 8) < 0.9:
                    return "YEL"
                if abs(X - 11) < 0.9:
                    return "BLU"
            return None
        c, r = int((X - 3) // (10 / 6)), int((Y - 2.5) // 2)
        if (c, r) in pile:
            return cols[pile[(c, r)]]
        if r == piece_y and c in (2, 3):
            return "GRN2"
        if f == 3 and r == 4 and c == 3:
            return "WHT"
        return "N0" if (c + r) % 2 else "BLU0"
    iso.paint_top(1, 15, 1, 15, 19, scr)
    return finish(s)


# ---------------- 太鼓リズム
def rhythm(f):
    s, iso, *_ = new("rhythm")
    iso.box(1, 0, 15, 9, 0, 34, ORA)
    # 画面: 音符が左へ流れる
    def scr(u, v):
        if 4 < v < 7:
            lane = "N1"
            if u < 2.2:
                return "WHT" if abs(v - 5.5) < 1 else "G1"  # 判定の輪
            for k in range(3):
                nx = (2.5 + k * 3.5 - f * 0.9) % 10 + 0.5
                if (u - nx) ** 2 + (v - 5.5) ** 2 < 1.6:
                    return "RED" if k != 1 else "BLU"
            return lane
        if v >= 7:
            return "ORA0" if v < 8 else "N0"
        # 下: 太鼓のキャラ(丸顔)
        if (u - 7.5) ** 2 + (v - 2) ** 2 < 2.5:
            return "WHT"
        return "VIO0"
    bezel_screen(iso, 3, 13, 20, 30, 9, lambda X, Z: scr(X - 3, Z - 20))
    # 上のちょうちん風の飾り
    for k in range(4):
        x = 3 + k * 3.3
        lit = (k + f) % 2 == 0
        iso.paint_front(x, x + 2, 31, 33, 9, lambda X, Z, lit=lit: "YEL2" if lit else "ORA")
    # 太鼓の台
    iso.box(2, 9, 14, 15, 0, 9, ("BRN", "ORA0", "BRN"))
    # 太鼓: 胴(横に寝た円柱)を台の上に、正面に皮
    iso.box(3, 9, 13, 14, 9, 19, ("ORA0", "RED0", "BRN"))
    def head(X, Z):
        r2 = (X - 8) ** 2 + (Z - 14) ** 2
        if r2 < 3.0:
            return "YEL" if f in (1, 3) else "ORA"
        if r2 < 12 and f in (1, 3) and r2 > 9:
            return "YEL2"
        if r2 < 18:
            return "WHT" if Z > 13 else "G2"
        if r2 < 26:
            return "OUT" if int(math.degrees(math.atan2(Z - 14, X - 8))) // 30 % 2 else "BRN"
        return None
    iso.paint_front(2.5, 13.5, 8.5, 19.5, 14, head)
    # ばち
    bx, by = iso.P(13, 12, 20)
    s.line(bx, by, bx + 3, by - 3, "BRN")
    s.px(bx + 3, by - 4, "RED")
    iso.vline(1, 9, 2, 32, "ORA")
    return finish(s)


# ---------------- ピンボール
def pinball(f):
    s, iso, *_ = new("pinball")
    # 脚
    for (x, y) in [(4, 4), (12, 4), (4, 14), (12, 14)]:
        iso.box(x - 1, y - 1, x, y, 0, 9, ("G1", "G1", "G0"))
    # 台
    iso.box(3, 3, 13, 15, 9, 14, YEL)
    lights = ["RED", "CYA", "MAG", "GRN"]

    def field(X, Y):
        if X < 4 or X > 12 or Y < 4 or Y > 14:
            return "YEL0"
        # フリッパー(手前)
        if 12 < Y < 13.4:
            if 5 < X < 7.6 and abs(Y - (12.4 + (X - 5) * 0.3)) < 0.6:
                return "WHT"
            if 8.4 < X < 11 and abs(Y - (12.4 + (11 - X) * 0.3)) < 0.6:
                return "WHT"
        # バンパー3つ(光る)
        for k, (bx, by) in enumerate([(6, 6.5), (10, 6.5), (8, 9)]):
            r2 = (X - bx) ** 2 + (Y - by) ** 2
            if r2 < 1.8:
                return lights[(k + f) % 4] if (k + f) % 2 == 0 else "WHT"
            if r2 < 3.2:
                return "OUT"
        # 玉
        bpos = [(7, 11), (9, 8), (8, 5.5), (6.5, 9)][f]
        if (X - bpos[0]) ** 2 + (Y - bpos[1]) ** 2 < 0.8:
            return "G2"
        return "N1" if int(X + Y) % 4 else "BLU0"
    iso.paint_top(3, 13, 3, 15, 14, field)
    # 正面のコイン口とボタン
    iso.front(7, 9, 10, 12, 15, "ORA")
    iso.front(3, 4, 11, 13, 15, "RED")
    # バックボックス
    iso.box(3, 1, 13, 4, 14, 31, YEL)
    def glass(u, v):
        if v > 13:
            return "MAG" if int(u + f) % 3 else "WHT"
        # 星の絵
        if abs(u - 5) + abs(v - 7) * 0.8 < 3.5 - (f % 2):
            return "YEL2"
        if (int(u) + int(v) + f) % 5 == 0:
            return "VIO"
        return "VIO0"
    iso.paint_front(4, 12, 16, 30, 4, lambda X, Z: glass(X - 4, Z - 16))
    iso.vline(3, 15, 9, 14, "MAG")
    return finish(s)


# ---------------- クレーン(ピンクのガラス箱)
def glass_case(iso, X0, Y0, X1, Y1, Z0, Z1, frame_col, inner_back, inner_floor, f, prizes, claw_x, claw_drop, glare):
    # 奥の内壁(ガラス越しに見える)
    iso.paint_side(Y0, Y1, Z0, Z1, X0, lambda Y, Z: inner_back if int(Y + Z) % 7 else frame_col[2])
    iso.paint_front(X0, X1, Z0, Z1, Y0, lambda X, Z: inner_back if int(X + Z) % 7 else frame_col[2])
    # 中の床
    iso.top(X0, X1, Y0, Y1, Z0, inner_floor)
    # 景品の山(奥から手前へ)
    for (px, py, r, c1, c2) in sorted(prizes, key=lambda p: p[0] + p[1]):
        cx, cy = iso.P(px, py, Z0 + r)
        iso.s.ellipse(cx, cy, r * 1.15, r, "OUT")
        iso.s.ellipse(cx, cy, r * 1.15 - 0.8, r - 0.8, c1)
        iso.s.ellipse(cx - 0.6, cy - 0.6, max(r * 0.45, 0.8), max(r * 0.4, 0.8), c2)
        iso.s.px(cx - 1, cy, "OUT"); iso.s.px(cx + 1, cy, "OUT")   # 目
    # 取り出し口
    # アーム: 天井のレール → ケーブル → つめ
    ax, ay = iso.P(claw_x, (Y0 + Y1) / 2, Z1 - 1)
    _, by = iso.P(claw_x, (Y0 + Y1) / 2, Z1 - 1 - claw_drop)
    iso.s.rect(int(ax), int(ay), int(ax), int(by), "G1")
    iso.s.rect(int(ax) - 2, int(by), int(ax) + 2, int(by) + 1, "G2")
    iso.s.px(ax - 2, by + 2, "G1"); iso.s.px(ax + 2, by + 2, "G1")
    iso.s.px(ax - 3, by + 3, "G1"); iso.s.px(ax + 3, by + 3, "G1")
    iso.s.px(ax, by, "YEL")
    # 柱(手前の角3本)とガラスの映り込み
    for (x, y) in [(X1, Y1), (X0, Y1), (X1, Y0)]:
        iso.vline(x - (0.5 if x == X1 else -0.5), y - (0.5 if y == Y1 else -0.5), Z0, Z1, frame_col[0])
    iso.paint_front(X0 + 1, X1 - 1, Z0, Z1, Y1, lambda X, Z: glare if abs((X * 1.0 + Z * 0.8) % 11 - 2) < 0.5 else None)
    iso.paint_side(Y0 + 1, Y1 - 1, Z0, Z1, X1, lambda Y, Z: glare if abs(((16 - Y) + Z * 0.8) % 13 - 3) < 0.5 else None)


def crane(f):
    s, iso, *_ = new("crane")
    iso.box(1, 1, 15, 15, 0, 15, PNK)
    # 景品の取り出し口・ボタン
    iso.front(3, 7, 3, 8, 15, "OUT")
    iso.front(4, 6, 4, 6, 15, "MAGD")
    iso.front(9, 11, 9, 11, 15, "CYA" if f % 2 else "WHT")
    iso.front(12, 14, 9, 11, 15, "MAG" if f % 2 == 0 else "WHT")
    prizes = [(5, 5, 2.4, "BRN", "ORA"), (10, 4, 2.2, "YEL", "YEL2"), (4, 10, 2.0, "BLU", "BLU2"),
              (8, 8, 2.4, "PNK", "PNK2"), (11, 10, 2.0, "GRN", "GRN2"), (7, 12, 1.8, "WHT", "G2")]
    cx = [6, 8, 10, 8][f]
    drop = [5, 7, 5, 3][f]
    glass_case(iso, 1, 1, 15, 15, 15, 38, ("PNK2", "PNK", "MAGD"), "P0", "P1", f, prizes, cx, drop, "PNK2")
    # 屋根と看板
    iso.box(1, 1, 15, 15, 38, 43, PNK)
    iso.paint_front(1, 15, 38, 43, 15, lambda X, Z: ("WHT" if (int(X) + f) % 3 == 0 else "MAG") if abs(Z - 40.5) < 1.2 else None)
    iso.paint_side(1, 15, 38, 43, 15, lambda Y, Z: ("WHT" if (int(Y) + f) % 3 == 0 else "MAG") if abs(Z - 40.5) < 1.2 else None)
    return finish(s)


def bigcrane(f):
    s, iso, *_ = new("bigcrane")
    iso.box(1, 1, 31, 15, 0, 13, VIO)
    iso.front(3, 9, 2, 8, 15, "OUT")
    iso.front(4, 8, 3, 6, 15, "VIO0")
    for k in range(3):
        on = (k + f) % 3 == 0
        iso.front(14 + k * 4, 16 + k * 4, 8, 10, 15, "WHT" if on else ["CYA", "MAG", "YEL"][k])
    prizes = [(6, 5, 3.4, "PNK", "PNK2"), (14, 4, 3.0, "BRN", "ORA"), (23, 5, 3.4, "YEL", "YEL2"),
              (28, 9, 2.6, "BLU", "BLU2"), (9, 11, 3.0, "WHT", "G2"), (19, 10, 3.6, "GRN", "GRN2")]
    cx = [8, 14, 20, 26][f]
    drop = [6, 8, 6, 4][f]
    glass_case(iso, 1, 1, 31, 15, 13, 34, ("VIO2", "VIO", "VIO0"), "P0", "VIO0", f, prizes, cx, drop, "VIO2")
    iso.box(1, 1, 31, 15, 34, 39, VIO)
    iso.paint_front(1, 31, 34, 39, 15, lambda X, Z: (["MAG", "CYA", "YEL", "WHT"][(int(X // 2) + f) % 4]) if abs(Z - 36.5) < 1.2 else None)
    iso.paint_side(1, 15, 34, 39, 31, lambda Y, Z: ("MAG" if (int(Y // 2) + f) % 2 else "WHT") if abs(Z - 36.5) < 1.2 else None)
    return finish(s)


# ---------------- レース(座席つき、赤黒、2人並び)
def racing(f):
    s, iso, *_ = new("racing")
    # 本体(奥)
    iso.box(1, 0, 31, 7, 0, 25, ("RED2", "RED", "RED0"))
    iso.paint_front(1, 31, 0, 25, 7, lambda X, Z: "OUT" if (Z < 12 and int(X // 2) % 2 == 0 and abs(Z - 11) < 1) else None)

    def road(u, v, k):
        # u 0..11, v 0..10
        if v > 6.5:
            return "BLU0" if v < 9 else "N0"
        half = 1 + (6.5 - v) * 0.75
        mid = 5.5
        if abs(u - mid) < half:
            if abs(u - mid) < 0.5 and int(v + f * 1.5 + k) % 3 == 0:
                return "WHT"
            if abs(u - mid) > half - 0.8:
                return "RED" if int(v + f) % 2 else "WHT"
            # 前の車
            cx = mid + [1.5, 0.8, -0.5, 0.5][(f + k) % 4]
            if abs(u - cx) < 1.0 and 3 < v < 4.6:
                return "YEL" if k == 0 else "CYA"
            return "G0"
        return "GRN0"
    for k, x0 in enumerate((3, 18)):
        bezel_screen(iso, x0, x0 + 11, 12, 22, 7, lambda X, Z, x0=x0, k=k: road(X - x0, Z - 12, k))
    # 上の看板(チェッカー)
    iso.box(1, 0, 31, 8, 25, 31, DRK)
    iso.paint_front(2, 30, 26, 30, 8, lambda X, Z: ("WHT" if (int(X // 2) + int((Z - 26) // 2)) % 2 else "BLK") if Z < 28 else ("RED" if (int(X) + f) % 4 else "YEL"))
    iso.vline(1, 8, 26, 31, "MAG")
    # ハンドル(画面の前)
    for x0 in (8.5, 23.5):
        hx, hy = iso.P(x0, 8, 12)
        s.ellipse(hx, hy, 2.6, 2.6, "OUT")
        s.ellipse(hx, hy, 1.2, 1.2, "G1")
        s.px(hx, hy, "OUT")
    # 座席(手前が背もたれ)
    for x0 in (3, 18):
        iso.box(x0, 9, x0 + 11, 15, 0, 5, ("BLK", "OUT", "OUT"))
        iso.box(x0 + 1, 9, x0 + 10, 13, 5, 7, ("RED0", "RED0", "BLK"))
        iso.box(x0 + 1, 13, x0 + 10, 15, 5, 15, ("BLK", "RED", "RED0"))
        iso.paint_front(x0 + 1, x0 + 10, 5, 15, 15, lambda X, Z, x0=x0: "BLK" if abs(X - (x0 + 5.5)) < 1.2 else None)
    return finish(s)


# ---------------- ダンス(虹色の踏み台)
def dance(f):
    s, iso, *_ = new("dance")
    # 奥の筐体
    iso.box(2, 0, 30, 5, 0, 33, DRK)
    # スピーカー
    for x0 in (3, 25):
        iso.paint_front(x0, x0 + 4, 4, 30, 5, lambda X, Z, x0=x0: ("G1" if ((X - x0 - 2) ** 2 + ((Z - 4) % 8 - 4) ** 2) < 2.2 else "G0") if ((X - x0 - 2) ** 2 + ((Z - 4) % 8 - 4) ** 2) < 3.8 else "OUT")
    # 画面: 矢印が上へ流れる
    arrows = ["MAG", "CYA", "GRN", "YEL"]

    def scr(u, v):
        lane = int(u // 3.6)
        if lane > 3:
            return "N0"
        lu = u - lane * 3.6 - 1.8
        if v > 10:
            return "G1" if abs(lu) < 1.0 else "N0"   # 判定の枠
        for k in range(2):
            ay = (v + f * 3 + lane * 4 + k * 7) % 14
            if ay < 2 and abs(lu) < 1.0 + (2 - ay) * 0.3 and (lane + k + f) % 3 != 2:
                return arrows[lane]
        return "VIO0" if int(v + f) % 4 else "N1"
    bezel_screen(iso, 8, 23, 15, 29, 5, lambda X, Z: scr(X - 8, Z - 15))
    # 上のアーチ(虹)
    iso.paint_front(2, 30, 30, 33, 5, lambda X, Z: RAINBOW[int((X + f * 3) // 3.5) % 8])
    iso.paint_side(0, 5, 0, 33, 30, lambda Y, Z: RAINBOW[int((Z + f * 3) // 4) % 8] if Y > 3.8 else None)
    # 手すり
    iso.vline(3, 6, 3, 16, "G2")
    iso.vline(29, 6, 3, 16, "G2")
    # 踏み台2枚: 3x3 のパネル、矢印のパネルは虹色に光る
    lit_seq = [(0, 1), (1, 0), (2, 1), (1, 2)]
    for pad, x0 in enumerate((1, 17)):
        iso.box(x0, 6, x0 + 14, 16, 0, 3, ("G0", "G0", "N0"))

        def pfn(X, Y, x0=x0, pad=pad):
            c, r = int((X - x0 - 0.5) // 4.4), int((Y - 6.5) // 3.1)
            if not (0 <= c < 3 and 0 <= r < 3):
                return "OUT"
            lu, lv = (X - x0 - 0.5) - c * 4.4, (Y - 6.5) - r * 3.1
            if lu < 0.5 or lv < 0.5:
                return "OUT"
            if (c + r) % 2 == 1:   # 矢印のパネル(上下左右)
                idx = (c * 3 + r + pad * 2) % 8
                lit = lit_seq[(f + pad) % 4] == (c, r)
                return "WHT" if lit else RAINBOW[idx]
            return "BLK" if (c, r) != (1, 1) else "N2"
        iso.paint_top(x0 + 0.5, x0 + 13.7, 6.5, 15.8, 3, pfn)
    return finish(s)


# ---------------- メダル落とし(金)
def medal(f):
    s, iso, *_ = new("medal")
    iso.box(1, 1, 31, 15, 0, 16, YEL)
    # 前面: 払い出し口(メダルが溜まる)とボタン
    iso.front(4, 12, 3, 8, 15, "OUT")
    iso.paint_front(5, 11, 4, 7, 15, lambda X, Z: "YEL2" if int(X * 2 + Z) % 3 else "YEL0")
    iso.front(20, 28, 9, 13, 15, "ORA0")
    for k in range(3):
        on = (k + f) % 3 == 0
        iso.front(21 + k * 2.5, 22.5 + k * 2.5, 10, 12, 15, "WHT" if on else "RED")
    iso.paint_front(1, 31, 14, 15.5, 15, lambda X, Z: "ORA" if (int(X) + f) % 2 else "YEL2")
    # ガラスの中: 段とメダルとプッシャー
    iso.top(2, 30, 2, 14, 16, "YEL0")
    push = [0, 1.5, 3, 1.5][f]
    iso.box(4, 2, 28, 5 + push, 16, 19, ("G2", "G1", "G0"))

    def stage(X, Y):
        if Y < 5 + push + 0.5:
            return None
        if int(X * 1.3 + Y * 2.1) % 5 == 0 or int(X * 0.7 + Y * 3.3 + 1) % 7 == 0:
            return "YEL2"
        return "ORA0"
    iso.paint_top(3, 29, 2, 14, 16, stage)
    # ガラスのふた(枠と天井)
    iso.box(1, 1, 31, 3, 16, 30, YEL)
    iso.paint_front(1, 31, 16, 30, 3, lambda X, Z: "VIO0" if 3 < X < 29 and Z < 28 else None)
    iso.paint_front(4, 28, 18, 27, 3, lambda X, Z: ("YEL" if (X - 16) ** 2 / 30 + (Z - 22.5) ** 2 / 10 < 1 else None))
    iso.paint_front(4, 28, 18, 27, 3, lambda X, Z: ("ORA" if abs((X - 16) ** 2 / 30 + (Z - 22.5) ** 2 / 10 - 1) < 0.25 else None))
    iso.vline(1.5, 14.5, 16, 30, "YEL2")
    iso.vline(30.5, 14.5, 16, 30, "YEL")
    iso.vline(30.5, 1.5, 16, 30, "YEL0")
    iso.top(1, 31, 1, 15, 30, "YEL2")
    # 天井の電球(順に点く)
    iso.paint_top(1, 31, 1, 15, 30, lambda X, Y: ("WHT" if (int(X // 3) + f) % 2 == 0 else "ORA") if (abs(Y - 14) < 0.9 or abs(X - 30) < 0.9) and int(X) % 3 == 0 else None)
    iso.paint_front(1, 31, 16, 30, 15, lambda X, Z: "YEL2" if (int(X * 1.0 + Z * 0.8) % 12 == 0 and 3 < X < 29) else None)
    return finish(s)


# ---------------- エアホッケー(水色の台、低い)
def hockey(f):
    s, iso, *_ = new("hockey")
    for (x, y) in [(5, 4), (27, 4), (5, 13), (27, 13)]:
        iso.box(x - 1.5, y - 1.5, x + 0.5, y + 0.5, 0, 6, ("G1", "G1", "G0"))
    iso.box(1, 1, 31, 15, 6, 11, CYA)
    iso.paint_front(1, 31, 6, 11, 15, lambda X, Z: "WHT" if abs(Z - 8.5) < 0.5 and (int(X) + f) % 4 else None)
    pk = [(10, 8), (16, 6), (22, 9), (16, 11)][f]
    ml = [(6, 8), (8, 7), (7, 10), (9, 9)][f]
    mr = [(26, 8), (24, 9), (25, 6), (23, 8)][f]

    def top(X, Y):
        if X < 2 or X > 30 or Y < 2 or Y > 14:
            return "G2"
        if (X < 3 or X > 29) and 6 < Y < 10:
            return "OUT"    # ゴール
        if abs(X - 16) < 0.4:
            return "RED"
        if abs(((X - 16) ** 2 + (Y - 8) ** 2) ** 0.5 - 3) < 0.4:
            return "RED"
        if (X - pk[0]) ** 2 + (Y - pk[1]) ** 2 < 1.2:
            return "OUT"
        if (X - ml[0]) ** 2 + (Y - ml[1]) ** 2 < 2.4:
            return "RED2" if (X - ml[0]) ** 2 + (Y - ml[1]) ** 2 < 0.8 else "RED"
        if (X - mr[0]) ** 2 + (Y - mr[1]) ** 2 < 2.4:
            return "BLU2" if (X - mr[0]) ** 2 + (Y - mr[1]) ** 2 < 0.8 else "BLU"
        if int(X) % 3 == 0 and int(Y) % 3 == 0:
            return "CYA"    # 空気の穴
        return "CYA2"
    iso.paint_top(1, 31, 1, 15, 11, top)
    return finish(s)


# ---------------- プリントシール機(パステルのカーテン)
def photo(f):
    s, iso, *_ = new("photo")
    iso.box(1, 1, 31, 15, 0, 34, ("WHT", "PNK2", "VIO2"))
    # 左側: 見本の写真とお金の口
    for k in range(3):
        for j in range(2):
            x0, z0 = 2.5 + k * 3.3, 16 + j * 7
            iso.front(x0, x0 + 2.6, z0, z0 + 5, 15, "WHT")
            iso.paint_front(x0 + 0.4, x0 + 2.2, z0 + 0.6, z0 + 4.4, 15,
                            lambda X, Z, x0=x0, z0=z0, kk=k + j: ("SKN" if (X - x0 - 1.3) ** 2 + (Z - z0 - 2.8) ** 2 < 0.9 else ["CYA2", "PNK", "YEL2", "VIO2"][kk % 4]))
    iso.front(4, 9, 6, 10, 15, "G1")
    iso.front(5, 8, 7, 8, 15, "OUT")
    # カーテン(波のひだ)
    def curtain(X, Z):
        w = math.sin((X - 13) * 1.6 + Z * 0.05)
        sway = 0.4 * math.sin(f * math.pi / 2 + X)
        if Z < 2 + sway:
            return None
        return "PNK" if w + sway * 0.5 > 0.2 else ("PNK2" if w > -0.6 else "MAGD")
    iso.front(13, 30, 1, 31, 15, "OUT")
    iso.paint_front(13.5, 29.5, 1, 30, 15, curtain)
    iso.paint_front(13, 30, 29, 31, 15, lambda X, Z: "G2")
    # 側面のパステルのしま
    iso.paint_side(1, 15, 0, 34, 31, lambda Y, Z: ["VIO2", "CYA2", "PNK2"][int((Y + Z * 0.5) // 3) % 3] if 4 < Z < 30 else None)
    # 上の看板: ハートと星が点滅
    iso.box(1, 1, 31, 16, 34, 40, ("PNK2", "PNK", "MAGD"))

    def sign(X, Z):
        for k in range(5):
            cx = 4 + k * 6
            on = (k + f) % 2 == 0
            dx, dz = X - cx, Z - 37
            if k % 2 == 0:
                # ハート
                if (dx * dx + (dz - abs(dx) * 0.7) ** 2) < 2.4:
                    return "WHT" if on else "MAG"
            elif abs(dx) + abs(dz) < 1.8 - 0.2 * (not on):
                return "YEL2" if on else "CYA"
        return None
    iso.paint_front(1, 31, 34, 40, 16, sign)
    iso.vline(1, 16, 34, 40, "MAG")
    return finish(s)


# ---------------- 両替機・自販機・ベンチ・観葉植物
def change(f):
    s, iso, *_ = new("change")
    iso.box(3, 2, 13, 12, 0, 30, GRY)
    # 表示窓(緑の数字)
    def disp(X, Z):
        if (int(X * 2) + (f if Z > 25.5 else 0)) % 3 == 0:
            return "BLK"
        return "GRN2" if f % 2 == 0 or Z < 25.5 else "GRN"
    iso.front(4, 12, 23, 28, 12, "OUT")
    iso.paint_front(4.5, 11.5, 24, 27, 12, disp)
    # お札の口・コイン
    iso.front(5, 11, 18, 19, 12, "OUT")
    iso.paint_front(5, 11, 10, 16, 12, lambda X, Z: "YEL" if (X - 8) ** 2 + (Z - 13) ** 2 < 6 else None)
    iso.paint_front(5, 11, 10, 16, 12, lambda X, Z: "YEL0" if abs((X - 8) ** 2 + (Z - 13) ** 2 - 2.5) < 1.2 else None)
    iso.front(5, 11, 3, 6, 12, "OUT")
    iso.front(6, 10, 3, 4, 12, "YEL0")
    # 上のランプ
    iso.box(6, 4, 10, 8, 30, 32, ("YEL2" if f % 2 == 0 else "ORA", "YEL", "YEL0"))
    iso.vline(3, 12, 1, 29, "CYA")
    return finish(s)


def vending(f):
    s, iso, *_ = new("vending")
    iso.box(1, 3, 15, 13, 0, 34, ("BLU2", "BLU", "BLU0"))
    cans = ["RED", "ORA", "GRN", "WHT", "CYA", "YEL"]

    def win(X, Z):
        row = int((Z - 18) // 5)
        lu = (X - 2.5) % 2.6
        if (Z - 18) % 5 > 3.4:
            return "G1"   # 棚
        if lu < 1.6:
            c = cans[(int((X - 2.5) // 2.6) + row * 2) % 6]
            if (Z - 18) % 5 > 2.6:
                return "G2"
            return c
        return "CYA2" if not (f == 2 and row == 1) else "WHT"
    iso.front(2, 14, 17, 32, 13, "OUT")
    iso.paint_front(2.5, 13.5, 18, 31, 13, win)
    # ボタン列
    for k in range(4):
        on = k == f
        iso.front(3 + k * 2.8, 4.4 + k * 2.8, 14.5, 15.8, 13, "YEL" if on else "BLU2")
    # 取り出し口
    iso.front(3, 13, 3, 7, 13, "OUT")
    iso.front(4, 12, 4, 5, 13, "N0")
    iso.front(11, 13, 9, 12, 13, "G1")
    # 側面の絵(しずく)
    iso.paint_side(3, 13, 4, 32, 15, lambda Y, Z: "CYA" if (Y - 8) ** 2 + (Z - 20) ** 2 * 0.5 < 6 else ("WHT" if (Y - 8) ** 2 + (Z - 20) ** 2 * 0.5 < 10 and Z > 20 else None))
    iso.vline(1, 13, 1, 33, "CYA")
    return finish(s)


def bench(f):
    s, iso, *_ = new("bench")
    for x in (3, 13):
        iso.box(x - 1, 5, x, 11, 0, 5, ("G1", "G1", "G0"))
    iso.box(1, 4, 15, 11, 5, 7, ("VIO2", "VIO", "VIO0"))
    iso.paint_top(1, 15, 4, 11, 7, lambda X, Y: "VIO" if int(X) % 5 == 0 else None)
    iso.box(1, 3, 15, 5, 7, 13, ("VIO2", "VIO", "VIO0"))
    iso.paint_front(1, 15, 7, 13, 5, lambda X, Z: "MAG" if abs(Z - 10) < 0.6 else None)
    return finish(s)


def plant(f):
    s, iso, *_ = new("plant")
    iso.box(5, 5, 11, 11, 0, 8, ("ORA", "ORA0", "BRN"))
    iso.box(4.5, 4.5, 11.5, 11.5, 7, 9, ("YEL0", "ORA", "ORA0"))
    iso.top(5.5, 10.5, 5.5, 10.5, 9, "BRN")
    cx, cy = iso.P(8, 8, 9)
    sw = [0, 1, 0, -1][f]
    # 葉(奥から順に)
    leaves = [(-6, -10, 3.6, 2.0), (6, -12, 3.6, 2.0), (-2, -19, 2.4, 3.6), (3, -17, 3.0, 2.2),
              (-5, -15, 3.0, 2.0), (1, -8, 3.2, 1.8), (-1, -13, 2.6, 2.6), (5, -6, 3.0, 1.6), (-6, -5, 3.0, 1.6)]
    for k, (dx, dy, rx, ry) in enumerate(leaves):
        x = cx + dx + (sw if dy < -11 else 0)
        y = cy + dy
        s.ellipse(x, y, rx + 0.8, ry + 0.8, "OUT")
    for k, (dx, dy, rx, ry) in enumerate(leaves):
        x = cx + dx + (sw if dy < -11 else 0)
        y = cy + dy
        s.ellipse(x, y, rx, ry, "GRN0" if k % 3 == 0 else "GRN")
        s.ellipse(x - rx * 0.3, y - ry * 0.4, rx * 0.45, max(ry * 0.35, 0.7), "GRN2")
    s.line(cx, cy - 1, cx, cy - 4, "GRN0")
    return finish(s)


DRAW = {
    "fighter": fighter, "shooter": shooter, "puzzle": puzzle, "rhythm": rhythm, "pinball": pinball,
    "crane": crane, "racing": racing, "dance": dance, "medal": medal, "hockey": hockey, "photo": photo,
    "bigcrane": bigcrane, "change": change, "vending": vending, "bench": bench, "plant": plant,
}


def machine(mid):
    frames = [DRAW[mid](f) for f in range(4)]
    w, h, H = MACHINES[mid]
    assert frames[0].w == 16 * (w + h) and frames[0].h == H
    return strip(frames)
