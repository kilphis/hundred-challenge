package main

import (
	"testing"
	"time"
)

// 注文は列に入り、待ち時間のあと「届いた」状態になる。置き場所は人が決める(place)まで皿にならない
func TestOrderArrivesThenPlaced(t *testing.T) {
	r, me, _ := grillRoom(t)
	r.handle(me, Msg{T: "order", Item: "harami"})
	if len(r.Orders) != 1 || len(r.Platters) != StartPlatters {
		t.Fatalf("注文は列に入るだけ: 列 %d 皿 %d", len(r.Orders), len(r.Platters))
	}
	id := r.Orders[0].ID
	now := time.Now()
	if v := r.ordersView(now); len(v) != 1 || v[0].In <= 0 || v[0].Size != "L" || v[0].W != 4 || v[0].H != 2 {
		t.Fatalf("届く前の見え方: %+v", v)
	}
	if r.placeLocked(id, 0, 3, false, now) {
		t.Fatal("待ち時間の前に置けてしまった")
	}
	late := now.Add(OrderWaitMs*time.Millisecond + time.Second)
	if v := r.ordersView(late); v[0].In != 0 {
		t.Fatalf("届いたら in=0: %+v", v)
	}
	r.serveTickLocked(late)
	if len(r.Platters) != StartPlatters {
		t.Fatal("届いただけで勝手に置かれた")
	}
	if !r.placeLocked(id, 0, 3, false, late) {
		t.Fatal("空きマスに置けない")
	}
	last := r.Platters[len(r.Platters)-1]
	if len(r.Orders) != 0 || last.Item != "harami" || last.Left != PlatterPieces || last.C != 0 || last.R != 3 || last.W != 4 || last.H != 2 {
		t.Fatalf("置いた皿が違う: 列 %d, %+v", len(r.Orders), last)
	}
}

func TestOrderRules(t *testing.T) {
	r, me, _ := grillRoom(t)
	r.handle(me, Msg{T: "order", Item: "nothing"})          // 知らない品
	r.handle(me, Msg{T: "order", Item: "rosu", Size: "XL"}) // 知らない大きさ
	if len(r.Orders) != 0 {
		t.Fatal("不正な注文を受けてしまった")
	}
	for i := 0; i < OrderQueueMax+2; i++ {
		r.handle(me, Msg{T: "order", Item: "rosu", Size: "S"})
	}
	if len(r.Orders) != OrderQueueMax {
		t.Fatalf("列の上限 %d を超えた: %d", OrderQueueMax, len(r.Orders))
	}
	r.Phase = "lobby"
	before := len(r.Orders)
	r.handle(me, Msg{T: "order", Item: "rosu"})
	if len(r.Orders) != before {
		t.Fatal("焼き場の外で頼めてしまった")
	}
}

// 肉が尽きた皿は、下げるまでマスをふさぐ。手で下げる(clear)と、置き場所があく
func TestEmptyPlatterBlocksUntilCleared(t *testing.T) {
	r, me, _ := grillRoom(t)
	pl := r.Platters[0]
	c, row := pl.C, pl.R
	if table.fits(r.Platters, c, row, 4, 2, 0) {
		t.Fatal("皿の上に置けてしまう")
	}
	r.handle(me, Msg{T: "clear", ID: pl.ID})
	if len(r.Platters) != StartPlatters {
		t.Fatal("肉が残っている皿を下げられた")
	}
	pl.Left, pl.EmptyAt = 0, time.Now()
	r.serveTickLocked(time.Now().Add(time.Second))
	if len(r.Platters) != StartPlatters {
		t.Fatal("尽きてすぐに自動で下がった")
	}
	r.handle(me, Msg{T: "clear", ID: pl.ID})
	if len(r.Platters) != StartPlatters-1 || !table.fits(r.Platters, c, row, 4, 2, 0) {
		t.Fatal("下げたのにマスがあかない")
	}
	// 放っておけば PlatterClearMs で自動で下がる
	q := r.Platters[0]
	q.Left, q.EmptyAt = 0, time.Now()
	r.serveTickLocked(time.Now().Add(PlatterClearMs*time.Millisecond + time.Second))
	if len(r.Platters) != StartPlatters-2 {
		t.Fatal("時間がたっても自動で下がらない")
	}
}

func TestBackClearsOrders(t *testing.T) {
	r, me, _ := grillRoom(t)
	r.handle(me, Msg{T: "order", Item: "rosu"})
	r.handle(me, Msg{T: "back"})
	if r.Orders != nil {
		t.Fatal("ロビーにもどっても注文が残っている")
	}
}
