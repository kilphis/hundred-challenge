"""吹き出し・景品・アイコン・fx(小さい絵は文字列テンプレートで描く)"""
import math
from .core import Spr, strip, text

# 文字 → 色
CM = {
    "o": "OUT", "w": "WHT", "g": "G2", "G": "G1", "d": "G0", "k": "BLK",
    "r": "RED", "R": "RED2", "q": "RED0", "y": "YEL", "Y": "YEL2", "u": "YEL0",
    "b": "BLU", "B": "BLU2", "n": "BLU0", "c": "CYA", "C": "CYA2", "e": "CYAD",
    "p": "PNK", "P": "PNK2", "m": "MAG", "M": "MAGD", "v": "VIO", "V": "VIO2",
    "x": "GRN", "X": "GRN2", "z": "GRN0", "a": "ORA", "A": "ORA0",
    "s": "SKN", "S": "SKN0", "h": "BRN", "1": "N0", "2": "N1", "3": "N2",
}


def T(rows, w, h):
    s = Spr(w, h)
    s.tmpl(rows, CM)
    return s


# ---------------- 吹き出し 12x12 × 8
BUBBLE = [
    ".oooooooooo.",
    "owwwwwwwwwwo",
    "owwwwwwwwwwo",
    "owwwwwwwwwwo",
    "owwwwwwwwwwo",
    "owwwwwwwwwwo",
    "owwwwwwwwwwo",
    "owwwwwwwwwwo",
    ".oooowwooooo",
    "....owo.....",
    "....oo......",
    "............",
]
ICON_IN = {
    0: [".rr.rr.", "rRrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."],                     # ハート
    1: ["rr..rr.", "r....r.", ".......", ".......", "r....r.", "rr..rr."],                     # 怒り(すじ)
    2: [".uyyu..", "uyYYyu.", "uyuuyu.", "uyYYyu.", ".uyyu..", "......."],                     # お金
    3: ["..bbbb.", "..b..b.", "..b..b.", "bbb.bbb", "bbb.bbb", "......."],                     # 音符
    4: ["...c...", "..cc...", ".cCcc..", ".cccc..", "..cc...", "......."],                     # 汗
    5: ["...y...", "...Y...", "yYYwYYy", "...Y...", "...y.Y.", "......."],                     # キラキラ
    6: ["...bbb.", "....b..", "...bbb.", "bbb....", ".b.....", "bbb...."],                     # Zzz
    7: ["..vvv..", ".v...v.", ".....v.", "...vv..", ".......", "...v..."],                     # ?
}


def bubble(k):
    s = T(BUBBLE, 12, 12)
    if k == 1:
        # 怒りは吹き出しを赤みに
        for y in range(1, 8):
            for x in range(1, 11):
                if s.col(x, y) == "WHT":
                    s.px(x, y, "PNK2")
    s.tmpl(ICON_IN[k], CM, 2, 1)
    return s


def bubbles():
    return strip([bubble(k) for k in range(8)])


# ---------------- 景品 12x12 × 6
PRIZES = [
    [  # 0 小さいクマ
        "............",
        "..oo....oo..",
        ".ohho..ohho.",
        ".ohhoooohho.",
        "..ohhhhhho..",
        "..ohohhoho..",
        "..ohhaahho..",
        "...ohhoho...",
        "..ohhhhhho..",
        ".ohaohhoaho.",
        "..oohoohoo..",
        "....o..o....",
    ],
    [  # 1 ネコ(白)
        "............",
        ".oo......oo.",
        ".ogo....ogo.",
        ".oggoooogPo.",
        ".owwwwwwwwo.",
        ".owkwwwwkwo.",
        ".owwwppwwwo.",
        "..owwwwwwo..",
        "..owyywwwo..",
        ".owwwwwwwwo.",
        ".owwowwowwo.",
        "..oo.oo.oo..",
    ],
    [  # 2 お菓子(包み)
        "............",
        "............",
        "o.........o.",
        "ooo.oooo.ooo",
        "ompoppppopmo",
        "omppYpppYpmo",
        "ompppYpYppmo",
        "omppppYpppmo",
        "ooo.oooo.ooo",
        "o.........o.",
        "............",
        "............",
    ],
    [  # 3 フィギュア(台つき)
        "....ooo.....",
        "...oaaao....",
        "...oasso....",
        "...ooSso....",
        "..obbbbbo...",
        ".osbBBbbso..",
        "..obbbbbo...",
        "...ookoo....",
        "...ok.ko....",
        ".oooooooooo.",
        ".odGGGGGGdo.",
        ".oooooooooo.",
    ],
    [  # 4 大きいぬいぐるみ(うさぎ)
        "..oo...oo...",
        ".oPpo.oPpo..",
        ".oPpo.oPpo..",
        ".oPPoooPPo..",
        "oPPPPPPPPPo.",
        "oPkPPPPkPPo.",
        "oPPPPmPPPPo.",
        ".oPPPPPPPo..",
        "oPPpPPPpPPo.",
        "oPPPPPPPPPo.",
        "oPpPPPPPpPo.",
        ".ooooooooo..",
    ],
    [  # 5 時計(高級)
        "....oooo....",
        "....ouuo....",
        "...oooooo...",
        "..oyYYYYyo..",
        ".oyYwwwwYyo.",
        ".oYwwowwwYo.",
        ".oYwwoooYYo.",
        ".oyYwwwwYyo.",
        "..oyYYYYyo..",
        "...oooooo...",
        "....ouuo....",
        "....oooo....",
    ],
]


def prizes():
    return strip([T(p, 12, 12) for p in PRIZES])


# ---------------- アイコン 16x16 × 16
def icon(k):
    s = Spr(16, 16)
    if k == 0:   # コイン
        s.ellipse(8, 8, 6.5, 6.5, "OUT"); s.ellipse(8, 8, 5.5, 5.5, "YEL0"); s.ellipse(7.5, 7.5, 5, 5, "YEL")
        s.ellipse(7.5, 7.5, 3, 3, "YEL0"); s.ellipse(7.5, 7.5, 2.2, 2.2, "YEL2"); s.px(5, 4, "WHT"); s.px(4, 5, "WHT")
    elif k == 1:  # ★
        star(s, 8, 8.5, 7, 3, "YEL", "YEL2")
    elif k == 2:  # 時計
        s.ellipse(8, 8, 6.5, 6.5, "OUT"); s.ellipse(8, 8, 5.5, 5.5, "CYA"); s.ellipse(8, 8, 4.5, 4.5, "WHT")
        s.rect(7, 4, 7, 7, "OUT"); s.rect(8, 7, 10, 7, "OUT"); s.px(7, 7, "RED")
    elif k == 3:  # 人
        s.ellipse(8, 5, 3, 3, "OUT"); s.ellipse(8, 5, 2.2, 2.2, "SKN")
        s.ellipse(8, 13, 5, 4.5, "OUT"); s.ellipse(8, 13.2, 4.2, 3.8, "BLU"); s.rect(2, 15, 14, 15, None)
    elif k == 4:  # 一時停止
        s.rect(3, 2, 6, 13, "OUT"); s.rect(9, 2, 12, 13, "OUT")
        s.rect(4, 3, 5, 12, "WHT"); s.rect(10, 3, 11, 12, "WHT")
    elif k in (5, 6, 7):  # 再生 / 2倍 / 4倍
        n = {5: 1, 6: 2, 7: 3}[k]
        w = 12 // n if n > 1 else 9
        for i in range(n):
            x0 = 2 + i * (w - 1) if n > 1 else 4
            tri(s, x0, 3, w, 10, "GRN" if k == 5 else ("YEL" if k == 6 else "ORA"))
        if k == 6:
            text(s, "x2", 9, 11, "WHT")
        if k == 7:
            text(s, "x4", 9, 11, "WHT")
    elif k == 8:  # 建てる(ハンマー)
        s.line(4, 13, 10, 7, "OUT"); s.line(5, 13, 11, 7, "OUT"); s.line(4, 12, 10, 6, "BRN"); s.line(5, 12, 10, 7, "ORA0")
        s.poly([(7, 4), (11, 0.5), (15.5, 5), (12, 8.5)], "OUT"); s.poly([(8.2, 4), (11, 1.8), (14.2, 5), (12, 7.2)], "G1")
        s.px(12, 3, "WHT")
    elif k == 9:  # 選ぶ(矢印カーソル)
        s.tmpl(["o.........", "oo........", "owo.......", "owwo......", "owwwo.....", "owwwwo....", "owwwwwo...",
                "owwwwwwo..", "owwwwoooo.", "owwowo....", "owo.owo...", "oo..owo...", "o....owo..", ".....oo..."], CM, 3, 1)
    elif k == 10:  # 売る(コイン + 下向き矢印)
        s.ellipse(6, 6, 5, 5, "OUT"); s.ellipse(6, 6, 4, 4, "YEL"); s.ellipse(6, 6, 2, 2, "YEL0")
        s.rect(9, 9, 14, 11, "OUT"); s.rect(10, 10, 13, 10, "RED"); s.tmpl(["oooooo", "orrrro", ".orro.", "..oo.."], CM, 9, 11)
        s.rect(10, 10, 13, 10, "RED"); s.rect(9, 9, 14, 9, "OUT")
    elif k == 11:  # 反転(左右の矢印)
        s.tmpl(["...o........", "..oco.......", ".occoooooo..", "occcccccco..", ".occoooooo..", "..oco.......", "...o........"], CM, 2, 1)
        s.tmpl(["........o...", ".......omo..", "..oooooommo.", "..ommmmmmmmo", "..oooooommo.", ".......omo..", "........o..."], CM, 2, 8)
    elif k == 12:  # グラフ
        s.rect(1, 14, 14, 14, "OUT"); s.rect(1, 2, 1, 14, "OUT")
        for i, (h, c) in enumerate([(4, "BLU"), (7, "CYA"), (5, "BLU"), (10, "GRN")]):
            s.rect(3 + i * 3, 13 - h, 4 + i * 3, 13, "OUT"); s.rect(3 + i * 3, 14 - h, 4 + i * 3, 13, c)
    elif k == 13:  # 保存(フロッピー)
        s.rect(2, 2, 13, 13, "OUT"); s.rect(3, 3, 12, 12, "BLU"); s.rect(5, 3, 10, 6, "G2"); s.rect(8, 4, 9, 5, "BLU0")
        s.rect(4, 8, 11, 12, "WHT"); s.rect(5, 9, 10, 9, "G1"); s.rect(5, 11, 10, 11, "G1"); s.px(13, 2, None)
    elif k == 14:  # 床を広げる(ひし形 + ＋)
        s.poly([(0, 8), (8, 4), (16, 8), (8, 12)], "OUT"); s.poly([(1.5, 8), (8, 5), (14.5, 8), (8, 11)], "P1")
        s.rect(11, 0, 13, 6, "OUT"); s.rect(9, 2, 15, 4, "OUT"); s.rect(12, 1, 12, 5, "GRN2"); s.rect(10, 3, 14, 3, "GRN2")
    elif k == 15:  # 店
        s.rect(2, 6, 13, 14, "OUT"); s.rect(3, 7, 12, 13, "N2")
        s.rect(1, 3, 14, 6, "OUT")
        for x in range(2, 14):
            s.rect(x, 4, x, 5, "RED" if (x // 2) % 2 == 0 else "WHT")
        s.rect(5, 9, 8, 13, "OUT"); s.rect(6, 10, 7, 13, "CYA"); s.rect(10, 8, 11, 10, "YEL")
    return s


def tri(s, x0, y0, w, h, c):
    s.poly([(x0, y0), (x0 + w, y0 + h / 2), (x0, y0 + h)], "OUT")
    s.poly([(x0 + 1, y0 + 1.8), (x0 + w - 2.2, y0 + h / 2), (x0 + 1, y0 + h - 1.8)], c)


def star(s, cx, cy, r1, r2, c, c2=None, outline=True):
    pts = []
    for k in range(10):
        r = r1 if k % 2 == 0 else r2
        a = -math.pi / 2 + k * math.pi / 5
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    for k in range(10):
        s.poly([(cx, cy), pts[k], pts[(k + 1) % 10]], c)
    if c2:
        s.px(cx - 1, cy - 1, c2); s.px(cx, cy - 2, c2)
    if outline:
        s.outline("OUT", inner=True)


def icons():
    return strip([icon(k) for k in range(16)])


# ---------------- fx 8x8 × 8: コインのきらめき4 + 星のはじけ4
FX = [
    ["........", "...y....", "..yYy...", "..yYy...", "..yYy...", "..yYy...", "...y....", "........"],
    ["........", "....w...", "...yy...", "..yYYy..", "..yYYy..", "...yy...", "....w...", "........"],
    ["...w....", "...w....", "...Y....", "wwYwYww.", "...Y....", "...w....", "...w....", "........"],
    ["........", ".w...w..", "........", "...Y....", "........", ".w...w..", "........", "........"],
    ["........", "........", "...Y....", "..YwY...", "...Y....", "........", "........", "........"],
    ["........", "...y....", ".y.Y.y..", "..YwY...", ".y.Y.y..", "...y....", "........", "........"],
    ["...y....", ".y...y..", "........", "y..w..y.", "........", ".y...y..", "...y....", "........"],
    ["y..a..y.", "........", "........", "a.....a.", "........", "........", "y..a..y.", "........"],
]


def fx():
    return strip([T(r, 8, 8) for r in FX])
