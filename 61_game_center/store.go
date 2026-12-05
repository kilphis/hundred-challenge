package main

import (
	"math"
)

// 置かれた筐体1台
type Machine struct {
	ID     int
	Genre  Genre
	Title  string
	Appeal float64 // 作品の出来(新作ほど高め)
	X, Y   int
	Flip   bool
	Price  int
	Bought int // 置いた日
	Cost   int // 買値
	Prize  int // クレーンの景品
	Rate   float64
	Users  []int // 遊んでいる客(spot ごと、-1 = 空き)
	Queue  []int // 並んでいる客
	Anim   float64
	// 成績
	PlaysDay, RevDay, PrizeDay int
	WinsDay                    int
	PlaysAll, RevAll           int
	Busy                       float64 // 今日遊ばれていた分
}

func (m *Machine) Def() *MachineDef { return &Machines[m.Genre] }

// 反転を考えた足場
func (m *Machine) Size() (int, int) {
	d := m.Def()
	if m.Flip {
		return d.H, d.W
	}
	return d.W, d.H
}

func (m *Machine) Covers(x, y int) bool {
	w, h := m.Size()
	return x >= m.X && x < m.X+w && y >= m.Y && y < m.Y+h
}

// 客が立つマス(正面)
func spotsFor(g Genre, x, y int, flip bool) []Pt {
	d := &Machines[g]
	if d.Kind == KindDecor {
		return nil
	}
	w, h := d.W, d.H
	if flip {
		w, h = h, w
	}
	var s []Pt
	if !flip { // 左下(+gy)を向く
		for i := 0; i < w; i++ {
			s = append(s, Pt{x + i, y + h})
		}
	} else { // 右下(+gx)を向く
		for j := 0; j < h; j++ {
			s = append(s, Pt{x + w, y + j})
		}
	}
	return s
}

func (m *Machine) Spots() []Pt { return spotsFor(m.Genre, m.X, m.Y, m.Flip) }

// 人気(0〜): 作品の出来 × 飽き
func (m *Machine) Popularity(day int) float64 {
	d := m.Def()
	if d.HalfLife <= 0 {
		return 1
	}
	age := float64(day - m.Bought)
	p := m.Appeal * math.Pow(0.5, age/d.HalfLife)
	return math.Max(p, 0.25*m.Appeal)
}

func (m *Machine) IsNew(day int) bool { return day-m.Bought < 3 }

// 店1軒
type Store struct {
	Loc      int
	W, H     int
	Floor    [][]uint8 // 床の柄
	WallL    []uint8   // gx=0 の辺の壁の柄(gy ごと)
	WallR    []uint8   // gy=0 の辺の壁の柄(gx ごと)
	Machines []*Machine
	Custs    []*Customer
	occ      [][]int // そのマスにある筐体の ID(0 = 空)
	dirty    bool
	distEnt  [][]int // 入口からの歩数(経路の再計算を減らす)
	Rep      float64
	Visits   int
	// 今日の集計
	Day     DayStats
	Traffic [][]float32 // 客が通った量(ヒートマップ)
}

type DayStats struct {
	Revenue, PrizeCost, Upkeep, Rent, Vending int
	Visitors, Left, Angry                     int
	SatSum                                    float64
	Voices                                    map[string]int
	ByType                                    [CustCount]int     // 来た客の種類
	SatByType                                 [CustCount]float64 // 種類ごとの満足の合計
	LeftByType                                [CustCount]int
	SpentByType                               [CustCount]int
	Wanted                                    [GenreCount]float64 // 遊びたかったが無かった/埋まっていた
}

func NewStore(loc int) *Store {
	L := Locations[loc]
	s := &Store{Loc: loc, Rep: RepStart}
	s.Resize(L.W, L.H)
	s.Day.Voices = map[string]int{}
	return s
}

func (s *Store) Resize(w, h int) {
	fl := make([][]uint8, w)
	for x := range fl {
		fl[x] = make([]uint8, h)
		for y := range fl[x] {
			if s.Floor != nil && x < len(s.Floor) && y < len(s.Floor[x]) {
				fl[x][y] = s.Floor[x][y]
			} else {
				fl[x][y] = uint8((x/3 + y/3) % 2)
			}
		}
	}
	s.Floor = fl
	tr := make([][]float32, w)
	for x := range tr {
		tr[x] = make([]float32, h)
		if x < len(s.Traffic) {
			copy(tr[x], s.Traffic[x])
		}
	}
	s.Traffic = tr
	wl := make([]uint8, h)
	copy(wl, s.WallL)
	for y := len(s.WallL); y < h; y++ {
		wl[y] = uint8([]int{0, 1, 0, 2, 0, 3}[y%6])
	}
	wr := make([]uint8, w)
	copy(wr, s.WallR)
	for x := len(s.WallR); x < w; x++ {
		wr[x] = uint8([]int{0, 2, 0, 1, 3, 0}[x%6])
	}
	s.WallL, s.WallR = wl, wr
	s.W, s.H = w, h
	s.dirty = true
}

// 入口(手前左の辺の真ん中)
func (s *Store) Entrance() Pt { return Pt{s.W / 2, s.H - 1} }
func (s *Store) Outside() Pt  { return Pt{s.W / 2, s.H} }

func (s *Store) In(x, y int) bool { return x >= 0 && y >= 0 && x < s.W && y < s.H }

func (s *Store) rebuild() {
	if !s.dirty {
		return
	}
	s.occ = make([][]int, s.W)
	for x := range s.occ {
		s.occ[x] = make([]int, s.H)
	}
	for _, m := range s.Machines {
		w, h := m.Size()
		for i := 0; i < w; i++ {
			for j := 0; j < h; j++ {
				if s.In(m.X+i, m.Y+j) {
					s.occ[m.X+i][m.Y+j] = m.ID
				}
			}
		}
	}
	s.distEnt = s.bfs(s.Entrance())
	s.dirty = false
}

func (s *Store) Walkable(x, y int) bool {
	if x == s.Outside().X && y == s.Outside().Y {
		return true
	}
	if !s.In(x, y) {
		return false
	}
	s.rebuild()
	return s.occ[x][y] == 0
}

func (s *Store) MachineAt(x, y int) *Machine {
	if !s.In(x, y) {
		return nil
	}
	s.rebuild()
	id := s.occ[x][y]
	if id == 0 {
		return nil
	}
	return s.ByID(id)
}

func (s *Store) ByID(id int) *Machine {
	for _, m := range s.Machines {
		if m.ID == id {
			return m
		}
	}
	return nil
}

// 置けるか。理由も返す
func (s *Store) CanPlace(g Genre, x, y int, flip bool, ignore int) (bool, string) {
	d := &Machines[g]
	w, h := d.W, d.H
	if flip {
		w, h = h, w
	}
	s.rebuild()
	ent := s.Entrance()
	for i := 0; i < w; i++ {
		for j := 0; j < h; j++ {
			px, py := x+i, y+j
			if !s.In(px, py) {
				return false, "床の外"
			}
			if id := s.occ[px][py]; id != 0 && id != ignore {
				return false, "ほかの台と重なる"
			}
			if px == ent.X && py == ent.Y {
				return false, "入口はふさげない"
			}
		}
	}
	for _, p := range spotsFor(g, x, y, flip) {
		if !s.In(p.X, p.Y) {
			return false, "正面に立つ場所がない"
		}
		if id := s.occ[p.X][p.Y]; id != 0 && id != ignore {
			return false, "正面がふさがっている"
		}
	}
	// 置いたあと、入口から全部の台の正面へ歩けるか
	blocked := map[Pt]bool{}
	for i := 0; i < w; i++ {
		for j := 0; j < h; j++ {
			blocked[Pt{x + i, y + j}] = true
		}
	}
	dist := s.bfsWith(ent, func(px, py int) bool {
		if blocked[Pt{px, py}] {
			return false
		}
		id := s.occ[px][py]
		return id == 0 || id == ignore
	})
	check := func(p Pt) bool { return dist[p.X][p.Y] >= 0 }
	for _, p := range spotsFor(g, x, y, flip) {
		if !check(p) {
			return false, "そこへ歩いて行けない"
		}
	}
	for _, m := range s.Machines {
		if m.ID == ignore {
			continue
		}
		for _, p := range m.Spots() {
			if s.In(p.X, p.Y) && !check(p) {
				return false, "ほかの台への通路をふさぐ"
			}
		}
	}
	return true, ""
}

func (s *Store) Place(m *Machine) {
	s.Machines = append(s.Machines, m)
	m.Users = make([]int, len(m.Spots()))
	for i := range m.Users {
		m.Users[i] = -1
	}
	s.dirty = true
}

func (s *Store) Remove(m *Machine) {
	for i, mm := range s.Machines {
		if mm == m {
			s.Machines = append(s.Machines[:i], s.Machines[i+1:]...)
			break
		}
	}
	s.dirty = true
}

// 置いた台の中で、ジャンル g に一番近いものまでの距離(マス)
func (s *Store) nearest(g Genre, x, y int) int {
	best := 999
	for _, m := range s.Machines {
		if m.Genre != g {
			continue
		}
		d := absi(m.X-x) + absi(m.Y-y)
		if d < best {
			best = d
		}
	}
	return best
}

// マス (x,y) の居心地(観葉植物の数)
func (s *Store) decorAt(x, y int) float64 {
	v := 0.0
	for _, m := range s.Machines {
		if m.Genre != GPlant {
			continue
		}
		if absi(m.X-x)+absi(m.Y-y) <= DecorRadius {
			v += 1
		}
	}
	return math.Min(v, 3)
}

func (s *Store) Area() int { return s.W * s.H }

func (s *Store) GameCount() int {
	n := 0
	for _, m := range s.Machines {
		if k := m.Def().Kind; k == KindGame || k == KindCrane {
			n++
		}
	}
	return n
}
