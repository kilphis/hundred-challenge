package main

var dirs4 = []Pt{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

// 入口の外のマスも通れるものとして、start からの歩数(-1 = 行けない)
func (s *Store) bfsWith(start Pt, ok func(x, y int) bool) [][]int {
	dist := make([][]int, s.W)
	for x := range dist {
		dist[x] = make([]int, s.H)
		for y := range dist[x] {
			dist[x][y] = -1
		}
	}
	if !s.In(start.X, start.Y) {
		return dist
	}
	q := []Pt{start}
	dist[start.X][start.Y] = 0
	for len(q) > 0 {
		p := q[0]
		q = q[1:]
		for _, d := range dirs4 {
			n := Pt{p.X + d.X, p.Y + d.Y}
			if !s.In(n.X, n.Y) || dist[n.X][n.Y] >= 0 || !ok(n.X, n.Y) {
				continue
			}
			dist[n.X][n.Y] = dist[p.X][p.Y] + 1
			q = append(q, n)
		}
	}
	return dist
}

func (s *Store) bfs(start Pt) [][]int {
	return s.bfsWith(start, func(x, y int) bool { return s.occ[x][y] == 0 })
}

// from → to の道のり(from を含まず to を含む)。行けなければ nil
func (s *Store) Path(from, to Pt) []Pt {
	s.rebuild()
	out := s.Outside()
	if from == to {
		return []Pt{to}
	}
	// 外から入る/外へ出るときは入口を経由
	var pre, post []Pt
	if from == out {
		pre = []Pt{s.Entrance()}
		from = s.Entrance()
	}
	if to == out {
		post = []Pt{out}
		to = s.Entrance()
	}
	if !s.In(from.X, from.Y) || !s.In(to.X, to.Y) {
		return nil
	}
	dist := s.bfsWith(to, func(x, y int) bool { return s.occ[x][y] == 0 || (x == from.X && y == from.Y) })
	if dist[from.X][from.Y] < 0 {
		return nil
	}
	path := append([]Pt{}, pre...)
	p := from
	for p != to {
		best := p
		for _, d := range dirs4 {
			n := Pt{p.X + d.X, p.Y + d.Y}
			if s.In(n.X, n.Y) && dist[n.X][n.Y] >= 0 && dist[n.X][n.Y] < dist[p.X][p.Y] {
				best = n
				break
			}
		}
		if best == p {
			return nil
		}
		path = append(path, best)
		p = best
	}
	return append(path, post...)
}

// 入口からの歩数
func (s *Store) DistFromEntrance(p Pt) int {
	s.rebuild()
	if !s.In(p.X, p.Y) {
		return 0
	}
	return s.distEnt[p.X][p.Y]
}
