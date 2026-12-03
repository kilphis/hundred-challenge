## 石のまわりに半径 ε の円を描き、広げていったときの「穴の数」β1(ε) を数える。
##
## 円の重なりを、点・辺・三角形の集まり(アルファ複体)に置きかえると、穴の数は引き算で出る:
##     β1 = β0 − V + E − F     (β0 = かたまりの数、V 点、E 辺、F 三角形)
import std/math

type
  P2* = tuple[x, y: float]
  Edge* = tuple[a, b: int, eps: float]     # eps = この辺が現れる半径
  Complex* = object
    pts*: seq[P2]
    edges*: seq[Edge]
    tris*: seq[tuple[a, b, c: int, eps: float]]

func dist*(p, q: P2): float = hypot(p.x - q.x, p.y - q.y)

func circumcenter(a, b, c: P2): tuple[o: P2, ok: bool] =
  let
    (bx, by) = (b.x - a.x, b.y - a.y)
    (cx, cy) = (c.x - a.x, c.y - a.y)
    d = 2 * (bx * cy - by * cx)
  if abs(d) < 1e-9: return                 # 一直線に並んだ3点
  let (b2, c2) = (bx*bx + by*by, cx*cx + cy*cy)
  ((a.x + (cy*b2 - by*c2) / d, a.y + (bx*c2 - cx*b2) / d), true)

func isEmpty(pts: seq[P2], o: P2, r: float, skip: openArray[int]): bool =
  for i, p in pts:
    if i notin skip and dist(p, o) < r: return false
  true

func alphaComplex*(pts: seq[P2]): Complex =
  result.pts = pts
  let n = pts.len
  # 三角形: 3点を通る円の中に他の石が無いものだけ。円の半径まで広げると真ん中が埋まる
  for a in 0 ..< n:
    for b in a+1 ..< n:
      for c in b+1 ..< n:
        let (o, ok) = circumcenter(pts[a], pts[b], pts[c])
        if ok and pts.isEmpty(o, dist(o, pts[a]), [a, b, c]):
          result.tris.add (a, b, c, dist(o, pts[a]))
  # 辺: ふつうは2つの円が触れたとき(距離の半分)。間に他の石があれば、三角形と同時
  for a in 0 ..< n:
    for b in a+1 ..< n:
      let (p, q) = (pts[a], pts[b])
      var eps = Inf
      if pts.isEmpty(((p.x + q.x) / 2, (p.y + q.y) / 2), dist(p, q) / 2, [a, b]):
        eps = dist(p, q) / 2
      else:
        for t in result.tris:
          if a in [t.a, t.b, t.c] and b in [t.a, t.b, t.c]: eps = min(eps, t.eps)
      if eps < Inf: result.edges.add (a, b, eps)

func betti0*(k: Complex, eps: float): int =
  ## かたまりの数。点の数から始めて、別のかたまりがつながるたびに1減らす
  var group = newSeq[int](k.pts.len)
  for i in 0 ..< group.len: group[i] = i
  result = k.pts.len
  for s in k.edges:
    if s.eps > eps: continue
    let (ga, gb) = (group[s.a], group[s.b])
    if ga != gb:
      dec result
      for g in group.mitems:
        if g == gb: g = ga

func betti1*(k: Complex, eps: float): int =
  let v = k.pts.len
  var e, f = 0
  for s in k.edges:
    if s.eps <= eps: inc e
  for t in k.tris:
    if t.eps <= eps: inc f
  k.betti0(eps) - v + e - f

func bettiCurve*(k: Complex, epsMax: int): seq[int] =
  ## ε = 0, 1, 2, … での穴の数。これを全部足したものが得点
  for e in 0 .. epsMax: result.add k.betti1(e.float)
