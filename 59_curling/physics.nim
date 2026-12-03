## 石の動き。画面には触らないので、CPU の試し投げにもそのまま使う。
import std/math
import defs, homology

type Stone* = object
  x*, y*, vx*, vy*, spin*: float
  team*: int

const Dt* = 1 / 120

func speed*(s: Stone): float = hypot(s.vx, s.vy)
func moving*(stones: seq[Stone]): bool =
  for s in stones:
    if s.speed > 0: return true

func throwStone*(team: int, angle, reach, spin: float): Stone =
  let v = sqrt(2 * Friction * reach)        # ちょうど reach だけ滑って止まる速さ
  Stone(x: HackX, y: CenterY, vx: v * cos(angle), vy: v * sin(angle), spin: spin, team: team)

func slide*(s: var Stone) =
  let v = s.speed
  if v <= Friction * Dt:
    s.vx = 0; s.vy = 0
    return
  let (ux, uy) = (s.vx / v, s.vy / v)
  s.vx += (-ux * Friction - uy * s.spin * Curl) * Dt
  s.vy += (-uy * Friction + ux * s.spin * Curl) * Dt
  s.x += s.vx * Dt
  s.y += s.vy * Dt

func step*(stones: var seq[Stone]) =
  for s in stones.mitems: s.slide
  for i in 0 ..< stones.len:
    for j in i+1 ..< stones.len:
      let
        (dx, dy) = (stones[j].x - stones[i].x, stones[j].y - stones[i].y)
        d = hypot(dx, dy)
      if d >= 2 * StoneR or d == 0: continue
      let
        (nx, ny) = (dx / d, dy / d)
        push = (2 * StoneR - d) / 2
        hit = (stones[i].vx - stones[j].vx) * nx + (stones[i].vy - stones[j].vy) * ny
      stones[i].x -= nx * push; stones[i].y -= ny * push
      stones[j].x += nx * push; stones[j].y += ny * push
      if hit > 0:
        let k = hit * (1 + Bounce) / 2
        stones[i].vx -= nx * k; stones[i].vy -= ny * k
        stones[j].vx += nx * k; stones[j].vy += ny * k
        stones[i].spin *= 0.3
  for s in stones.mitems:                   # 上下の壁では跳ね返る
    if (s.y < SheetTop + StoneR and s.vy < 0) or (s.y > SheetBottom - StoneR and s.vy > 0):
      s.vy *= -Bounce
      s.spin = 0
    if s.x > BackX - StoneR and s.vx > 0:
      s.vx *= -Bounce
      s.spin = 0
  for i in countdown(stones.high, 0):
    let s = stones[i]
    if s.x < 0 or (s.speed == 0 and s.x < HogX): stones.delete i

func complexOf*(stones: seq[Stone], team: int): Complex =
  var pts: seq[P2]
  for s in stones:
    if s.team == team and s.x >= HogX: pts.add (s.x, s.y)
  alphaComplex(pts)
