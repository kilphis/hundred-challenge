package main

import (
	"strings"
	"testing"
	"time"
)

func TestSpaceShape(t *testing.T) {
	free := table.freeCells(nil)
	t.Logf("置けるマス %d / %d\n%s", free, SpaceCols*SpaceRows, strings.Join(table.view(nil).Map, "\n"))
	if free < 60 || free > 130 {
		t.Fatalf("置けるマスが想定外: %d(大皿 4×2 が10〜15枚入る広さにしたい)", free)
	}
	// 網の真上のマスは置けない
	gc, gr := (SpaceGrillX-SpaceX0)/SpaceCell, (SpaceGrillY-SpaceY0)/SpaceCell
	if !table.Blocked[int(gr)][int(gc)] {
		t.Fatal("網の中心のマスが置けることになっている")
	}
}

func TestStartSpotsFit(t *testing.T) {
	if len(StartSpots) < StartPlatters {
		t.Fatalf("StartSpots が足りない: %d < %d", len(StartSpots), StartPlatters)
	}
	var pls []*Platter
	for i, sp := range StartSpots {
		w, h, _ := dishDims("L", sp[2] == 1)
		if !table.fits(pls, sp[0], sp[1], w, h, 0) {
			t.Fatalf("StartSpots[%d] %v が置けない", i, sp)
		}
		pls = append(pls, &Platter{ID: i + 1, C: sp[0], R: sp[1], W: w, H: h})
	}
}

func TestPlaceMoveRules(t *testing.T) {
	r, me, _ := grillRoom(t)
	r.handle(me, Msg{T: "order", Item: "mino", Size: "S"})
	r.handle(me, Msg{T: "order", Item: "mino", Size: "L"})
	late := time.Now().Add(OrderWaitMs*time.Millisecond + time.Second)
	s, l := r.Orders[0].ID, r.Orders[1].ID
	// 網・皿・机の外には置けない
	pl := r.Platters[0]
	for name, ok := range map[string]bool{
		"皿の上":    r.placeLocked(s, pl.C, pl.R, false, late),
		"網の上":    r.placeLocked(s, 10, 3, false, late),
		"左の外":    r.placeLocked(s, -1, 0, false, late),
		"右の外":    r.placeLocked(s, SpaceCols-1, 0, false, late),
		"下の外":    r.placeLocked(s, 0, SpaceRows-1, false, late),
		"知らない注文": r.placeLocked(999, 0, 3, false, late),
	} {
		if ok {
			t.Fatalf("置けてはいけない場所に置けた: %s", name)
		}
	}
	if !r.placeLocked(s, 4, 0, false, late) { // 小(2×2)
		t.Fatal("小皿が置けない")
	}
	small := r.Platters[len(r.Platters)-1]
	if small.W != 2 || small.H != 2 || small.Cap != 3 || small.Left != 3 {
		t.Fatalf("小皿の中身: %+v", small)
	}
	// 大(4×2)をたて向き(2×4)に置く / 動かす
	if !r.placeLocked(l, 15, 0, true, late) {
		t.Fatal("たて向きで置けない")
	}
	big := r.Platters[len(r.Platters)-1]
	if big.W != 2 || big.H != 4 {
		t.Fatalf("たて向きの大きさ: %dx%d", big.W, big.H)
	}
	if r.moveLocked(big.ID, 0, 1, false) { // 最初の大皿と重なる
		t.Fatal("ほかの皿に重ねて動かせた")
	}
	if !r.moveLocked(big.ID, 0, 3, false) || big.W != 4 || big.H != 2 || big.R != 3 {
		t.Fatalf("向きを変えて動かせない: %+v", big)
	}
	r.handle(me, Msg{T: "move", ID: big.ID, Col: 17, Row: 0}) // ふつうのメッセージ経由
	if big.C != 17 || big.R != 0 {
		t.Fatalf("move が効かない: %+v", big)
	}
}

// 机がいっぱいなら、届いた注文は置けずに待つ(肉が尽きる)
func TestTableFull(t *testing.T) {
	r, me, _ := grillRoom(t)
	r.Platters = r.Platters[:0]
	n := 0
	for row := 0; row < SpaceRows; row++ { // 4×2(よこ・たて)が入るかぎり左上から詰める
		for c := 0; c < SpaceCols; c++ {
			for _, rot := range []bool{false, true} {
				w, h, _ := dishDims("L", rot)
				if table.fits(r.Platters, c, row, w, h, 0) {
					r.nextPl++
					r.Platters = append(r.Platters, &Platter{ID: r.nextPl, Item: "rosu", Size: "L", Cap: 6, Left: 6, C: c, R: row, W: w, H: h})
					n++
					break
				}
			}
		}
	}
	t.Logf("詰めた大皿 %d 枚(残り %d マス)", n, table.freeCells(r.Platters))
	if n < 8 {
		t.Fatalf("大皿が %d 枚しか入らない(8枚は入る広さにしたい)", n)
	}
	r.handle(me, Msg{T: "order", Item: "rosu", Size: "L"})
	late := time.Now().Add(OrderWaitMs*time.Millisecond + time.Second)
	id := r.Orders[0].ID
	for row := 0; row < SpaceRows; row++ {
		for c := 0; c < SpaceCols; c++ {
			if r.placeLocked(id, c, row, false, late) || r.placeLocked(id, c, row, true, late) {
				t.Fatalf("満杯のはずが (%d,%d) に置けた", c, row)
			}
		}
	}
}
