package main

import (
	"testing"
	"time"
)

// 焼き場を始めた部屋(人1人・ボット1人)を作る
func grillRoom(t *testing.T) (*Room, *Member, *Member) {
	t.Helper()
	r := &Room{Code: "TEST22", Phase: "lobby", HostKey: "hostkey-1234"}
	me := &Member{ID: 1, Key: "hostkey-1234", Name: "たろう"}
	bot := &Member{ID: 2, Name: "ポチ", Bot: true}
	r.Members = []*Member{me, bot}
	r.handle(me, Msg{T: "start"})
	if r.Phase != "grill" {
		t.Fatalf("焼き場に入れない: %s", r.Phase)
	}
	return r, me, bot
}

func stock(r *Room) int {
	n := 0
	for _, pl := range r.Platters {
		n += pl.Left
	}
	return n
}

func TestStartPlatters(t *testing.T) {
	r, _, _ := grillRoom(t)
	if len(r.Platters) != StartPlatters {
		t.Fatalf("大皿の数 %d, 期待 %d", len(r.Platters), StartPlatters)
	}
	if len(r.Pieces) != StartOnGrill {
		t.Fatalf("網の肉 %d, 期待 %d", len(r.Pieces), StartOnGrill)
	}
	// 肉の総数は変わらない: 大皿に残っている枚数 + 網の枚数 = 皿の数 × 1皿の枚数
	if got := stock(r) + len(r.Pieces); got != StartPlatters*PlatterPieces {
		t.Fatalf("肉の総数 %d", got)
	}
}

func TestPut(t *testing.T) {
	r, me, _ := grillRoom(t)
	id := r.Platters[1].ID
	before, left := len(r.Pieces), r.Platters[1].Left
	r.handle(me, Msg{T: "put", ID: id, X: 0.2, Y: -0.3})
	if len(r.Pieces) != before+1 || r.Platters[1].Left != left-1 {
		t.Fatalf("乗せられていない: 網 %d→%d 皿 %d→%d", before, len(r.Pieces), left, r.Platters[1].Left)
	}
	p := r.Pieces[len(r.Pieces)-1]
	if p.Item != r.Platters[1].Item || p.X != 0.2 || p.Y != -0.3 {
		t.Fatalf("置いた肉がちがう: %+v", p)
	}
	// 網の外・存在しない皿は無視
	n := len(r.Pieces)
	r.handle(me, Msg{T: "put", ID: id, X: 0.9, Y: 0.9})
	r.handle(me, Msg{T: "put", ID: 9999, X: 0, Y: 0})
	if len(r.Pieces) != n {
		t.Fatal("範囲外・存在しない皿を受けた")
	}
}

func TestPutLimits(t *testing.T) {
	r, me, _ := grillRoom(t)
	// 網がいっぱいになるまで乗せる
	for i := 0; i < 20; i++ {
		r.handle(me, Msg{T: "put", ID: r.Platters[0].ID, X: 0, Y: 0})
	}
	if len(r.Pieces) != GrillPieces {
		t.Fatalf("網の上限 %d を超えた/届かない: %d", GrillPieces, len(r.Pieces))
	}
	// 皿が空になったら乗せられない
	r.Pieces = nil
	r.Platters[2].Left = 0
	r.handle(me, Msg{T: "put", ID: r.Platters[2].ID, X: 0, Y: 0})
	if len(r.Pieces) != 0 {
		t.Fatal("空の皿から乗せられた")
	}
	// ロビーでは乗せられない
	r.Phase = "lobby"
	r.handle(me, Msg{T: "put", ID: r.Platters[0].ID, X: 0, Y: 0})
	if len(r.Pieces) != 0 {
		t.Fatal("焼き場の外で乗せられた")
	}
}

func TestEatToPlate(t *testing.T) {
	r, me, _ := grillRoom(t)
	// 食べると、肉が網から消え、取り皿に焼き加減つきで乗る。PlateMax を超えた分は古い順に消える
	r.Pieces = nil
	now := time.Now()
	for i, age := range []int{1000, RawMs + 1000, RawMs + GoodMs + 1000, RawMs + 2000} {
		r.nextPc++
		r.Pieces = append(r.Pieces, &Piece{ID: r.nextPc, Item: "rosu", Start: now.Add(-time.Duration(age) * time.Millisecond)})
		me.Chew = time.Time{} // もぐもぐ待ちはここでは見ない(TestChewLocksTongs)
		r.handle(me, Msg{T: "eat", ID: r.nextPc})
		if len(r.Pieces) != 0 || me.Eaten != i+1 {
			t.Fatalf("%d 枚目が食べられていない", i+1)
		}
	}
	if len(me.Plate) != PlateMax {
		t.Fatalf("取り皿の枚数 %d, 期待 %d", len(me.Plate), PlateMax)
	}
	want := []string{"good", "burnt", "good"} // 最後の3枚(生 は押し出された)
	for i, w := range want {
		if me.Plate[i].Stage != w {
			t.Fatalf("取り皿 %d 枚目 %s, 期待 %s", i, me.Plate[i].Stage, w)
		}
	}
}

func TestChewLocksTongs(t *testing.T) {
	r, me, _ := grillRoom(t)
	// 食べた直後(もぐもぐ中)は、網の肉も大皿の肉もつかめない。ChewMs が過ぎればまた持てる
	r.handle(me, Msg{T: "eat", ID: r.Pieces[0].ID})
	n, left := len(r.Pieces), stock(r)
	if !time.Now().Before(me.Chew) {
		t.Fatal("食べたのにもぐもぐ中になっていない")
	}
	r.handle(me, Msg{T: "eat", ID: r.Pieces[0].ID})
	r.handle(me, Msg{T: "put", ID: r.Platters[0].ID, X: 0.1, Y: 0.1})
	if me.Eaten != 1 || len(r.Pieces) != n || stock(r) != left {
		t.Fatal("もぐもぐ中なのにトングが使えた")
	}
	me.Chew = time.Now().Add(-time.Millisecond) // 食べ終わった
	r.handle(me, Msg{T: "eat", ID: r.Pieces[0].ID})
	if me.Eaten != 2 {
		t.Fatal("食べ終わってもトングが持てない")
	}
}

func TestResetOnAgainAndBack(t *testing.T) {
	r, me, _ := grillRoom(t)
	r.handle(me, Msg{T: "eat", ID: r.Pieces[0].ID})
	oldID := r.Platters[0].ID
	r.handle(me, Msg{T: "again"})
	if me.Eaten != 0 || len(me.Plate) != 0 || stock(r)+len(r.Pieces) != StartPlatters*PlatterPieces {
		t.Fatal("もう一度焼くで元に戻っていない")
	}
	if r.Platters[0].ID == oldID {
		t.Fatal("大皿の ID が振り直されていない(画面が運ばれる動きを出せない)")
	}
	r.handle(me, Msg{T: "back"})
	if r.Platters != nil || r.Pieces != nil {
		t.Fatal("ロビーにもどっても机が残っている")
	}
}

func TestBotPutsThenEats(t *testing.T) {
	r, _, bot := grillRoom(t)
	r.Pieces = r.Pieces[:1] // 網が寂しい
	bot.Next = time.Now().Add(-time.Second)
	before, s := len(r.Pieces), stock(r)
	r.botTick()
	if len(r.Pieces) != before+1 || stock(r) != s-1 {
		t.Fatalf("ボットが大皿から乗せていない: 網 %d→%d", before, len(r.Pieces))
	}
	// 網に十分あって食べごろがあれば食べる
	for len(r.Pieces) < BotKeepOnGrill {
		x, y, _ := r.freeSpotLocked()
		r.putLocked(r.Platters[0], x, y, time.Now())
	}
	r.Pieces[0].Start = time.Now().Add(-time.Duration(RawMs+2000) * time.Millisecond)
	bot.Next = time.Now().Add(-time.Second)
	r.botTick()
	if bot.Eaten != 1 || len(bot.Plate) != 1 || bot.Plate[0].Stage != "good" {
		t.Fatalf("ボットが食べていない: %+v", bot)
	}
}
