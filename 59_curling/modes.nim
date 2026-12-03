## 得点の数え方(ゲームモード)。増やすときは Mode に名前を足し、下の case に1行ずつ足す。
import defs

type Mode* = enum LongLife, Count, Peak

func label*(m: Mode): string =
  case m
  of LongLife: "長生き"
  of Count: "個数"
  of Peak: "同時"

func rule*(m: Mode): string =
  case m
  of LongLife: "穴の数を半径ごとに全部足す"
  of Count: "穴が1つ生まれるたびに1点"
  of Peak: "同時に開いた穴の、いちばん多い数"

func weight*(m: Mode): float =
  ## CPU が1点をどれだけ大事にするか(モードで点の大きさが違うので揃える)
  case m
  of LongLife: 1.0
  of Count: 25.0
  of Peak: 40.0

func points*(m: Mode, curve: seq[int], upTo = EpsMax): int =
  ## 円を半径 upTo まで広げた時点での得点
  case m
  of LongLife:
    for e in 0 .. upTo: result += curve[e]
  of Count:
    for e in 1 .. upTo: result += max(0, curve[e] - curve[e-1])     # グラフが上がった分だけ
  of Peak:
    for e in 0 .. upTo: result = max(result, curve[e])
