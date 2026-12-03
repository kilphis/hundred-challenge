## 画面。state を読むだけで、書き換えない。
import std/[math, unicode, sequtils, strformat]
import raylib, rlgl
import defs, homology, modes, physics, state

const
  FontPath = "/System/Library/Fonts/Supplemental/Arial Unicode.ttf"
  Words = staticRead("draw.nim") & staticRead("defs.nim") & staticRead("modes.nim")   # 使う文字だけ読み込む
  Bg = Color(r: 9, g: 18, b: 32, a: 255)
  IceTop = Color(r: 24, g: 52, b: 78, a: 255)
  IceLow = Color(r: 15, g: 35, b: 57, a: 255)
  Pale = Color(r: 205, g: 226, b: 240, a: 255)
  TeamCol = [Color(r: 255, g: 99, b: 102, a: 255), Color(r: 84, g: 224, b: 184, a: 255)]
  GraphX* = 400.0
  GraphY* = 566.0
  GraphW* = 800.0
  GraphH* = 118.0
  TabW = 84.0
  Cell = 5
  Super = 2                                 # 円の縁をなめらかにするための倍率

var
  font: Font
  layer: array[2, RenderTexture2D]

func v(x, y: float): Vector2 = Vector2(x: x.float32, y: y.float32)
func rect(x, y, w, h: float): Rectangle =
  Rectangle(x: x.float32, y: y.float32, width: w.float32, height: h.float32)
func a(c: Color, alpha: int): Color = Color(r: c.r, g: c.g, b: c.b, a: alpha.uint8)

proc setupDraw*() =
  var cps: seq[int32]
  for r in Words.runes: cps.add r.int32
  for c in 32'i32 .. 126'i32: cps.add c
  font = loadFont(FontPath, 56, cps.deduplicate)
  setTextureFilter(font.texture, TextureFilter.Bilinear)
  for t in 0 .. 1:
    layer[t] = loadRenderTexture(ScreenW * Super, ScreenH * Super)
    setTextureFilter(layer[t].texture, TextureFilter.Bilinear)

proc text(s: string, x, y, size: float, c: Color, center = false) =
  let w = if center: measureText(font, s, size.float32, 0).x / 2 else: 0
  drawText(font, s, v(x - w, y), size.float32, 0, c)

proc paintHoles(pts: seq[P2], eps: float, c: Color) =
  ## 円に覆われていないマスのうち、外までたどり着けないもの = 穴
  const
    W = ((BackX - HogX) / Cell).int + 2
    H = ((SheetBottom - SheetTop) / Cell).int + 2
  var seen: array[H, array[W, bool]]
  proc pos(x, y: int): P2 = (HogX + (x * Cell).float, SheetTop + (y * Cell).float)
  for y in 0 ..< H:
    for x in 0 ..< W: seen[y][x] = pts.anyIt(dist(it, pos(x, y)) <= eps)
  for y in 0 ..< H:
    for x in 0 ..< W:
      if seen[y][x]: continue
      var
        stack = @[(x, y)]
        cells: seq[(int, int)]
        outside = false
      seen[y][x] = true
      while stack.len > 0:
        let (cx, cy) = stack.pop
        cells.add (cx, cy)
        if cx in [0, W-1] or cy in [0, H-1]: outside = true
        for (nx, ny) in [(cx+1, cy), (cx-1, cy), (cx, cy+1), (cx, cy-1)]:
          if nx in 0 ..< W and ny in 0 ..< H and not seen[ny][nx]:
            seen[ny][nx] = true
            stack.add (nx, ny)
      if outside: continue
      for (cx, cy) in cells:
        let p = pos(cx, cy)
        drawRectangle(rect((p.x - Cell) * Super, (p.y - Cell) * Super, Cell * 2 * Super, Cell * 2 * Super), c)

proc paintLayers(g: Game) =
  for t in 0 .. 1:
    let k = g.complex[t]
    textureMode(layer[t]):
      clearBackground(Color())
      if g.eps > 0:
        setBlendFactors(BlendFactor.One, BlendFactor.Zero, BlendFuncOrEq.FuncAdd)   # 重ねずに置きかえる
        blendMode(BlendMode.Custom):
          if k.betti1(g.eps) > 0: paintHoles(k.pts, g.eps, TeamCol[t].a(225))
          for p in k.pts:
            drawCircleSector(v(p.x * Super, p.y * Super), float32(g.eps * Super), 0, 360, 96, TeamCol[t].a(46))

proc drawStone(x, y: float, team: int, spin = 0.0) =
  drawCircle(v(x + 2, y + 4), StoneR, Color(a: 90))
  drawCircle(v(x, y), StoneR, Color(r: 196, g: 206, b: 216, a: 255))
  drawCircle(v(x, y), StoneR - 4, TeamCol[team])
  drawCircle(v(x - 3, y - 4), StoneR * 0.35, White.a(70))

proc drawIce(g: Game) =
  drawRectangleGradientV(40, SheetTop.int32, int32(BackX - 40), int32(SheetBottom - SheetTop), IceTop, IceLow)
  drawRectangle(rect(HogX, SheetTop, BackX - HogX, SheetBottom - SheetTop), Pale.a(10))
  drawLine(v(HogX, SheetTop), v(HogX, SheetBottom), 3, TeamCol[0].a(120))
  drawLine(v(HackX, CenterY), v(BackX, CenterY), 1, Pale.a(40))
  drawRectangleLines(rect(40, SheetTop, BackX - 40, SheetBottom - SheetTop), 2, Pale.a(90))

proc drawLinks(g: Game) =
  for t in 0 .. 1:
    for e in g.complex[t].edges:
      if e.eps <= g.eps:
        let (p, q) = (g.complex[t].pts[e.a], g.complex[t].pts[e.b])
        drawLine(v(p.x, p.y), v(q.x, q.y), 2, TeamCol[t].a(170))

proc drawAim(g: Game) =
  let team = g.team
  drawStone(HackX, CenterY, team)
  if not g.humanTurn: return
  if g.pulling and g.reach > 0:
    var s = throwStone(team, g.angle, g.reach, g.spin)
    var (gone, n) = (0.0, 0)
    while s.speed > 0 and gone < g.reach * Guide:
      let (ox, oy) = (s.x, s.y)
      s.slide
      gone += hypot(s.x - ox, s.y - oy)
      if gone > n.float * 14:
        inc n
        drawCircle(v(s.x, s.y), 2.6, Pale.a(int(230 * (1 - gone / (g.reach * Guide))) + 20))
    let w = 120 * g.reach / ReachMax
    drawRectangle(rect(HackX - 30, CenterY + 34, 120, 6), Pale.a(40))
    drawRectangle(rect(HackX - 30, CenterY + 34, w, 6), TeamCol[team])
  # 曲がる向き
  let tip = g.spin * 26
  drawLine(v(HackX + 26, CenterY), v(HackX + 50, CenterY + tip), 3, Pale)
  drawCircle(v(HackX + 50, CenterY + tip), 4, Pale)

proc drawScore(g: Game) =
  for t in 0 .. 1:
    let x = if t == 0: 70.0 else: 225.0
    text(&"{TeamName[t]}" & (if g.vsCpu: (if t == Human: " あなた" else: " CPU") else: ""), x, 548, 20, TeamCol[t])
    text($g.score(t), x, 570, 60, TeamCol[t])
    for i in 0 ..< StonesPerTeam - g.thrownBy(t):
      drawCircle(v(x + 6 + i.float * 15, 650), 5, TeamCol[t])

proc drawGraph(g: Game) =
  ## 横 = 円の半径 ε、縦 = 穴の数 β1。「長生き」モードでは塗った面積が得点
  let top = max(3, max(g.curve[0].max, g.curve[1].max)).float
  drawRectangle(rect(GraphX, GraphY, GraphW, GraphH), Pale.a(10))
  let w = GraphW / (EpsMax + 1)
  for t in 0 .. 1:
    for e in 0 .. EpsMax:
      let h = g.curve[t][e].float / top * GraphH
      let lit = e.float <= g.eps or g.eps == 0
      if h > 0:
        drawRectangle(rect(GraphX + e.float * w, GraphY + GraphH - h, w + 0.4, h), TeamCol[t].a(if lit: 150 else: 35))
  drawLine(v(GraphX, GraphY + GraphH), v(GraphX + GraphW, GraphY + GraphH), 1, Pale.a(110))
  if g.eps > 0:
    let x = GraphX + g.eps * w
    drawLine(v(x, GraphY), v(x, GraphY + GraphH), 2, Pale)
  text("穴の数", GraphX, GraphY - 22, 15, Pale.a(170))
  text("円の半径 →", GraphX + GraphW - 78, GraphY + GraphH + 6, 15, Pale.a(170))

func tabAt*(m: Vector2): int =
  if m.y >= 16 and m.y <= 50 and m.x >= 40 and m.x < 40 + TabW * (Mode.high.ord + 1).float: int((m.x - 40) / TabW) else: -1

proc drawTabs(g: Game) =
  for m in Mode:
    let x = 40 + m.ord.float * TabW
    if m == g.mode: drawRectangle(rect(x, 16, TabW - 6, 34), Pale.a(45))
    text(m.label, x + (TabW - 6) / 2, 22, 20, Pale.a(if m == g.mode: 255 else: 120), center = true)

proc drawGame*(g: Game) =
  paintLayers(g)
  drawing:
    clearBackground(Bg)
    drawIce(g)
    scissorMode(40, SheetTop.int32, int32(BackX - 40), int32(SheetBottom - SheetTop)):
      for t in 0 .. 1:
        drawTexture(layer[t].texture, rect(0, 0, ScreenW * Super, -ScreenH * Super),
                    rect(0, 0, ScreenW, ScreenH), v(0, 0), 0, White)
      drawLinks(g)
    for s in g.stones: drawStone(s.x, s.y, s.team)
    if g.phase == Aim: drawAim(g)
    drawTabs(g)
    drawScore(g)
    drawGraph(g)
    text(g.mode.rule, 70, 676, 16, Pale.a(190))
    let (s0, s1) = (g.score(0), g.score(1))
    let msg = case g.phase
      of Aim:
        if g.humanTurn: "引っぱって離すと投げる　　↑↓ / ホイール: 曲がり"
        else: "CPU が考えています"
      of Moving: ""
      of Measure: "円を広げて、穴を数える"
      of Over:
        if s0 == s1: "引き分け　　R でもう一度"
        else: TeamName[if s0 > s1: 0 else: 1] & "の勝ち　　R でもう一度"
    text(msg, ScreenW / 2 + 60, 20, 22, Pale, center = true)
    text(if g.vsCpu: "2: ふたりで" else: "2: CPU と", ScreenW - 130, 24, 16, Pale.a(150))
    if g.phase in {Aim, Over}:
      text("グラフにマウスを乗せると、円をその半径にして見られる", GraphX, GraphY + GraphH + 6, 15, Pale.a(170))
