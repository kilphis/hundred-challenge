package main

import (
	"fmt"
	"math"
	"strings"
)

// 釣り合いを見るための、素朴な自動プレイヤー(--sim と デモ用)。
// 遊ぶ人の判断の手本ではなく、数値を決めるための物差し。

// 置ける最初の場所(奥から)
func (s *Store) FindSpot(g Genre) (int, int, bool, bool) {
	for sum := 0; sum < s.W+s.H; sum++ {
		for x := 0; x <= sum; x++ {
			y := sum - x
			for _, f := range []bool{false, true} {
				if ok, _ := s.CanPlace(g, x, y, f, 0); ok {
					return x, y, f, true
				}
			}
		}
	}
	return 0, 0, false, false
}

func (w *World) AutoPlay() []string {
	var acts []string
	for _, s := range w.Stores {
		L := Locations[s.Loc]
		// 両替機が無ければ置く
		if s.nearest(GChange, s.W/2, s.H/2) > ChangeRadius+2 {
			if x, y, f, ok := s.FindSpot(GChange); ok {
				if ok2, _ := w.Buy(s, GChange, x, y, f); ok2 {
					acts = append(acts, "両替機")
				}
			}
		}
		// 飽きた台を入れ替え
		for _, m := range append([]*Machine{}, s.Machines...) {
			if m.Def().HalfLife > 0 && m.Popularity(w.DayN) < 0.5 && w.Money > w.PriceOf(m.Genre)*2 {
				g, x, y, f := m.Genre, m.X, m.Y, m.Flip
				w.Sell(s, m)
				if ok, _ := w.Buy(s, g, x, y, f); ok {
					acts = append(acts, "入替:"+Machines[g].Name)
				}
			}
		}
		// 期待値の高いジャンルを買う
		for tries := 0; tries < 3; tries++ {
			best, bv := Genre(-1), 0.0
			for g := Genre(0); g < GChange; g++ {
				if !w.Unlocked(g) {
					continue
				}
				d := &Machines[g]
				v := 0.0
				for t := 0; t < CustCount; t++ {
					v += L.Mix[t] * Custs[t].Pref[g]
				}
				v *= d.Fun * float64(d.Price) / d.PlayMin / float64(w.PriceOf(g)) * 1000
				v /= 1 + 0.5*float64(countGenre(s, g))
				if v > bv {
					best, bv = g, v
				}
			}
			if best < 0 || w.Money < w.PriceOf(best)+150_000 {
				break
			}
			x, y, f, ok := s.FindSpot(best)
			if !ok {
				break
			}
			if ok2, _ := w.Buy(s, best, x, y, f); ok2 {
				acts = append(acts, Machines[best].Name)
			}
		}
		// 混んできたら広げる
		used := 0
		for _, m := range s.Machines {
			a, b := m.Size()
			used += a*b + len(m.Spots())
		}
		if float64(used) > 0.55*float64(s.Area()) && w.Money > w.ExpandCost(s, 1, 0)+300_000 {
			if s.W <= s.H {
				w.Expand(s, 1, 0)
			} else {
				w.Expand(s, 0, 1)
			}
			acts = append(acts, "拡張")
		}
		// 植物とベンチを少し
		if countGenre(s, GPlant) < s.Area()/30 && w.Money > 100_000 {
			if x, y, f, ok := s.FindSpot(GPlant); ok {
				w.Buy(s, GPlant, x, y, f)
			}
		}
		if countGenre(s, GVending) == 0 && w.Money > 200_000 {
			if x, y, f, ok := s.FindSpot(GVending); ok {
				w.Buy(s, GVending, x, y, f)
			}
		}
	}
	if loc := w.NextLocation(); loc >= 0 && w.Money > Locations[loc].Cost+600_000 {
		if ok, _ := w.OpenStore(); ok {
			acts = append(acts, "出店:"+Locations[loc].Name)
		}
	}
	return acts
}

func countGenre(s *Store, g Genre) int {
	n := 0
	for _, m := range s.Machines {
		if m.Genre == g {
			n++
		}
	}
	return n
}

// 画面なしで days 日回して、日ごとの数字を返す
func RunSim(days int, auto bool) string {
	w := NewWorld()
	var b strings.Builder
	fmt.Fprintf(&b, "日  曜  所持金      売上     経費     利益   来客 怒  満足  ★    台 店  動き\n")
	for d := 0; d < days; d++ {
		if auto {
			w.AutoPlay()
		}
		acts := []string{}
		for !w.Closed {
			w.Step(0.25)
			w.TakeEvents()
		}
		r := w.Report
		vis, angry, sat, games := 0, 0, 0.0, 0
		rep := 0.0
		for i, sr := range r.Stores {
			vis += sr.Visitors
			angry += sr.Angry
			sat += sr.AvgSat
			rep = math.Max(rep, sr.Rep)
			games += w.Stores[i].GameCount()
		}
		sat /= float64(len(r.Stores))
		fmt.Fprintf(&b, "%3d %s %10d %8d %8d %8d %5d %3d %5.1f %4.2f %3d %d  %s\n",
			r.Day, WeekdayName[w.Weekday()], r.Money, r.Revenue, r.Costs, r.Profit, vis, angry, sat, rep, games, len(w.Stores), strings.Join(acts, ","))
		if d == days-1 {
			for _, sr := range r.Stores {
				fmt.Fprintf(&b, "\n[%s] 客の声: ", sr.Name)
				for _, v := range sr.Voices {
					fmt.Fprintf(&b, "%s×%d ", Voices[v.Key], v.N)
				}
				fmt.Fprintf(&b, "\n")
				for _, m := range sr.Machines {
					fmt.Fprintf(&b, "  %-12s %-20s %4d回 %7d円 景品%6d 稼働%3.0f%%\n", Machines[m.Genre].Name, m.Name, m.Plays, m.Rev, m.Prize, m.Util*100)
				}
			}
		}
		w.NextDay()
	}
	return b.String()
}
