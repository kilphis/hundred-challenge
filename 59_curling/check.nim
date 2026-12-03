## 確かめ: 引き算で出した β1 と、マス目を塗って数えた穴の数を突き合わせる。`nim r check.nim`
import std/[random, math]
import defs, homology, modes, physics, cpu

proc holesByPaint(pts: seq[P2], eps: float): int =
  const N = 520
  var seen: array[N, array[N, bool]]
  for y in 0 ..< N:
    for x in 0 ..< N:
      for p in pts:
        if hypot(x.float - p.x, y.float - p.y) <= eps: seen[y][x] = true
  for y in 0 ..< N:
    for x in 0 ..< N:
      if seen[y][x]: continue
      var size = 0
      var stack = @[(x, y)]
      seen[y][x] = true
      while stack.len > 0:
        let (cx, cy) = stack.pop
        inc size
        for (nx, ny) in [(cx+1, cy), (cx-1, cy), (cx, cy+1), (cx, cy-1)]:
          if nx in 0 ..< N and ny in 0 ..< N and not seen[ny][nx]:
            seen[ny][nx] = true
            stack.add (nx, ny)
      if size > 8: inc result               # 円と円の細い隙間に残った数マスは穴ではない
  dec result                                # 外側は穴ではない

randomize(1)
var same, total = 0
for _ in 1 .. 60:
  var pts: seq[P2]
  for _ in 1 .. 6: pts.add (rand(160.0 .. 360.0), rand(160.0 .. 360.0))
  let k = alphaComplex(pts)
  for e in countup(20, 150, 10):
    inc total
    # 生まれかけ・消えかけ(半径±2.5で数が変わる)の小さな穴は、マス目では見えないので除く
    let b = k.betti1(e.float)
    if k.betti1(e.float - 2.5) != b or k.betti1(e.float + 2.5) != b: dec total; continue
    let h = holesByPaint(pts, e.float)
    if b == h: inc same
    else: echo "  違い ε=", e, " 計算 ", b, " 塗り ", h, " ", pts
echo "β1 が一致: ", same, " / ", total

for mode in Mode:
  var line = mode.label & ": "
  for g in 1 .. 6:
    var st: seq[Stone]
    for t in 0 ..< StonesPerTeam * 2:
      let s = st.chooseShot(t mod 2, mode)
      st.add throwStone(t mod 2, s.angle, s.reach, s.spin)
      while st.moving: st.step
    for t in 0 .. 1:
      let k = st.complexOf(t)
      line &= $mode.points(k.bettiCurve(EpsMax)) & (if t == 0: "対" else: "  ")
  echo line
