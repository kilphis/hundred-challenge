## CPU: 何通りも頭の中で投げて、いちばん得なものを選ぶ。
import std/[math, random]
import defs, homology, modes, physics

type Shot* = tuple[angle, reach, spin: float]

func value(stones: seq[Stone], me: int, mode: Mode): float =
  for team in 0 .. 1:
    let k = stones.complexOf(team)
    var v = mode.points(k.bettiCurve(EpsMax)).float * mode.weight
    # 石が少ないうちは穴ができないので、離して置くこと自体を少しだけ評価する
    for i in 0 ..< k.pts.len:
      v += 4
      for j in i+1 ..< k.pts.len: v += 0.04 * min(dist(k.pts[i], k.pts[j]), 260)
    result += (if team == me: v else: -v)

proc chooseShot*(stones: seq[Stone], me: int, mode: Mode): Shot =
  var best = -Inf
  for _ in 1 .. CpuTries:
    let
      dx = rand(HogX + 40 .. BackX - 30) - HackX
      dy = rand(SheetTop + 30 .. SheetBottom - 30) - CenterY
      hard = if rand(1.0) < 0.3: rand(150.0 .. 600.0) else: 0.0    # 3割は弾き出しを狙う強い球
      shot: Shot = (arctan2(dy, dx), min(hypot(dx, dy) + hard, ReachMax), rand(-1.0 .. 1.0))
    var sim = stones
    sim.add throwStone(me, shot.angle, shot.reach, shot.spin)
    while sim.moving: sim.step
    let v = sim.value(me, mode)
    if v > best: (best, result) = (v, shot)
  result.angle += gauss(0.0, CpuAngleErr)
  result.reach += gauss(0.0, CpuReachErr)
