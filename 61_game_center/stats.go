package main

import (
	"fmt"
	"image/color"
	"sort"

	"github.com/hajimehoshi/ebiten/v2"
)

// 客層の分析(I キー): 今日来た客の種類・満足・使ったお金と、遊びたかったジャンル
func (g *Game) drawStats(dst *ebiten.Image) {
	s := g.W.Store()
	d := &s.Day
	bx, by, bw, bh := 8.0, float64(TopH+20), 300.0, 232.0
	fillRect(dst, bx, by, bw, bh, color.RGBA{14, 10, 32, 238})
	strokeRect(dst, bx, by, bw, bh, colCyan)
	x, y := bx+8, by+6
	g.text(dst, Locations[s.Loc].Name+" の客層(今日)", x, y, colGold, true)
	y += 16
	g.text(dst, "種類", x, y, colDim, false)
	g.text(dst, "来た", x+76, y, colDim, false)
	g.text(dst, "満足", x+150, y, colDim, false)
	g.text(dst, "1人の額", x+216, y, colDim, false)
	y += 14
	maxN := 1
	for t := 0; t < CustCount; t++ {
		if d.ByType[t] > maxN {
			maxN = d.ByType[t]
		}
	}
	for t := 0; t < CustCount; t++ {
		cd := &Custs[t]
		if img := A.Cust[t].Frame(0); img != nil {
			op := &ebiten.DrawImageOptions{}
			op.GeoM.Scale(0.5, 0.5)
			op.GeoM.Translate(x, y-1)
			dst.DrawImage(img, op)
		}
		name := cd.Name
		if t == CSchoolgirl {
			name = "学生(女)"
		} else if t == CStudent {
			name = "学生(男)"
		}
		g.text(dst, name, x+10, y, colText, false)
		bar(dst, x+76, y+4, 50, float64(d.ByType[t])/float64(maxN), colCyan)
		g.text(dst, fmt.Sprint(d.ByType[t]), x+128, y, colText, false)
		if n := d.LeftByType[t]; n > 0 {
			sat := d.SatByType[t] / float64(n)
			c := colGreen
			if sat < 45 {
				c = colRed
			} else if sat < 60 {
				c = colGold
			}
			bar(dst, x+150, y+4, 40, sat/100, c)
			g.text(dst, fmt.Sprintf("%.0f", sat), x+193, y, c, false)
			g.text(dst, yen(d.SpentByType[t]/n), x+216, y, colText, false)
		} else {
			g.text(dst, "-", x+150, y, colDim, false)
		}
		y += 14
	}
	y += 6
	g.text(dst, "遊びたかったのに無かった・埋まっていた", x, y, colCyan, true)
	y += 15
	type kv struct {
		g Genre
		v float64
	}
	var ws []kv
	sum := 0.0
	for gen := Genre(0); gen < GChange; gen++ {
		if d.Wanted[gen] > 0 {
			ws = append(ws, kv{gen, d.Wanted[gen]})
			sum += d.Wanted[gen]
		}
	}
	sort.Slice(ws, func(i, j int) bool { return ws[i].v > ws[j].v })
	if len(ws) == 0 {
		g.text(dst, "(まだない)", x+4, y, colDim, false)
	}
	for i, k := range ws {
		if i >= 5 {
			break
		}
		g.thumb(dst, k.g, x, y-3, 14, 15, false)
		g.text(dst, Machines[k.g].Name, x+18, y, colText, false)
		bar(dst, x+130, y+4, 100, k.v/sum, colPink)
		g.text(dst, fmt.Sprintf("%.0f人", k.v), x+236, y, colText, false)
		y += 14
	}
}
