"""MediaPipe の blendshape から、ドット絵の顔(looks.py)の表情を作る。

反応の強さは RANGE だけを触る。(lo, hi) は、生の値がいくつで動き始め、いくつで最大になるか。
真顔の値は人とカメラの位置で違うので、動かしている最中に c を押すと、そのときの顔を真顔として覚える。
"""

import math
from dataclasses import dataclass, fields

RANGE = {
    "smile": (0.15, 0.70),   # 口角が上がる
    "frown": (0.06, 0.35),   # 口角が下がる
    "teeth": (0.12, 0.45),   # 唇が開いて歯が見える(イーッ)
    "pucker": (0.40, 0.90),  # 口をすぼめる(う)
    "funnel": (0.12, 0.50),  # 口を丸く突き出す(お)
    "angry": (0.18, 0.55),   # 眉を寄せて下げる
    "inner": (0.15, 0.60),   # 眉の内側だけ上がる(困り顔)
    "raise": (0.15, 0.60),   # 眉全体が上がる(おどろき)
}
GAZE_DEAD, GAZE_MAX = 0.08, 0.50  # 視線: これ以下は正面扱い / これで端まで動く
MARGIN = 0.08                     # c で覚えた真顔から、これだけ上がったら動き始める
YAW_FLAT, YAW_OFF = 10.0, 25.0    # 首がこれより横なら、左右差をなくす / 視線を正面に戻しきる


@dataclass
class Expr:
    corner_l: float = 0.0  # 画面の左の口角。-1=下がる 1=上がる
    corner_r: float = 0.0
    teeth: float = 0.0
    pucker: float = 0.0
    brow: float = 0.0      # -1=怒り 1=困り
    up: float = 0.0        # 眉を上げておどろく
    gaze_x: float = 0.0    # -1=画面の左 1=右
    gaze_y: float = 0.0    # -1=上 1=下

    def follow(self, to: "Expr", k: float = 0.45) -> None:
        """目標の表情へ少しずつ近づく(ちらつき防止)。"""
        for f in fields(self):
            v = getattr(self, f.name)
            setattr(self, f.name, v + (getattr(to, f.name) - v) * k)

    def text(self) -> str:
        return (f"口角 {self.corner_l:+.1f}/{self.corner_r:+.1f}  歯 {self.teeth:.1f}  すぼめ {self.pucker:.1f}"
                f"  眉 {self.brow:+.1f}  おどろき {self.up:.1f}  視線 {self.gaze_x:+.1f},{self.gaze_y:+.1f}")


def raw_values(bs: dict, swap: bool = False) -> dict:
    """使う blendshape を、画面の左右(_l, _r)に直して取り出す。"""
    g = lambda name: bs.get(name, 0.0)
    L, R = ("Right", "Left") if swap else ("Left", "Right")  # 鏡の向き: 本人の左 = 画面の左
    both = lambda name: (g(name + "Left") + g(name + "Right")) / 2
    return {
        "smile_l": g("mouthSmile" + L), "smile_r": g("mouthSmile" + R),
        "frown_l": g("mouthFrown" + L), "frown_r": g("mouthFrown" + R),
        "teeth": both("mouthUpperUp"), "pucker": g("mouthPucker"), "funnel": g("mouthFunnel"),
        "angry": both("browDown"), "inner": g("browInnerUp"), "raise": both("browOuterUp"),
        "gaze_x": (g("eyeLookIn" + L) + g("eyeLookOut" + R) - g("eyeLookOut" + L) - g("eyeLookIn" + R)) / 2,
        "gaze_y": both("eyeLookDown") - both("eyeLookUp"),
    }


def express(raw: dict, neutral: dict, yaw: float) -> Expr:
    def level(key: str) -> float:
        lo, hi = RANGE[key.split("_")[0]]
        if key in neutral:
            lo = neutral[key] + MARGIN
            hi = max(hi, lo + 0.25)
        return min(max((raw[key] - lo) / (hi - lo), 0.0), 1.0)

    def gaze(key: str) -> float:
        v = raw[key] - neutral.get(key, 0.0)
        v = math.copysign(max(abs(v) - GAZE_DEAD, 0.0), v) / (GAZE_MAX - GAZE_DEAD)
        return min(max(v, -1.0), 1.0) * min(max((YAW_OFF - abs(yaw)) / (YAW_OFF - YAW_FLAT), 0.0), 1.0)

    cl, cr = level("smile_l") - level("frown_l"), level("smile_r") - level("frown_r")
    if abs(yaw) > YAW_FLAT:
        cl = cr = (cl + cr) / 2
    up = level("raise")
    return Expr(corner_l=cl, corner_r=cr, teeth=level("teeth"),
                pucker=max(level("pucker"), level("funnel")) * (1 - max(cl, cr, 0.0)),
                brow=level("inner") * (1 - up) - level("angry"), up=up,
                gaze_x=gaze("gaze_x"), gaze_y=gaze("gaze_y"))


# --demo で順に見せる表情(名前, 口の開き, 表情)
POSES = [
    ("笑う", 0.0, Expr(corner_l=1, corner_r=1)),
    ("歯を見せて笑う", 0.15, Expr(corner_l=1, corner_r=1, teeth=1)),
    ("大笑い", 0.9, Expr(corner_l=1, corner_r=1, teeth=1)),
    ("ニヤリ", 0.0, Expr(corner_r=1, brow=-0.4, gaze_x=0.6)),
    ("怒る", 0.0, Expr(corner_l=-0.8, corner_r=-0.8, brow=-1)),
    ("怒って歯ぎしり", 0.0, Expr(corner_l=-0.3, corner_r=-0.3, brow=-1, teeth=1)),
    ("困る", 0.0, Expr(corner_l=-0.8, corner_r=-0.8, brow=1, gaze_y=0.4)),
    ("おどろく", 0.7, Expr(up=1, pucker=0.6)),
    ("口をすぼめる", 0.0, Expr(pucker=1, gaze_x=-0.8, gaze_y=-0.5)),
]
