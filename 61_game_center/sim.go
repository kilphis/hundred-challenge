package main

import (
	"fmt"
	"math"
	"math/rand/v2"
	"sort"
)

type EvKind int

const (
	EvCoin EvKind = iota
	EvWin
	EvLose
	EvAngry
	EvBuild
	EvSell
	EvChime
	EvFanfare
	EvError
	EvClick
	EvRegister
)

type Event struct {
	Kind   EvKind
	Store  *Store
	X, Y   int
	Amount int
	Prize  int
}

// 新作(ジャンルごとの今買える作品)
type Title struct {
	Name   string
	Appeal float64
	Day    int
}

type DayReport struct {
	Day      int
	Stores   []StoreReport
	Revenue  int
	Costs    int
	Profit   int
	Money    int
	Releases []string
}

type StoreReport struct {
	Name      string
	Revenue   int
	Vending   int
	PrizeCost int
	Upkeep    int
	Rent      int
	Visitors  int
	Angry     int
	AvgSat    float64
	Rep       float64
	Machines  []MachReport
	Voices    []VoiceCount
}

type MachReport struct {
	Name  string
	Genre Genre
	Plays int
	Rev   int
	Prize int
	Util  float64
}

type VoiceCount struct {
	Key string
	N   int
}

type World struct {
	Stores   []*Store
	Cur      int
	Money    int
	DayN     int
	Minute   float64
	Closed   bool // 閉店して日報を見ている
	Titles   [GenreCount]Title
	NextRel  int
	nextID   int
	nextCust int
	events   []Event
	Log      []string // 画面の下に流すお知らせ
	Report   *DayReport
	History  []DayReport
	Spawn    []float64 // 店ごとの来客の端数
}

func NewWorld() *World {
	w := &World{Money: StartMoney, DayN: 1, Minute: OpenMinute, NextRel: 3}
	for g := Genre(0); g < GenreCount; g++ {
		w.Titles[g] = Title{Name: w.makeTitle(g), Appeal: 1.0, Day: 0}
	}
	s := NewStore(0)
	w.Stores = append(w.Stores, s)
	w.Spawn = append(w.Spawn, 0)
	// 最初から少し置いておく
	w.placeFree(s, GFighter, 2, 1, false)
	w.placeFree(s, GFighter, 3, 1, false)
	w.placeFree(s, GCrane, 6, 1, false)
	w.placeFree(s, GPuzzle, 0, 3, true)
	w.placeFree(s, GChange, 0, 5, true)
	return w
}

func (w *World) makeTitle(g Genre) string {
	b := TitleB[g]
	if len(b) == 0 {
		return Machines[g].Name
	}
	n := TitleA[rand.IntN(len(TitleA))] + b[rand.IntN(len(b))]
	if c := TitleC[rand.IntN(len(TitleC))]; c != "" {
		n += " " + c
	}
	return n
}

func (w *World) Store() *Store { return w.Stores[w.Cur] }

func (w *World) emit(e Event) { w.events = append(w.events, e) }

func (w *World) TakeEvents() []Event {
	e := w.events
	w.events = nil
	return e
}

func (w *World) log(f string, a ...any) {
	w.Log = append(w.Log, fmt.Sprintf(f, a...))
	if len(w.Log) > 40 {
		w.Log = w.Log[len(w.Log)-40:]
	}
}

// お金を払わずに置く(最初の店・読み込み用)
func (w *World) placeFree(s *Store, g Genre, x, y int, flip bool) *Machine {
	if ok, _ := s.CanPlace(g, x, y, flip, 0); !ok {
		return nil
	}
	m := w.newMachine(g, x, y, flip)
	s.Place(m)
	return m
}

func (w *World) newMachine(g Genre, x, y int, flip bool) *Machine {
	w.nextID++
	d := &Machines[g]
	t := w.Titles[g]
	return &Machine{
		ID: w.nextID, Genre: g, Title: t.Name, Appeal: t.Appeal,
		X: x, Y: y, Flip: flip, Price: d.Price, Bought: w.DayN,
		Cost: w.PriceOf(g), Prize: defaultPrize(g), Rate: CraneRateInit,
	}
}

func defaultPrize(g Genre) int {
	if g == GBigCrane {
		return 4
	}
	return 1
}

// 今買うといくらか(新作は高い)
func (w *World) PriceOf(g Genre) int {
	d := &Machines[g]
	t := w.Titles[g]
	age := w.DayN - t.Day
	prem := 0.0
	if t.Day > 0 && age < 6 {
		prem = NewPremium * (1 - float64(age)/6)
	}
	return int(float64(d.Cost)*(1+prem)/1000) * 1000
}

func (w *World) Unlocked(g Genre) bool {
	best := 0.0
	for _, s := range w.Stores {
		best = math.Max(best, s.Rep)
	}
	return best >= Machines[g].Unlock
}

// 台を置き直す(タダ)
func (w *World) Move(s *Store, m *Machine, x, y int, flip bool) (bool, string) {
	if ok, why := s.CanPlace(m.Genre, x, y, flip, m.ID); !ok {
		return false, why
	}
	for _, c := range s.Custs {
		if c.Target == m.ID {
			w.release(s, c)
			if c.State != SLeave {
				c.State, c.Timer, c.Path = SThink, 0.2, nil
			}
		}
	}
	m.X, m.Y, m.Flip = x, y, flip
	m.Users = make([]int, len(m.Spots()))
	for i := range m.Users {
		m.Users[i] = -1
	}
	m.Queue = nil
	s.dirty = true
	w.emit(Event{Kind: EvBuild, Store: s, X: x, Y: y})
	return true, ""
}

func (w *World) Buy(s *Store, g Genre, x, y int, flip bool) (bool, string) {
	if !w.Unlocked(g) {
		return false, fmt.Sprintf("評判★%.1f で解禁", Machines[g].Unlock)
	}
	cost := w.PriceOf(g)
	if w.Money < cost {
		return false, "お金が足りない"
	}
	if ok, why := s.CanPlace(g, x, y, flip, 0); !ok {
		return false, why
	}
	m := w.newMachine(g, x, y, flip)
	w.Money -= cost
	s.Place(m)
	w.emit(Event{Kind: EvBuild, Store: s, X: x, Y: y, Amount: -cost})
	return true, ""
}

func (w *World) Sell(s *Store, m *Machine) {
	back := int(float64(m.Cost) * SellRatio)
	// 遊んでいる客・並んでいる客は考え直す
	for _, c := range s.Custs {
		if c.Target == m.ID {
			w.release(s, c)
			if c.State != SLeave {
				c.State, c.Timer, c.Path = SThink, 0.2, nil
			}
		}
	}
	s.Remove(m)
	w.Money += back
	w.emit(Event{Kind: EvSell, Store: s, X: m.X, Y: m.Y, Amount: back})
}

// 向きを変える(置けるときだけ)
func (w *World) Flip(s *Store, m *Machine) bool {
	if ok, _ := s.CanPlace(m.Genre, m.X, m.Y, !m.Flip, m.ID); !ok {
		return false
	}
	for _, c := range s.Custs {
		if c.Target == m.ID {
			w.release(s, c)
			if c.State != SLeave {
				c.State, c.Timer, c.Path = SThink, 0.2, nil
			}
		}
	}
	m.Flip = !m.Flip
	m.Users = make([]int, len(m.Spots()))
	for i := range m.Users {
		m.Users[i] = -1
	}
	m.Queue = nil
	s.dirty = true
	return true
}

// 床を広げる値段
func (w *World) ExpandCost(s *Store, dx, dy int) int {
	nw, nh := s.W+dx, s.H+dy
	return ExpandBase + ExpandPerTile*nw*nh
}

func (w *World) Expand(s *Store, dx, dy int) (bool, string) {
	if s.W+dx > MaxFloor || s.H+dy > MaxFloor {
		return false, "これ以上広げられない"
	}
	cost := w.ExpandCost(s, dx, dy)
	if w.Money < cost {
		return false, "お金が足りない"
	}
	// 広げると入口(手前の辺の真ん中)が動く。そこに台があれば断る
	ne := Pt{(s.W + dx) / 2, s.H + dy - 1}
	if m := s.MachineAt(ne.X, ne.Y); m != nil {
		return false, "新しい入口の場所に台がある(" + m.Def().Name + ")"
	}
	w.Money -= cost
	s.Resize(s.W+dx, s.H+dy)
	w.emit(Event{Kind: EvBuild, Store: s, Amount: -cost})
	return true, ""
}

func (w *World) NextLocation() int {
	if len(w.Stores) >= len(Locations) {
		return -1
	}
	return len(w.Stores)
}

func (w *World) OpenStore() (bool, string) {
	loc := w.NextLocation()
	if loc < 0 {
		return false, "もう出せる場所がない"
	}
	if w.Money < Locations[loc].Cost {
		return false, "お金が足りない"
	}
	w.Money -= Locations[loc].Cost
	s := NewStore(loc)
	w.Stores = append(w.Stores, s)
	w.Spawn = append(w.Spawn, 0)
	w.placeFree(s, GChange, 0, 2, true)
	w.Cur = len(w.Stores) - 1
	w.emit(Event{Kind: EvFanfare, Store: s})
	w.log("%s を開店!", Locations[loc].Name)
	return true, ""
}

func (w *World) Weekday() int { return (w.DayN - 1) % 7 } // 0=月

func (w *World) IsWeekend() bool { return w.Weekday() >= 5 }

var WeekdayName = []string{"月", "火", "水", "木", "金", "土", "日"}

// 1ティック(dt = ゲーム内の分)
func (w *World) Step(dt float64) {
	if w.Closed {
		return
	}
	w.Minute += dt
	for i, s := range w.Stores {
		w.spawn(i, s, dt)
		alive := s.Custs[:0]
		for _, c := range s.Custs {
			w.stepCustomer(s, c, dt)
			if c.State == SGone {
				w.finishCustomer(s, c)
				continue
			}
			alive = append(alive, c)
		}
		s.Custs = alive
		for _, m := range s.Machines {
			m.Anim += dt
		}
	}
	if w.Minute >= CloseMinute {
		// 全員帰るまで待つ
		left := 0
		for _, s := range w.Stores {
			for _, c := range s.Custs {
				if c.State != SLeave {
					w.leave(s, c)
				}
				left++
			}
		}
		if left == 0 || w.Minute >= CloseMinute+40 {
			for _, s := range w.Stores {
				for _, c := range s.Custs {
					w.finishCustomer(s, c)
				}
				s.Custs = nil
			}
			w.closeDay()
		}
	}
}

func (w *World) spawn(i int, s *Store, dt float64) {
	if w.Minute >= LastEntry || w.Minute < OpenMinute {
		return
	}
	L := Locations[s.Loc]
	hour := int(w.Minute/60) % 24
	games := s.GameCount()
	if games == 0 {
		return
	}
	base := SpawnBase * L.Traffic * (0.3 + s.Rep/3.5) * float64(games) / (1 + float64(games)/SpawnSat)
	// 種類ごとの来やすさ
	var wts [CustCount]float64
	sum := 0.0
	for t := 0; t < CustCount; t++ {
		v := Custs[t].Hours[hour] * L.Mix[t]
		if w.IsWeekend() {
			v *= Custs[t].Weekend
		}
		wts[t] = v
		sum += v
	}
	w.Spawn[i] += base * sum / 3 * dt
	for w.Spawn[i] >= 1 {
		w.Spawn[i]--
		r := rand.Float64() * sum
		t := 0
		for ; t < CustCount-1; t++ {
			r -= wts[t]
			if r <= 0 {
				break
			}
		}
		c := w.newCustomer(s, t)
		c.Timer = 0
		s.Custs = append(s.Custs, c)
		s.Day.Visitors++
		s.Day.ByType[t]++
	}
}

func (w *World) finishCustomer(s *Store, c *Customer) {
	w.release(s, c)
	sat := clampf(c.Sat, 0, 100)
	s.Rep += RepWeight * (sat/20 - s.Rep) * 0.5
	s.Rep = clampf(s.Rep, 0, 5)
	s.Day.Left++
	s.Day.SatSum += sat
	s.Day.SatByType[c.Type] += sat
	s.Day.LeftByType[c.Type]++
	s.Day.SpentByType[c.Type] += c.Spent
	if sat < 30 {
		s.Day.Angry++
		w.emit(Event{Kind: EvAngry, Store: s})
	}
	v := c.Voice
	if v == "" {
		if sat >= 60 {
			v = "fun"
		} else {
			v = "bored"
		}
	}
	s.Day.Voices[v]++
}

func (w *World) closeDay() {
	w.Closed = true
	r := &DayReport{Day: w.DayN}
	for _, s := range w.Stores {
		sr := StoreReport{Name: Locations[s.Loc].Name, Rep: s.Rep}
		for _, m := range s.Machines {
			s.Day.Upkeep += m.Def().Upkeep
			if m.Def().Kind == KindGame || m.Def().Kind == KindCrane {
				sr.Machines = append(sr.Machines, MachReport{
					Name: m.Title, Genre: m.Genre, Plays: m.PlaysDay, Rev: m.RevDay, Prize: m.PrizeDay,
					Util: m.Busy / float64(CloseMinute-OpenMinute),
				})
			}
		}
		s.Day.Rent = RentPerTile * s.Area()
		w.Money -= s.Day.Upkeep + s.Day.Rent
		sr.Revenue, sr.Vending, sr.PrizeCost = s.Day.Revenue, s.Day.Vending, s.Day.PrizeCost
		sr.Upkeep, sr.Rent = s.Day.Upkeep, s.Day.Rent
		sr.Visitors, sr.Angry = s.Day.Visitors, s.Day.Angry
		if s.Day.Left > 0 {
			sr.AvgSat = s.Day.SatSum / float64(s.Day.Left)
		}
		sort.Slice(sr.Machines, func(i, j int) bool { return sr.Machines[i].Rev > sr.Machines[j].Rev })
		for k, n := range s.Day.Voices {
			sr.Voices = append(sr.Voices, VoiceCount{k, n})
		}
		sort.Slice(sr.Voices, func(i, j int) bool {
			if sr.Voices[i].N != sr.Voices[j].N {
				return sr.Voices[i].N > sr.Voices[j].N
			}
			return sr.Voices[i].Key < sr.Voices[j].Key
		})
		r.Revenue += sr.Revenue + sr.Vending
		r.Costs += sr.PrizeCost + sr.Upkeep + sr.Rent
		r.Stores = append(r.Stores, sr)
	}
	r.Profit = r.Revenue - r.Costs
	// 新作入荷
	if w.DayN+1 >= w.NextRel {
		g := releasable[rand.IntN(len(releasable))]
		t := Title{Name: w.makeTitle(g), Appeal: 1.05 + 0.3*rand.Float64() + 0.01*float64(w.DayN+1), Day: w.DayN + 1}
		if t.Name == w.Titles[g].Name {
			t.Name += " 2"
		}
		w.Titles[g] = t
		w.NextRel = w.DayN + 1 + ReleaseEvery - 1 + rand.IntN(3)
		w.log("新作入荷: 『%s』(%s)", t.Name, Machines[g].Name)
		w.emit(Event{Kind: EvFanfare})
		r.Releases = append(r.Releases, fmt.Sprintf("『%s』(%s)", t.Name, Machines[g].Name))
	}
	r.Money = w.Money
	w.Report = r
	w.History = append(w.History, *r)
	w.emit(Event{Kind: EvChime})
}

// 日報を閉じて次の日へ
func (w *World) NextDay() {
	if !w.Closed {
		return
	}
	w.Closed = false
	w.DayN++
	w.Minute = OpenMinute
	for _, s := range w.Stores {
		s.Day = DayStats{Voices: map[string]int{}}
		for x := range s.Traffic {
			for y := range s.Traffic[x] {
				s.Traffic[x][y] *= 0.5
			}
		}
		for _, m := range s.Machines {
			m.PlaysDay, m.RevDay, m.PrizeDay, m.WinsDay, m.Busy = 0, 0, 0, 0, 0
			for i := range m.Users {
				m.Users[i] = -1
			}
			m.Queue = nil
		}
	}
	w.Report = nil
}

var releasable = []Genre{GFighter, GShooter, GPuzzle, GRhythm, GPinball, GCrane, GRacing, GDance, GMedal, GHockey, GPhoto, GBigCrane}

func (w *World) TimeString() string {
	m := int(w.Minute)
	if m >= CloseMinute {
		return "閉店"
	}
	return fmt.Sprintf("%02d:%02d", m/60, m%60)
}

func (w *World) CustCount() int {
	n := 0
	for _, s := range w.Stores {
		n += len(s.Custs)
	}
	return n
}
