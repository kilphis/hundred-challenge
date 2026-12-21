package main

import (
	"crypto/rand"
	"encoding/json"
	"math"
	mrand "math/rand"
	"strconv"
	"strings"
	"sync"
	"time"
	"unicode/utf8"
)

type Conn struct {
	send  chan []byte
	close func(reason string)
}

type Member struct {
	ID    int
	Key   string
	Name  string
	Conn  *Conn
	Marks map[string]string
	Done  bool      // 票を確定した
	Eaten int       // 焼き場で食べた枚数
	Bot   bool      // 人数合わせのボット(接続を持たない。Key は空)
	Next  time.Time // ボットが次に動く時刻
	Plate []Taken   // 取り皿に乗っている、最近食べた肉(古い順。PlateMax 枚まで)
	Chew  time.Time // この時刻まで食べている(もぐもぐ中はトングを持てない。put/eat を受け付けない)
}

// 取り皿に乗った肉1枚。食べた瞬間の焼き加減(raw/good/burnt)を覚えておく
type Taken struct {
	Item  string `json:"item"`
	Stage string `json:"stage"`
}

// 大皿(机の上)。肉は Left 枚残っている。ID は焼き場を始めるたびに振り直す(画面が「運ばれてきた」動きを出せるように)
type Platter struct {
	ID      int
	Item    string
	Left    int
	Size    string    // 皿の大きさ(DishSizes の "L" / "S")
	Cap     int       // 載る肉の最大枚数
	C, R    int       // 机のマスの左上(列, 行。space.go)
	W, H    int       // いまの向きでの幅・高さ(マス)
	EmptyAt time.Time // 肉が尽きた時刻(PlatterClearMs 後に下げる。まだ尽きていなければゼロ)
}

// 網の上の肉1枚。段階(生/良/焦)は Start からの経過時間で決まる
type Piece struct {
	ID    int
	Item  string
	Start time.Time
	X, Y  float64
}

type Room struct {
	mu       sync.Mutex
	Code     string
	Phase    string // lobby / vote / result / grill
	Pieces   []*Piece
	nextPc   int
	Platters []*Platter
	nextPl   int
	Orders   []*Order // 注文中(まだ届いていない)。order.go
	nextOr   int
	HostKey  string
	Members  []*Member
	nextID   int
	Last     time.Time
}

type MemberView struct {
	ID     int     `json:"id"`
	Name   string  `json:"name"`
	Online bool    `json:"online"`
	Voted  int     `json:"voted"`
	Done   bool    `json:"done"`
	Eaten  int     `json:"eaten"`
	Bot    bool    `json:"bot"`
	Plate  []Taken `json:"plate"`
	Chew   int64   `json:"chew"` // あと何ミリ秒食べているか(0 = トングを持てる)。画面が受信時刻から進める
}

type PlatterView struct {
	ID   int    `json:"id"`
	Item string `json:"item"`
	Left int    `json:"left"`
	Max  int    `json:"max"`
	Size string `json:"size"`
	C    int    `json:"c"`
	R    int    `json:"r"`
	W    int    `json:"w"`
	H    int    `json:"h"`
}

type PieceView struct {
	ID   int     `json:"id"`
	Item string  `json:"item"`
	Age  int64   `json:"age"` // 置いてからの経過(ミリ秒)。画面が受信時刻から進める
	X    float64 `json:"x"`
	Y    float64 `json:"y"`
}

type GrillCfg struct {
	RawMs  int `json:"rawMs"`
	GoodMs int `json:"goodMs"`
	Max    int `json:"max"` // 網に同時に乗る枚数の上限
	ChewMs int `json:"chewMs"`
}

type State struct {
	T        string            `json:"t"`
	Code     string            `json:"code"`
	Phase    string            `json:"phase"`
	HostID   int               `json:"hostId"`
	You      int               `json:"you"`
	Members  []MemberView      `json:"members"`
	Mine     map[string]string `json:"mine"`
	Result   *Result           `json:"result,omitempty"`
	Pieces   []PieceView       `json:"pieces,omitempty"`
	Platters []PlatterView     `json:"platters,omitempty"` // 机の上の大皿
	Grill    *GrillCfg         `json:"grill,omitempty"`
	PickN    int               `json:"pickN"`
	Order    []string          `json:"order,omitempty"`  // 焼き場の「注文リスト」(注文の印が付いた品)
	Orders   []OrderView       `json:"orders,omitempty"` // 注文メニューで頼んで、まだ届いていない品
	Space    *SpaceView        `json:"space,omitempty"`  // 机のマス目(space.go)
	QueueMax int               `json:"queueMax,omitempty"`
	WaitMs   int               `json:"waitMs,omitempty"` // 注文してから皿が届くまで(OrderWaitMs)
}

type Msg struct {
	T    string  `json:"t"`
	Item string  `json:"item"`
	Mark string  `json:"mark"`
	ID   int     `json:"id"`
	X    float64 `json:"x"` // put: 網に置く位置(網の中心が 0,0、半径が 1)
	Y    float64 `json:"y"`
	Size string  `json:"size"` // order: 皿の大きさ("L" / "S")
	Col  int     `json:"col"`  // place / move: 机のマスの左上
	Row  int     `json:"row"`
	Rot  bool    `json:"rot"` // place / move: たて向き
}

func newCode() string {
	b := make([]byte, CodeLen)
	rand.Read(b)
	for i := range b {
		b[i] = CodeChars[int(b[i])%len(CodeChars)]
	}
	return string(b)
}

func cleanName(s string) string {
	s = strings.TrimSpace(s)
	if utf8.RuneCountInString(s) > MaxNameRunes {
		s = string([]rune(s)[:MaxNameRunes])
	}
	return s
}

func validKey(k string) bool { return len(k) >= 8 && len(k) <= 64 }

// join は入室・再入室。同じ key なら同じ人として戻す(古い接続は切る)。
func (r *Room) join(key, name string, c *Conn) (*Member, string) {
	r.mu.Lock()
	defer r.mu.Unlock()
	var m *Member
	for _, x := range r.Members {
		if x.Key == key {
			m = x
		}
	}
	if m == nil {
		if len(r.Members) >= MaxMembers {
			return nil, "満員です(最大10人)"
		}
		r.nextID++
		m = &Member{ID: r.nextID, Key: key, Marks: map[string]string{}}
		r.Members = append(r.Members, m)
	}
	m.Name = name
	if m.Conn != nil {
		m.Conn.close("別のタブで開き直されました")
	}
	m.Conn = c
	r.Last = time.Now()
	r.broadcastLocked()
	return m, ""
}

func (r *Room) leave(m *Member, c *Conn) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if m.Conn == c {
		m.Conn = nil
		r.broadcastLocked()
	}
}

func (r *Room) handle(m *Member, msg Msg) {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.Last = time.Now()
	host := m.Key == r.HostKey
	switch msg.T {
	case "vote":
		if r.Phase != "vote" || !itemExists(msg.Item) {
			return
		}
		switch msg.Mark {
		case "love", "ok", "ng":
			m.Marks[msg.Item] = msg.Mark
		case "":
			delete(m.Marks, msg.Item)
		default:
			return
		}
	case "start": // ロビー → すぐ焼き場(投票・結果は通らない。2026-12-21)
		if !host || r.Phase != "lobby" {
			return
		}
		if !r.startGrillLocked() {
			return
		}
	case "addbot": // ロビーでホストがボットを足す(人数合わせ)
		if !host || r.Phase != "lobby" || len(r.Members) >= MaxMembers {
			return
		}
		r.nextID++
		r.Members = append(r.Members, &Member{ID: r.nextID, Name: r.botNameLocked(), Marks: map[string]string{}, Bot: true})
	case "rmbot": // msg.ID のボットを外す(ID が 0 なら最後に足したボット)
		if !host || r.Phase != "lobby" {
			return
		}
		for i := len(r.Members) - 1; i >= 0; i-- {
			if b := r.Members[i]; b.Bot && (msg.ID == 0 || b.ID == msg.ID) {
				r.Members = append(r.Members[:i], r.Members[i+1:]...)
				break
			}
		}
	case "confirm", "unconfirm":
		if r.Phase != "vote" {
			return
		}
		m.Done = msg.T == "confirm"
	case "reveal":
		if !host || r.Phase != "vote" {
			return
		}
		r.Phase = "result"
	case "grill", "again":
		if !host || (msg.T == "grill" && r.Phase != "result") || (msg.T == "again" && r.Phase != "grill") {
			return
		}
		if !r.startGrillLocked() {
			return
		}
	case "eat":
		if r.Phase != "grill" || time.Now().Before(m.Chew) { // 食べている間はトングを持てない
			return
		}
		for i, p := range r.Pieces {
			if p.ID == msg.ID {
				r.eatLocked(m, i, time.Now())
				break
			}
		}
	case "put": // 大皿(msg.ID)の肉を1枚、網の(msg.X, msg.Y)に乗せる
		if r.Phase != "grill" || time.Now().Before(m.Chew) || len(r.Pieces) >= GrillPieces ||
			math.Hypot(msg.X, msg.Y) > PutRadius { // NaN は JSON に書けないので来ない
			return
		}
		pl := r.platterLocked(msg.ID)
		if pl == nil {
			return
		}
		r.putLocked(pl, msg.X, msg.Y, time.Now())
	case "order": // 注文メニューで品(msg.Item)を大きさ msg.Size(空なら L)で頼む。届くまでは order.go
		if !r.orderLocked(m, msg.Item, msg.Size, time.Now()) {
			return
		}
	case "place": // 届いた注文(msg.ID)を机のマス(msg.Col, msg.Row)に置く。msg.Rot でたて向き
		if !r.placeLocked(msg.ID, msg.Col, msg.Row, msg.Rot, time.Now()) {
			return
		}
	case "move": // 置いた大皿(msg.ID)を別のマスへ動かす
		if !r.moveLocked(msg.ID, msg.Col, msg.Row, msg.Rot) {
			return
		}
	case "clear": // 肉が尽きた大皿(msg.ID)を下げる
		if !r.clearLocked(msg.ID) {
			return
		}
	case "back": // 待機にもどる(票は残す。確定だけ外す)
		if !host || (r.Phase != "result" && r.Phase != "grill") {
			return
		}
		r.Phase = "lobby"
		r.Pieces = nil
		r.Platters = nil
		r.Orders = nil
		for _, x := range r.Members {
			x.Done = false
			x.Eaten = 0
			x.Plate = nil
			x.Chew = time.Time{}
		}
	default:
		return
	}
	r.broadcastLocked()
}

func (r *Room) ballotsLocked() []Ballot {
	bs := make([]Ballot, 0, len(r.Members))
	for _, m := range r.Members {
		bs = append(bs, Ballot{m.Name, m.Marks})
	}
	return bs
}

// grillOrderLocked は網に乗せる品。票があれば集計の上位 PickN 品、無ければ StartOrder。
func (r *Room) grillOrderLocked() []string {
	res := Match(Items, r.ballotsLocked())
	var order []string
	for i, row := range res.Picks {
		if i < PickN {
			order = append(order, row.Item)
		}
	}
	if len(order) == 0 {
		order = StartOrder
	}
	return order
}

// startGrillLocked は大皿を机に並べ、StartOnGrill 枚だけ大皿から網に乗せて焼き場を始める。注文が空なら false。
func (r *Room) startGrillLocked() bool {
	order := r.grillOrderLocked()
	n := len(order)
	if n == 0 {
		return false
	}
	if n > StartPlatters {
		n = StartPlatters
	}
	now := time.Now()
	r.Platters = r.Platters[:0]
	r.Orders = nil
	for i := 0; i < n; i++ {
		r.nextPl++
		sp := StartSpots[i]
		w, h, _ := dishDims("L", sp[2] == 1)
		r.Platters = append(r.Platters, &Platter{ID: r.nextPl, Item: order[i], Size: "L", Cap: PlatterPieces, Left: PlatterPieces, C: sp[0], R: sp[1], W: w, H: h})
	}
	perm := mrand.Perm(StartOnGrill) // 焼き始めの古い順を位置とずらす
	r.Pieces = r.Pieces[:0]
	for i := 0; i < StartOnGrill; i++ {
		start := now.Add(-time.Duration(perm[i]*StaggerMs) * time.Millisecond)
		r.putLocked(r.Platters[i%n], GrillSpots[i][0], GrillSpots[i][1], start)
	}
	for _, m := range r.Members {
		m.Eaten = 0
		m.Plate = nil
		m.Chew = time.Time{}
		if m.Bot {
			m.Next = now.Add(botWait())
		}
	}
	r.Phase = "grill"
	return true
}

func (r *Room) platterLocked(id int) *Platter {
	for _, pl := range r.Platters {
		if pl.ID == id && pl.Left > 0 {
			return pl
		}
	}
	return nil
}

// putLocked は大皿の肉を1枚、網の(x,y)に start から焼きはじめる肉として乗せる。
func (r *Room) putLocked(pl *Platter, x, y float64, start time.Time) {
	pl.Left--
	if pl.Left <= 0 {
		pl.EmptyAt = time.Now()
	}
	r.nextPc++
	r.Pieces = append(r.Pieces, &Piece{ID: r.nextPc, Item: pl.Item, Start: start, X: x, Y: y})
}

func stageOfAge(ms int64) string {
	switch {
	case ms < RawMs:
		return "raw"
	case ms < RawMs+GoodMs:
		return "good"
	}
	return "burnt"
}

// eatLocked は網の i 番目の肉を m が食べる。肉は網から消えて、m の取り皿に乗る。
func (r *Room) eatLocked(m *Member, i int, now time.Time) {
	p := r.Pieces[i]
	r.Pieces = append(r.Pieces[:i], r.Pieces[i+1:]...)
	m.Eaten++
	m.Chew = now.Add(ChewMs * time.Millisecond)
	m.Plate = append(m.Plate, Taken{p.Item, stageOfAge(now.Sub(p.Start).Milliseconds())})
	if len(m.Plate) > PlateMax {
		m.Plate = m.Plate[len(m.Plate)-PlateMax:]
	}
}

// freeSpotLocked は網の上で、ほかの肉から SpotGap 以上はなれた置き場所(GrillSpots を順に見る)。
func (r *Room) freeSpotLocked() (float64, float64, bool) {
	for _, s := range GrillSpots {
		free := true
		for _, p := range r.Pieces {
			if math.Hypot(p.X-s[0], p.Y-s[1]) < SpotGap {
				free = false
				break
			}
		}
		if free {
			return s[0], s[1], true
		}
	}
	return 0, 0, false
}

func itemExists(id string) bool {
	for _, it := range Items {
		if it.ID == id {
			return true
		}
	}
	return false
}

// broadcastLocked は全員に「全状態」を送る(差分にしない。再接続も同じ処理で済む)。
func (r *Room) broadcastLocked() {
	views := make([]MemberView, 0, len(r.Members))
	hostID := 0
	for _, m := range r.Members {
		views = append(views, MemberView{m.ID, m.Name, m.Conn != nil || m.Bot, len(m.Marks), m.Done, m.Eaten, m.Bot, append([]Taken{}, m.Plate...), max(0, time.Until(m.Chew).Milliseconds())})
		if m.Key == r.HostKey {
			hostID = m.ID
		}
	}
	var res *Result
	var pcs []PieceView
	var pls []PlatterView
	var grill *GrillCfg
	var order []string
	var ords []OrderView
	if r.Phase == "result" || r.Phase == "grill" {
		x := Match(Items, r.ballotsLocked())
		res = &x
	}
	if r.Phase == "grill" {
		now := time.Now()
		for _, p := range r.Pieces {
			pcs = append(pcs, PieceView{p.ID, p.Item, now.Sub(p.Start).Milliseconds(), p.X, p.Y})
		}
		for _, pl := range r.Platters {
			pls = append(pls, PlatterView{pl.ID, pl.Item, pl.Left, pl.Cap, pl.Size, pl.C, pl.R, pl.W, pl.H})
		}
		grill = &GrillCfg{RawMs, GoodMs, GrillPieces, ChewMs}
		order = r.grillOrderLocked()
		ords = r.ordersView(time.Now())
		res = nil // 焼き場では結果表を送らない
	}
	var space *SpaceView
	queueMax, waitMs := 0, 0
	if r.Phase == "grill" {
		space = table.view(r.Platters)
		queueMax, waitMs = OrderQueueMax, OrderWaitMs
	}
	for _, m := range r.Members {
		if m.Conn == nil {
			continue
		}
		st := State{"state", r.Code, r.Phase, hostID, m.ID, views, m.Marks, res, pcs, pls, grill, PickN, order, ords, space, queueMax, waitMs}
		b, _ := json.Marshal(st)
		select {
		case m.Conn.send <- b:
		default:
			m.Conn.close("送信が追いつきません")
		}
	}
}

// botNameLocked は使われていないボット名。足りなければ「ボットN」。
func (r *Room) botNameLocked() string {
	used := map[string]bool{}
	for _, m := range r.Members {
		used[m.Name] = true
	}
	for _, n := range BotNames {
		if !used[n] {
			return n
		}
	}
	return "ボット" + strconv.Itoa(r.nextID)
}

func botWait() time.Duration {
	return time.Duration(BotEatMinMs+mrand.Intn(BotEatMaxMs-BotEatMinMs)) * time.Millisecond
}

// botTick は焼き場のボットの動き。網の肉が BotKeepOnGrill 枚より少なければ大皿から1枚乗せ、
// そうでなければ「食べごろ」でいちばん長く焼けている肉を食べる。
// 部屋の Last は更新しない(ボットだけで部屋が生き残らないように)。
func (r *Room) botTick() {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.Phase != "grill" {
		return
	}
	now := time.Now()
	changed := false
	for _, m := range r.Members {
		if !m.Bot || now.Before(m.Next) || now.Before(m.Chew) {
			continue
		}
		if len(r.Pieces) < BotKeepOnGrill {
			var pl *Platter
			for _, x := range r.Platters { // いちばん残っている大皿から取る
				if x.Left > 0 && (pl == nil || x.Left > pl.Left) {
					pl = x
				}
			}
			if x, y, ok := r.freeSpotLocked(); ok && pl != nil {
				r.putLocked(pl, x, y, now)
				m.Next = now.Add(botWait())
				changed = true
				continue
			}
		}
		var pick int = -1
		var best int64 = -1
		for i, p := range r.Pieces {
			age := now.Sub(p.Start).Milliseconds()
			if age >= RawMs && age < RawMs+GoodMs && age > best {
				pick, best = i, age
			}
		}
		if pick < 0 {
			m.Next = now.Add(time.Second) // 食べごろが無い。すこし待って見直す
			continue
		}
		r.eatLocked(m, pick, now)
		m.Next = now.Add(botWait())
		changed = true
	}
	if changed {
		r.broadcastLocked()
	}
}
