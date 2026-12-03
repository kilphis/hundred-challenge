## 試合の状態と進み方。
import defs, homology, modes, physics

type
  Phase* = enum Aim, Moving, Measure, Over
  Game* = object
    stones*: seq[Stone]
    thrown*: int
    phase*: Phase
    vsCpu*: bool
    mode*: Mode
    eps*: float                             # いま描いている円の半径
    complex*: array[2, Complex]
    curve*: array[2, seq[int]]              # 半径ごとの穴の数
    pulling*: bool
    angle*, reach*, spin*: float

func team*(g: Game): int = g.thrown mod 2
func humanTurn*(g: Game): bool = not g.vsCpu or g.team == Human
func thrownBy*(g: Game, t: int): int = (g.thrown + 1 - t) div 2

func score*(g: Game, t: int): int =
  let upTo = if g.phase == Measure: g.eps.int else: EpsMax
  g.mode.points(g.curve[t], min(upTo, EpsMax))

proc measure*(g: var Game) =
  for t in 0 .. 1:
    g.complex[t] = g.stones.complexOf(t)
    g.curve[t] = g.complex[t].bettiCurve(EpsMax)

proc newGame*(vsCpu: bool, mode = LongLife): Game =
  result = Game(vsCpu: vsCpu, mode: mode)
  result.measure

proc shoot*(g: var Game, angle, reach, spin: float) =
  g.stones.add throwStone(g.team, angle, reach, spin)
  inc g.thrown
  g.eps = 0
  g.pulling = false
  g.phase = Moving

proc tick*(g: var Game) =
  ## 1/120 秒ぶん進める
  let last = g.thrown == StonesPerTeam * 2
  case g.phase
  of Moving:
    g.stones.step
    if not g.stones.moving:
      g.measure
      g.phase = Measure
  of Measure:
    g.eps += EpsMax / (if last: FinalSec else: MeasureSec) * Dt
    if g.eps >= EpsMax:
      g.eps = 0
      g.phase = if last: Over else: Aim
  else: discard
