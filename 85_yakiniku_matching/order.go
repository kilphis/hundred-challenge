package main

import "time"

// 注文メニュー(2026-12-21)の、サーバー側の処理。数は defs.go。
// 流れ: order(品・大きさ)→ 注文中の列(Orders)に入る → OrderWaitMs 後に「届く」(画面の In=0)
//   → 誰かが机のマスを選んで place すると大皿になる(space.go)。置かないあいだは届いたまま待つ。

// 注文1件。ReadyAt を過ぎると、置き場があれば大皿になる。
type Order struct {
	ID      int
	Item    string
	Size    string // 皿の大きさ(DishSizes のキー)
	By      int    // 注文した人(Member.ID)
	ReadyAt time.Time
}

type OrderView struct {
	ID   int    `json:"id"`
	Item string `json:"item"`
	Size string `json:"size"`
	W    int    `json:"w"` // 向きを回す前の幅・高さ(マス)
	H    int    `json:"h"`
	By   int    `json:"by"`
	In   int64  `json:"in"` // 届くまでの残り(ミリ秒)。0 は「届いた。置き場所を決めて」
}

// orderLocked は m の注文を列に足す。size が空なら "L"。焼き場でないとき・知らない品や大きさ・列がいっぱいのときは false。
func (r *Room) orderLocked(m *Member, item, size string, now time.Time) bool {
	if size == "" {
		size = "L"
	}
	if _, ok := DishSizes[size]; !ok || r.Phase != "grill" || !itemExists(item) || len(r.Orders) >= OrderQueueMax {
		return false
	}
	r.nextOr++
	r.Orders = append(r.Orders, &Order{r.nextOr, item, size, m.ID, now.Add(OrderWaitMs * time.Millisecond)})
	return true
}

// serveTickLocked は、尽きて時間がたった皿を下げる(マスをあける)。変わったら true。
func (r *Room) serveTickLocked(now time.Time) bool {
	changed := false
	kept := r.Platters[:0]
	for _, pl := range r.Platters {
		if pl.Left <= 0 && !pl.EmptyAt.IsZero() && now.Sub(pl.EmptyAt) >= PlatterClearMs*time.Millisecond {
			changed = true
			continue
		}
		kept = append(kept, pl)
	}
	r.Platters = kept
	return changed
}

// serveTick は serveTickLocked を部屋の鍵つきで呼ぶ(main.go の botLoop から)。
func (r *Room) serveTick() {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.Phase == "grill" && r.serveTickLocked(time.Now()) {
		r.broadcastLocked()
	}
}

// ordersView は注文中の列を画面に送る形にする。
func (r *Room) ordersView(now time.Time) []OrderView {
	var out []OrderView
	for _, o := range r.Orders {
		in := o.ReadyAt.Sub(now).Milliseconds()
		if in < 0 {
			in = 0
		}
		w, h, _ := dishDims(o.Size, false)
		out = append(out, OrderView{o.ID, o.Item, o.Size, w, h, o.By, in})
	}
	return out
}
