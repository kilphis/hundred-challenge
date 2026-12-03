## フィルトレーション・カーリング。`nim r curling.nim`
## 撮影(ウィンドウを出さない): `nim r curling.nim --shot shots/a.png`(末尾に aim で、狙っている場面)
import std/[math, os, random]
import raylib
import defs, physics, cpu, modes, state, draw

proc overGraph(m: Vector2): bool =
  m.x >= GraphX and m.x <= GraphX + GraphW and m.y >= GraphY and m.y <= GraphY + GraphH

proc input(g: var Game, start: var Vector2) =
  let m = getMousePosition()
  if isKeyPressed(KeyboardKey.R): g = newGame(g.vsCpu, g.mode)
  if isKeyPressed(KeyboardKey.Two): g = newGame(not g.vsCpu, g.mode)
  if isKeyPressed(KeyboardKey.M): g.mode = Mode((g.mode.ord + 1) mod (Mode.high.ord + 1))
  let tab = tabAt(m)                        # 左上のモード名の上なら 0, 1, 2 …、外なら -1
  if tab >= 0 and isMouseButtonPressed(MouseButton.Left): g.mode = Mode(tab)
  if g.phase in {Aim, Over} and not g.pulling:
    g.eps = if overGraph(m): (m.x - GraphX) / GraphW * EpsMax else: 0
  if g.phase != Aim or not g.humanTurn: return
  g.spin += getMouseWheelMove() * 0.1
  if isKeyPressed(KeyboardKey.Up): g.spin -= 0.25
  if isKeyPressed(KeyboardKey.Down): g.spin += 0.25
  g.spin = clamp(g.spin, -1, 1)
  if isMouseButtonPressed(MouseButton.Left) and not overGraph(m) and tab < 0:
    start = m
    g.pulling = true
  if g.pulling:
    let (dx, dy) = (float(start.x - m.x), float(start.y - m.y))
    g.angle = arctan2(dy, dx)
    g.reach = if dx > 15: min(hypot(dx, dy) / PullMax, 1) * ReachMax else: 0   # 右へは引けない
    if isMouseButtonReleased(MouseButton.Left):
      g.pulling = false
      if g.reach > 0: g.shoot(g.angle, g.reach, g.spin)

proc shotMode(path: string, aim: bool) =
  ## CPU 同士で最後まで投げ、穴がいちばん多い半径で1枚撮る
  var g = newGame(true)
  while g.phase != Over:
    if aim and g.thrown == 11 and g.phase == Aim: break
    if g.phase == Aim:
      let s = g.stones.chooseShot(g.team, g.mode)
      g.shoot(s.angle, s.reach, s.spin)
    g.tick
  var best = -1
  for e in 0 .. EpsMax:
    let n = g.curve[0][e] + g.curve[1][e]
    if n > best: (best, g.eps) = (n, e.float)
  if aim: (g.eps, g.pulling, g.angle, g.reach, g.spin) = (0.0, true, -0.12, 900.0, 0.7)
  drawGame(g)
  drawGame(g)
  createDir(path.parentDir)
  discard exportImage(loadImageFromScreen(), path)

proc main() =
  randomize()
  let shot = paramCount() >= 2 and paramStr(1) == "--shot"
  setConfigFlags(if shot: flags(WindowHidden, Msaa4xHint, WindowHighdpi) else: flags(Msaa4xHint, VsyncHint, WindowHighdpi))
  initWindow(ScreenW, ScreenH, "フィルトレーション・カーリング")
  defer: closeWindow()
  setupDraw()
  if shot:
    randomize(7)
    shotMode(paramStr(2), paramCount() > 2)
    return
  setTargetFPS(60)
  var
    g = newGame(true)
    start: Vector2
    wait, lag = 0.0
  while not windowShouldClose():
    input(g, start)
    if g.phase == Aim and not g.humanTurn:
      wait += getFrameTime()
      if wait > 0.7:
        wait = 0
        let s = g.stones.chooseShot(g.team, g.mode)
        g.shoot(s.angle, s.reach, s.spin)
    lag += min(getFrameTime().float, 0.05)
    while lag >= Dt:
      g.tick
      lag -= Dt
    drawGame(g)

main()
