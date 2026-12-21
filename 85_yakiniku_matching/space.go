package main

import (
	"math"
	"time"
)

// 机の置き場(マス目)。2026-12-21、「机の広さには限りがあり、何をどこに置くかを考える」ためのゲーム性。
// 大皿は DishSizes の大きさのマスを占め、重ねて置けない。網のまわり・席の前の食器の帯は置けない。
// 数(マス幅・列数・皿の大きさ)は defs.go。座標は画面の SVG 座標(web/grill.js の GV と合わせる)。

type DishSize struct{ W, H, Cap int } // マスの幅・高さ(向き L=よこ長)と、載る肉の枚数

// 机のマス。Blocked[行][列] = 置けない(網・食器の帯の外)
type Space struct{ Blocked [SpaceRows][SpaceCols]bool }

var table = newSpace()

func newSpace() *Space {
	s := &Space{}
	for r := 0; r < SpaceRows; r++ {
		for c := 0; c < SpaceCols; c++ {
			// マスの四角のうち、網の円にいちばん近い点までの距離が、網の半径+すきまより近ければ置けない
			x0, y0 := float64(SpaceX0+c*SpaceCell), float64(SpaceY0+r*SpaceCell)
			nx := math.Max(x0, math.Min(SpaceGrillX, x0+SpaceCell))
			ny := math.Max(y0, math.Min(SpaceGrillY, y0+SpaceCell))
			s.Blocked[r][c] = math.Hypot(nx-SpaceGrillX, ny-SpaceGrillY) < SpaceGrillR
		}
	}
	return s
}

// dishDims は大きさ size の皿の、向き rot(true = たて向き)での幅と高さ。知らない大きさは ok=false。
func dishDims(size string, rot bool) (w, h int, ok bool) {
	d, ok := DishSizes[size]
	if !ok {
		return 0, 0, false
	}
	if rot {
		return d.H, d.W, true
	}
	return d.W, d.H, true
}

// fits は (c,r) から w×h マスが机の中で、網にかからず、except 以外の大皿とも重ならないとき true。
func (s *Space) fits(pls []*Platter, c, r, w, h, except int) bool {
	if w <= 0 || h <= 0 || c < 0 || r < 0 || c+w > SpaceCols || r+h > SpaceRows {
		return false
	}
	for y := r; y < r+h; y++ {
		for x := c; x < c+w; x++ {
			if s.Blocked[y][x] {
				return false
			}
		}
	}
	for _, p := range pls {
		if p.ID != except && c < p.C+p.W && p.C < c+w && r < p.R+p.H && p.R < r+h {
			return false
		}
	}
	return true
}

// freeCells は置けるマスの数(皿が載っていないもの)。画面の「あと何マス」に使う。
func (s *Space) freeCells(pls []*Platter) int {
	n := 0
	for r := 0; r < SpaceRows; r++ {
		for c := 0; c < SpaceCols; c++ {
			if !s.Blocked[r][c] && s.fits(pls, c, r, 1, 1, 0) {
				n++
			}
		}
	}
	return n
}

// SpaceView は画面に送るマス目。Map は行ごとの文字列(# = 置けない, . = 置ける)。
type SpaceView struct {
	X0   int      `json:"x0"`
	Y0   int      `json:"y0"`
	Cell int      `json:"cell"`
	Cols int      `json:"cols"`
	Rows int      `json:"rows"`
	Free int      `json:"free"` // いま皿が載っていないマスの数
	Map  []string `json:"map"`
}

func (s *Space) view(pls []*Platter) *SpaceView {
	v := &SpaceView{SpaceX0, SpaceY0, SpaceCell, SpaceCols, SpaceRows, s.freeCells(pls), nil}
	for r := 0; r < SpaceRows; r++ {
		row := make([]byte, SpaceCols)
		for c := range row {
			row[c] = '.'
			if s.Blocked[r][c] {
				row[c] = '#'
			}
		}
		v.Map = append(v.Map, string(row))
	}
	return v
}

// placeLocked は届いた注文 id(ReadyAt を過ぎたもの)を、マス (c,r) から rot の向きで大皿にして置く。
// 机に収まらない・ほかの皿や網にかかるときは false。
func (r *Room) placeLocked(id, c, row int, rot bool, now time.Time) bool {
	if r.Phase != "grill" {
		return false
	}
	for i, o := range r.Orders {
		if o.ID != id || now.Before(o.ReadyAt) {
			continue
		}
		w, h, ok := dishDims(o.Size, rot)
		if !ok || !table.fits(r.Platters, c, row, w, h, 0) {
			return false
		}
		r.Orders = append(r.Orders[:i], r.Orders[i+1:]...)
		r.nextPl++
		cp := DishSizes[o.Size].Cap
		r.Platters = append(r.Platters, &Platter{ID: r.nextPl, Item: o.Item, Size: o.Size, Cap: cp, Left: cp, C: c, R: row, W: w, H: h})
		return true
	}
	return false
}

// moveLocked は置いた大皿 id を、マス (c,r) へ rot の向きで動かす(自分自身とは重なってよい)。
func (r *Room) moveLocked(id, c, row int, rot bool) bool {
	if r.Phase != "grill" {
		return false
	}
	for _, p := range r.Platters {
		if p.ID != id {
			continue
		}
		w, h, ok := dishDims(p.Size, rot)
		if !ok || !table.fits(r.Platters, c, row, w, h, p.ID) {
			return false
		}
		p.C, p.R, p.W, p.H = c, row, w, h
		return true
	}
	return false
}

// clearLocked は肉が尽きた大皿 id を下げる。まだ肉が残っていれば false。
func (r *Room) clearLocked(id int) bool {
	if r.Phase != "grill" {
		return false
	}
	for i, p := range r.Platters {
		if p.ID == id && p.Left <= 0 {
			r.Platters = append(r.Platters[:i], r.Platters[i+1:]...)
			return true
		}
	}
	return false
}
