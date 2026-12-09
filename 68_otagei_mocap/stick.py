"""手に持ったサイリウムの先端がどこにあるかを決める。好きに書き換えてよい。

サイリウムは関節ではないのでカメラからは取れない。
ここでは「ひじ → 手首の線をそのまま先へ伸ばした所」にあるとみなす。
"""
from defs import STICK


def stick_tip(elbow, wrist):
    """elbow, wrist は [x, y](画素。y は下向き)。戻り値は棒の先端 [x, y]。"""
    return wrist + (wrist - elbow) * STICK
