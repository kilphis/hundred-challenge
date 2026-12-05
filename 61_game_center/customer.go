package main

import (
	"math"
	"math/rand/v2"
)

type CState int

const (
	SWalk  CState = iota // 目的地へ歩く
	SQueue               // 並ぶ
	SPlay                // 遊ぶ・使う
	SThink               // その場で次を考える
	SLeave               // 帰る
	SGone
)

type Customer struct {
	ID      int
	Type    int
	X, Y    float64 // マス単位(中心 = 整数 + 0.5)
	Path    []Pt
	State   CState
	Money   int
	Spent   int
	Sat     float64
	Stamina float64
	Thirst  float64
	Target  int // 目指す台の ID
	Spot    int // 立つ正面の番号
	Timer   float64
	Wait    float64
	Played  map[int]int
	Losses  int
	Wins    int
	Bubble  int
	BubbleT float64
	Face    int // 0=左下 1=右下 2=左上 3=右上
	Step    float64
	Voice   string
	Thought string
}

func (c *Customer) Def() *CustDef { return &Custs[c.Type] }

func (c *Customer) Tile() Pt { return Pt{int(math.Floor(c.X)), int(math.Floor(c.Y))} }

func (c *Customer) say(b int) { c.Bubble, c.BubbleT = b, 1.2 }

func (c *Customer) addVoice(v string) {
	if c.Voice == "" || v == "nowin" || v == "expensive" || v == "wait" {
		c.Voice = v
	}
}

// 吹き出し
const (
	BHeart = iota
	BAngry
	BMoney
	BNote
	BSweat
	BSparkle
	BZzz
	BQuestion
)

func (w *World) newCustomer(s *Store, typ int) *Customer {
	d := &Custs[typ]
	w.nextCust++
	out := s.Outside()
	c := &Customer{
		ID: w.nextCust, Type: typ,
		X: float64(out.X) + 0.5, Y: float64(out.Y) + 0.5,
		Money:   d.Budget[0] + rand.IntN(d.Budget[1]-d.Budget[0]+1),
		Sat:     60,
		Stamina: d.Stamina * (0.7 + 0.6*rand.Float64()),
		Thirst:  rand.Float64() * 40,
		Played:  map[int]int{},
		State:   SThink,
		Target:  -1,
	}
	c.Money = c.Money / 100 * 100
	return c
}

// 台の魅力(客ごと)
func (w *World) utility(s *Store, c *Customer, m *Machine) float64 {
	d := m.Def()
	cd := c.Def()
	if d.Kind != KindGame && d.Kind != KindCrane {
		return 0
	}
	if m.Price > c.Money {
		return 0
	}
	u := cd.Pref[m.Genre] * m.Popularity(w.DayN) * d.Fun
	if m.IsNew(w.DayN) {
		u *= 1 + 0.25*cd.Novelty
	}
	if d.RefPrice > 0 {
		u *= math.Pow(float64(d.RefPrice)/float64(m.Price), cd.Sens)
	}
	if d.Kind == KindCrane {
		u *= Prizes[m.Prize].Attract * (0.55 + 2.2*m.Rate)
	}
	t := c.Tile()
	dist := float64(absi(m.X-t.X) + absi(m.Y-t.Y))
	u /= 1 + dist/14
	busy := 0
	for _, id := range m.Users {
		if id >= 0 {
			busy++
		}
	}
	if busy == len(m.Users) {
		u /= 1.4 + 0.8*float64(len(m.Queue))
	}
	if n := c.Played[m.ID]; n > 0 && d.Kind != KindCrane && m.Genre != GMedal {
		u *= math.Pow(0.55, float64(n))
	}
	return u
}

// 次に何をするか決める
func (w *World) decide(s *Store, c *Customer) {
	minPrice := math.MaxInt
	for _, m := range s.Machines {
		if k := m.Def().Kind; (k == KindGame || k == KindCrane) && m.Price < minPrice {
			minPrice = m.Price
		}
	}
	if c.Money < minPrice || c.Money <= 0 {
		c.addVoice("broke")
		w.leave(s, c)
		return
	}
	if c.Stamina <= 0 {
		w.leave(s, c)
		return
	}
	if c.Sat < 18 {
		c.say(BAngry)
		w.leave(s, c)
		return
	}
	if w.Minute >= CloseMinute-10 {
		w.leave(s, c)
		return
	}
	// 疲れたらベンチ、のどが渇いたら自販機
	if c.Stamina < 30 {
		if m := w.nearestFree(s, c, GBench); m != nil && rand.Float64() < 0.7 {
			w.goTo(s, c, m)
			return
		}
		c.addVoice("tired")
	}
	if c.Thirst > 70 && rand.Float64() < 0.6 {
		if m := w.nearestFree(s, c, GVending); m != nil {
			w.goTo(s, c, m)
			return
		}
	}
	type cand struct {
		m *Machine
		u float64
	}
	var cs []cand
	sum := 0.0
	for _, m := range s.Machines {
		u := w.utility(s, c, m)
		if u <= 0.05 {
			continue
		}
		u = u * u
		cs = append(cs, cand{m, u})
		sum += u
	}
	if len(cs) == 0 || sum < 0.02 {
		w.noteWanted(s, c)
		c.addVoice("bored")
		c.say(BQuestion)
		w.leave(s, c)
		return
	}
	r := rand.Float64() * sum
	for _, k := range cs {
		r -= k.u
		if r <= 0 {
			w.goTo(s, c, k.m)
			return
		}
	}
	w.goTo(s, c, cs[len(cs)-1].m)
}

func (w *World) nearestFree(s *Store, c *Customer, g Genre) *Machine {
	var best *Machine
	bd := 1 << 30
	t := c.Tile()
	for _, m := range s.Machines {
		if m.Genre != g {
			continue
		}
		free := false
		for _, u := range m.Users {
			if u < 0 {
				free = true
			}
		}
		if !free {
			continue
		}
		d := absi(m.X-t.X) + absi(m.Y-t.Y)
		if d < bd {
			bd, best = d, m
		}
	}
	return best
}

// 台へ向かう。空いている正面があればそこへ、無ければ列の場所へ
func (w *World) goTo(s *Store, c *Customer, m *Machine) {
	c.Target = m.ID
	c.Spot = -1
	spots := m.Spots()
	for i, u := range m.Users {
		if u < 0 {
			c.Spot = i
			m.Users[i] = c.ID // 予約
			break
		}
	}
	var dest Pt
	if c.Spot >= 0 {
		dest = spots[c.Spot]
	} else {
		dest = w.queueTile(s, m)
		m.Queue = append(m.Queue, c.ID)
	}
	p := s.Path(c.Tile(), dest)
	if p == nil {
		w.release(s, c)
		c.State = SThink
		c.Timer = 1
		return
	}
	c.Path = p
	c.State = SWalk
	c.Wait = 0
}

// 台の前で並ぶマス(正面の外側の通れるマス)
func (w *World) queueTile(s *Store, m *Machine) Pt {
	spots := m.Spots()
	isSpot := map[Pt]bool{}
	for _, p := range spots {
		isSpot[p] = true
	}
	for r := 1; r <= 3; r++ {
		for _, sp := range spots {
			for _, d := range dirs4 {
				p := Pt{sp.X + d.X*r, sp.Y + d.Y*r}
				if s.In(p.X, p.Y) && s.Walkable(p.X, p.Y) && !isSpot[p] {
					return p
				}
			}
		}
	}
	return spots[0]
}

// 予約・列から外す
func (w *World) release(s *Store, c *Customer) {
	if c.Target < 0 {
		return
	}
	if m := s.ByID(c.Target); m != nil {
		for i, u := range m.Users {
			if u == c.ID {
				m.Users[i] = -1
			}
		}
		for i, q := range m.Queue {
			if q == c.ID {
				m.Queue = append(m.Queue[:i], m.Queue[i+1:]...)
				break
			}
		}
	}
	c.Target = -1
	c.Spot = -1
}

func (w *World) leave(s *Store, c *Customer) {
	w.release(s, c)
	c.State = SLeave
	c.Path = s.Path(c.Tile(), s.Outside())
	if c.Path == nil {
		c.State = SGone
	}
}

// 1ティック進める(dt = ゲーム内の分)
func (w *World) stepCustomer(s *Store, c *Customer, dt float64) {
	if c.BubbleT > 0 {
		c.BubbleT -= dt * 0.25
	}
	c.Thirst += dt * 0.6
	if t := c.Tile(); s.In(t.X, t.Y) {
		s.Traffic[t.X][t.Y] += float32(dt)
	}
	if c.State != SPlay {
		c.Stamina -= dt * 0.4
	}
	switch c.State {
	case SThink:
		c.Timer -= dt
		if c.Timer <= 0 {
			w.decide(s, c)
		}
	case SWalk, SLeave:
		w.walk(s, c, dt)
	case SQueue:
		c.Wait += dt
		c.Sat -= dt * 0.35
		m := s.ByID(c.Target)
		if m == nil {
			c.State, c.Timer = SThink, 0.5
			return
		}
		if c.Wait > 4 && c.Wait-dt <= 4 {
			c.say(BSweat)
		}
		// 空いたら列の先頭から入る
		if len(m.Queue) > 0 && m.Queue[0] == c.ID {
			for i, u := range m.Users {
				if u < 0 {
					m.Users[i] = c.ID
					m.Queue = m.Queue[1:]
					c.Spot = i
					c.Path = s.Path(c.Tile(), m.Spots()[i])
					c.State = SWalk
					return
				}
			}
		}
		if c.Wait > c.Def().Patience {
			if m := s.ByID(c.Target); m != nil {
				s.Day.Wanted[m.Genre] += 1
			}
			c.addVoice("wait")
			c.Sat -= 6
			c.say(BAngry)
			w.release(s, c)
			c.State, c.Timer = SThink, 0.5
		}
	case SPlay:
		w.play(s, c, dt)
	}
}

func (w *World) walk(s *Store, c *Customer, dt float64) {
	move := dt * WalkTiles
	for move > 0 && len(c.Path) > 0 {
		n := c.Path[0]
		tx, ty := float64(n.X)+0.5, float64(n.Y)+0.5
		dx, dy := tx-c.X, ty-c.Y
		d := math.Hypot(dx, dy)
		if d > 0.001 {
			switch {
			case math.Abs(dx) >= math.Abs(dy) && dx > 0:
				c.Face = 1
			case math.Abs(dx) >= math.Abs(dy):
				c.Face = 2
			case dy > 0:
				c.Face = 0
			default:
				c.Face = 3
			}
		}
		if d <= move {
			c.X, c.Y = tx, ty
			move -= d
			c.Path = c.Path[1:]
		} else {
			c.X += dx / d * move
			c.Y += dy / d * move
			move = 0
		}
		c.Step += dt
	}
	if len(c.Path) > 0 {
		return
	}
	// 着いた
	if c.State == SLeave {
		c.State = SGone
		return
	}
	m := s.ByID(c.Target)
	if m == nil {
		c.State, c.Timer = SThink, 0.5
		return
	}
	if c.Spot < 0 {
		c.State = SQueue
		return
	}
	w.startPlay(s, c, m)
}

func (w *World) startPlay(s *Store, c *Customer, m *Machine) {
	d := m.Def()
	// 台の方を向く
	if m.Flip {
		c.Face = 2
	} else {
		c.Face = 3
	}
	c.State = SPlay
	c.Timer = d.PlayMin * (0.8 + 0.4*rand.Float64())
	switch d.Kind {
	case KindGame, KindCrane:
		if m.Price > c.Money {
			w.release(s, c)
			c.State, c.Timer = SThink, 0.3
			return
		}
		c.Money -= m.Price
		c.Spent += m.Price
		m.PlaysDay++
		m.PlaysAll++
		m.RevDay += m.Price
		m.RevAll += m.Price
		s.Day.Revenue += m.Price
		w.Money += m.Price
		w.emit(Event{Kind: EvCoin, Store: s, X: m.X, Y: m.Y, Amount: m.Price})
		c.Played[m.ID]++
		// 両替機が遠い
		if d := s.nearest(GChange, m.X, m.Y); d > ChangeRadius {
			c.Sat -= 3
			if rand.Float64() < 0.3 {
				c.addVoice("change")
			}
		}
	case KindService:
		if m.Genre == GVending {
			if c.Money >= VendingPrice {
				c.Money -= VendingPrice
				s.Day.Vending += VendingMargin
				w.Money += VendingMargin
				c.Thirst = 0
				c.Sat += 4
				w.emit(Event{Kind: EvCoin, Store: s, X: m.X, Y: m.Y, Amount: VendingMargin})
			}
		}
	case KindBench:
		c.say(BZzz)
	}
}

func (w *World) play(s *Store, c *Customer, dt float64) {
	m := s.ByID(c.Target)
	if m == nil {
		c.State, c.Timer = SThink, 0.3
		return
	}
	d := m.Def()
	c.Timer -= dt
	m.Busy += dt / float64(len(m.Users))
	if d.Kind == KindBench {
		c.Stamina += dt * BenchStamina / d.PlayMin
	}
	if c.Timer > 0 {
		return
	}
	cd := c.Def()
	switch d.Kind {
	case KindGame:
		value := 1.0
		if d.RefPrice > 0 {
			value = math.Pow(float64(d.RefPrice)/float64(m.Price), cd.Sens)
		}
		fun := cd.Pref[m.Genre] * m.Popularity(w.DayN) * d.Fun
		delta := 14*(fun*math.Min(value, 1.6)-0.55) + 1.5*s.decorAt(m.X, m.Y)
		c.Sat += delta
		switch {
		case value < 0.6:
			c.addVoice("expensive")
			c.say(BAngry)
		case m.IsNew(w.DayN) && delta > 6:
			c.addVoice("new")
			c.say(BSparkle)
		case delta > 5:
			c.say([]int{BHeart, BNote}[rand.IntN(2)])
		}
	case KindCrane:
		p := Prizes[m.Prize]
		if rand.Float64() < m.Rate {
			c.Wins++
			c.Losses = 0
			c.Sat += 22 * p.Attract
			c.addVoice("win")
			c.say(BSparkle)
			m.WinsDay++
			m.PrizeDay += p.Cost
			s.Day.PrizeCost += p.Cost
			w.Money -= p.Cost
			w.emit(Event{Kind: EvWin, Store: s, X: m.X, Y: m.Y, Amount: p.Cost, Prize: m.Prize})
		} else {
			c.Losses++
			c.Sat -= 1.5 * float64(c.Losses)
			if c.Losses >= 5 {
				c.addVoice("nowin")
			}
			w.emit(Event{Kind: EvLose, Store: s, X: m.X, Y: m.Y})
			// もう1回
			chance := 0.62 - 0.07*float64(c.Losses)
			if c.Money >= m.Price && rand.Float64() < chance && c.Sat > 25 {
				c.Timer = 0
				w.startPlay(s, c, m)
				return
			}
		}
	}
	c.Stamina -= d.PlayMin * 0.6
	w.release(s, c)
	c.State = SThink
	c.Timer = 0.3 + rand.Float64()*0.8
}

// 遊びたかったジャンルを記録(置いていない・高すぎ・飽きた)
func (w *World) noteWanted(s *Store, c *Customer) {
	played := map[Genre]bool{}
	for id := range c.Played {
		if m := s.ByID(id); m != nil {
			played[m.Genre] = true
		}
	}
	best, bv := Genre(-1), 0.0
	for g := Genre(0); g < GChange; g++ {
		v := c.Def().Pref[g]
		if v > bv && !played[g] {
			best, bv = g, v
		}
	}
	if best >= 0 {
		s.Day.Wanted[best] += 1
	}
}
