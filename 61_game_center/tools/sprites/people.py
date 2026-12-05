"""客 cust_<type>.png 16x24 × 10コマ。
0〜3 = 正面(左下向き)歩き、4〜7 = 背中(左上向き)歩き、8 = 背中で遊ぶ、9 = 背中で遊ぶ(腕が上がる)。
足の裏(靴の下端)は y=22(下から2px上)、輪郭はその1つ上の行まで。中心は x=8。
"""
from .core import Spr, strip

TYPES = {
    "student":    dict(size="adult", hair="N0",  top="BLK", top_d="N0",   bottom="BLK", bottom_d="N0",  shoe="BRN", extra="gakuran"),
    "schoolgirl": dict(size="adult", hair="BRN", top="N1",  top_d="N0",   bottom="N1",  bottom_d="N0",  shoe="BRN", extra="sailor"),
    "office":     dict(size="adult", hair="BLK", top="G0",  top_d="N2",   bottom="G0",  bottom_d="N2",  shoe="OUT", extra="suit"),
    "kid":        dict(size="kid",   hair="ORA0", top="YEL", top_d="ORA",  bottom="BLU", bottom_d="BLU0", shoe="RED", extra="cap"),
    "gamer":      dict(size="adult", hair="BRN", top="VIO", top_d="VIO0", bottom="BLU0", bottom_d="N1", shoe="WHT", extra="hoodie"),
    "elder":      dict(size="elder", hair="G2",  top="BRN", top_d="ORA0", bottom="G1",  bottom_d="G0",  shoe="BRN", extra="cardigan"),
}

HAIR_HL = {"N0": "N2", "BLK": "G0", "BRN": "ORA0", "G2": "WHT", "ORA0": "ORA"}
TOP_HL = {"BLK": "G0", "G0": "G1", "N1": "N2", "VIO": "VIO2", "BRN": "ORA0", "YEL": "YEL2"}

LAYOUT = {
    #        head_top, head_h, head_w, torso_top, hip, foot, hx(前かがみ)
    "adult": (1, 9, 10, 10, 16, 20, 0),
    "kid":   (6, 8, 9, 13, 17, 20, 0),
    "elder": (2, 9, 10, 11, 16, 20, -1),
}


def draw(t, frame):
    d = TYPES[t]
    ht, hh, hw, tt, hip, foot, hx = LAYOUT[d["size"]]
    s = Spr(16, 24)
    back = frame >= 4
    play = frame >= 8
    step = frame % 4 if frame < 8 else 1
    bob = -1 if step in (1, 3) and not play else 0      # 脚がそろうコマで体が1px上がる
    ht2, tt2 = ht + bob, tt + bob
    cx = 8.0 + hx
    tx0, tx1 = 5, 10                                       # 胴の左右の列

    # ---- 脚(歩き: 0=左足前 2=右足前)
    def leg(x, y_top, y_bot, c):
        s.rect(x, y_top, x + 1, y_bot, c)

    F = foot
    if play or step in (1, 3):
        lx, rx, ly, ry = 6, 8, F, F
    elif step == 0:
        lx, rx, ly, ry = (5, 8, F, F - 1) if not back else (5, 8, F - 1, F)
    else:
        lx, rx, ly, ry = (6, 9, F - 1, F) if not back else (6, 9, F, F - 1)
    legs_bottom = d["bottom"]
    skin_legs = d["extra"] in ("sailor", "cap")
    # 奥の脚から描く(暗い色)
    order = sorted([(lx, ly, "L"), (rx, ry, "R")], key=lambda p: p[1])
    for x, yb, side in order:
        dark = (side == "R") != back
        c = (d["bottom_d"] if dark else legs_bottom) if not skin_legs else ("SKN0" if dark else "SKN")
        leg(x, hip + bob, yb, c)
        if d["extra"] == "sailor":
            s.rect(x, yb - 1, x + 1, yb - 1, "WHT")                      # 靴下
        if d["extra"] == "cap":
            s.rect(x, hip + bob, x + 1, hip + bob + 1, d["bottom_d"] if dark else legs_bottom)  # 半ズボン
        # 靴: 正面向きは左(前)に1px はみ出す
        sx0 = x - 1 if not back else x
        s.rect(sx0, yb, sx0 + 2, yb, d["shoe"])
    if d["extra"] == "sailor":
        # スカート(すそが広がる)
        s.rect(tx0, hip + bob, tx1, hip + bob + 1, d["bottom"])
        s.rect(tx0 - 1, hip + bob + 2, tx1 + 1, hip + bob + 2, d["bottom"])
        for x in (6, 8, 10):
            s.px(x, hip + bob + 2, d["bottom_d"])
            s.px(x - 1, hip + bob + 1, d["bottom_d"])

    # ---- 胴
    s.rect(tx0, tt2, tx1, hip - 1 + bob, d["top"])
    s.rect(tx1, tt2, tx1, hip - 1 + bob, d["top_d"])   # 体の右側(陰)
    if d["extra"] == "sailor":
        s.rect(tx0, hip - 1 + bob, tx1, hip - 1 + bob, d["top_d"])
    ex = d["extra"]
    if not back:
        if ex == "gakuran":
            s.px(7, tt2 + 1, "YEL"); s.px(7, tt2 + 3, "YEL")
            s.px(7, tt2, "WHT"); s.px(8, tt2, "WHT")
        elif ex == "sailor":
            s.px(6, tt2, "WHT"); s.px(9, tt2, "WHT"); s.px(7, tt2 + 1, "WHT"); s.px(8, tt2 + 1, "WHT")
            s.px(7, tt2 + 2, "RED"); s.px(8, tt2 + 2, "RED"); s.px(7, tt2, "SKN"); s.px(8, tt2, "SKN")
        elif ex == "suit":
            s.rect(7, tt2, 8, tt2 + 1, "WHT")
            s.rect(7, tt2 + 1, 7, tt2 + 4, "RED")
            s.px(8, tt2 + 1, "RED")
        elif ex == "cap":
            s.rect(tx0, tt2 + 2, tx1, tt2 + 2, "ORA")
        elif ex == "hoodie":
            s.rect(6, hip - 2 + bob, 9, hip - 1 + bob, d["top_d"])
            s.px(6, tt2 + 1, "WHT"); s.px(9, tt2 + 1, "WHT")
        elif ex == "cardigan":
            s.px(7, tt2, "WHT"); s.px(8, tt2, "WHT")
            s.px(7, tt2 + 2, "YEL0"); s.px(7, tt2 + 4, "YEL0")
    else:
        s.rect(tx0, tt2, tx1 - 1, tt2, TOP_HL.get(d["top"], d["top"]))
        if ex == "sailor":
            s.rect(tx0, tt2, tx1, tt2 + 2, d["top"])
            s.rect(tx0, tt2 + 3, tx1, tt2 + 3, "WHT")
            s.px(tx0, tt2 + 2, "WHT"); s.px(tx1, tt2 + 2, "WHT")
        elif ex == "hoodie":
            s.rect(6, tt2, 9, tt2 + 1, d["top_d"])          # フード
        elif ex == "suit":
            s.rect(7, tt2 + 3, 8, hip - 1 + bob, "N2")       # 背中の切れ目
        elif ex == "gakuran":
            s.rect(6, tt2, 9, tt2, "N0")

    # ---- 腕
    sl, sl_d = d["top"], d["top_d"]
    if play:
        if frame == 8:
            arms = [(4, tt2 + 1, tt2 + 2, False), (11, tt2 + 1, tt2 + 2, False)]
        else:
            arms = [(4, tt2 + 1, tt2 + 2, False), (12, tt2 - 2, tt2 + 1, True)]
        for x, y0, y1, hand_top in arms:
            s.rect(x, y0, x, y1, sl_d if x > 8 else sl)
            if hand_top:
                s.px(x, y0 - 1, "SKN")
                s.px(11, tt2, sl_d)
    else:
        sw = {0: (1, -1), 1: (0, 0), 2: (-1, 1), 3: (0, 0)}[step]
        if back:
            sw = (-sw[0], -sw[1])
        for x, dy, c in ((4, sw[0], sl), (11, sw[1], sl_d)):
            y0 = tt2 + 1 + max(dy, 0)
            y1 = tt2 + 3 + dy + (1 if d["size"] != "kid" else 0)
            s.rect(x, y0, x, y1, c)
            s.px(x, y1 + 1, "SKN0" if x == 11 else "SKN")

    # ---- 頭
    hcy = ht2 + hh / 2
    hcx = cx
    s.ellipse(hcx, hcy, hw / 2, hh / 2, d["hair"])
    # 髪のつや(暗い髪でも頭の形が読めるように)
    hl = HAIR_HL[d["hair"]]
    if back:
        for x in range(int(hcx) - 2, int(hcx) + 2):
            s.px(x, ht2 + 2, hl)
        s.px(int(hcx) - 3, ht2 + 3, hl)
        s.px(int(hcx) + 2, ht2 + 3, hl)
    else:
        for x in range(int(hcx) - 3, int(hcx)):
            s.px(x, ht2 + 1, hl)
    if ex == "sailor":
        # 長い髪(背中まで)
        if back:
            s.rect(5, tt2, 10, tt2 + 3, d["hair"])
            s.rect(6, tt2 + 4, 9, tt2 + 4, d["hair"])
        else:
            s.rect(int(hcx) + 2, tt2, int(hcx) + 4, tt2 + 3, d["hair"])
            s.rect(int(hcx) - 5, tt2, int(hcx) - 4, tt2 + 2, d["hair"])
    if not back:
        bang = 2 if ex == "cardigan" else 3
        for y in range(ht2 + bang, ht2 + hh):
            for x in range(int(hcx - hw / 2) + 1, int(hcx + 2.5) + 1):
                if ((x + 0.5 - hcx) / (hw / 2 - 0.6)) ** 2 + ((y + 0.5 - hcy) / (hh / 2 - 0.6)) ** 2 <= 1.0:
                    s.px(x, y, "SKN")
        # 前髪のギザギザ
        for x in range(int(hcx) - 4, int(hcx) + 2, 2):
            s.px(x, ht2 + bang, d["hair"])
        # 目・口・ほお
        ey = ht2 + 5 if d["size"] != "kid" else ht2 + 4
        e1, e2 = int(hcx) - 3, int(hcx)
        s.rect(e1, ey, e1, ey + 1, "OUT")
        s.rect(e2, ey, e2, ey + 1, "OUT")
        s.px(int(hcx) - 2, ey + 3 if d["size"] != "kid" else ey + 2, "SKN0")
        if ex == "cardigan":
            s.px(e1, ey - 1, "G1"); s.px(e2, ey - 1, "G1")      # 白い眉
        # 耳(右側)
        s.px(int(hcx) + 3, int(hcy) + 1, "SKN0")
    else:
        # 首すじとうなじ
        s.px(7, ht2 + hh - 1, "SKN0"); s.px(8, ht2 + hh - 1, "SKN0")
        s.px(int(hcx) - 4, int(hcy) + 1, "SKN0")             # 左の耳がちらっと見える
    # 帽子・ヘッドホン
    if ex == "cap":
        s.ellipse(hcx, ht2 + 2.2, hw / 2, 2.4, "RED")
        s.rect(int(hcx - hw / 2), ht2 + 3, int(hcx + hw / 2) - 1, ht2 + 3, "RED")
        s.px(int(hcx) - 1, ht2 + 1, "WHT")
        if not back:
            s.rect(int(hcx - hw / 2) - 1, ht2 + 4, int(hcx) - 2, ht2 + 4, "RED0")   # つば(左向き)
        else:
            s.rect(int(hcx), ht2 + 4, int(hcx + hw / 2), ht2 + 4, "RED0")
    if ex == "hoodie":
        s.rect(int(hcx) - 3, ht2 - 1, int(hcx) + 2, ht2 - 1, "G1")                 # バンド(頭のてっぺん)
        s.px(int(hcx) - 4, ht2, "G1"); s.px(int(hcx) + 3, ht2, "G1")
        s.rect(int(hcx - hw / 2) - 1, ht2 + 1, int(hcx - hw / 2) - 1, int(hcy) - 2, "G1")
        s.rect(int(hcx + hw / 2), ht2 + 1, int(hcx + hw / 2), int(hcy) - 2, "G1")
        s.rect(int(hcx - hw / 2) - 1, int(hcy) - 1, int(hcx - hw / 2), int(hcy) + 1, "CYA")
        s.rect(int(hcx + hw / 2) - 1, int(hcy) - 1, int(hcx + hw / 2), int(hcy) + 1, "CYAD" if not back else "CYA")
    if ex == "cardigan" and not play:
        # 杖(前の手から地面へ)
        x = 3 if not back else 3
        s.rect(x, tt2 + 5, x, foot, "BRN")
        s.px(x + 1, tt2 + 5, "BRN")

    s.outline("OUT")
    return s


def customer(t):
    return strip([draw(t, f) for f in range(10)])
