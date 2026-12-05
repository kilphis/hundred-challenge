package main

import "testing"

// 数日回して保存→読み込みし、同じ店が戻って、続けて回せるか
func TestSaveLoadAndRun(t *testing.T) {
	w := NewWorld()
	if n := len(w.Store().Machines); n != 5 {
		t.Fatalf("最初の台が %d 台(5台のはず)", n)
	}
	for d := 0; d < 8; d++ {
		w.AutoPlay()
		for !w.Closed {
			w.Step(0.25)
			w.TakeEvents()
		}
		w.NextDay()
	}
	b, err := w.Marshal()
	if err != nil {
		t.Fatal(err)
	}
	w2, err := Unmarshal(b)
	if err != nil {
		t.Fatal(err)
	}
	if w2.Money != w.Money || w2.DayN != w.DayN || len(w2.Stores) != len(w.Stores) {
		t.Fatalf("戻らない: %d/%d %d/%d", w2.Money, w.Money, w2.DayN, w.DayN)
	}
	for i := range w.Stores {
		if len(w2.Stores[i].Machines) != len(w.Stores[i].Machines) {
			t.Fatalf("台の数が違う")
		}
	}
	for !w2.Closed {
		w2.Step(0.25)
		w2.TakeEvents()
	}
	if w2.Report.Stores[0].Visitors == 0 {
		t.Fatal("読み込み後に客が来ない")
	}
}

// 通路をふさぐ置き方は断られる
func TestNoBlocking(t *testing.T) {
	w := NewWorld()
	s := w.Store()
	s.Machines = nil
	s.dirty = true
	ent := s.Entrance()
	w.placeFree(s, GFighter, 1, 0, false) // 奥に1台
	// 入口のすぐ奥の行を全部ふさごうとすると、奥の台へ行けなくなるので断られる
	refused := false
	for x := 0; x < s.W; x++ {
		if ok, _ := s.CanPlace(GPlant, x, ent.Y-1, false, 0); ok {
			w.placeFree(s, GPlant, x, ent.Y-1, false)
		} else {
			refused = true
		}
	}
	if !refused {
		t.Fatal("入口の前を全部ふさげてしまった")
	}
}
