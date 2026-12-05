package main

import (
	"fmt"
	"image/color"
	"math"

	"github.com/hajimehoshi/ebiten/v2"
)

var priceSteps = []int{50, 100, 150, 200, 300, 400, 500}

func stepPrice(p, dir int) int {
	i := 0
	for k, v := range priceSteps {
		if v <= p {
			i = k
		}
	}
	return priceSteps[clampi(i+dir, 0, len(priceSteps)-1)]
}

const panelX = ScreenW - PanelW - 4
const panelY = TopH + 4

func (g *Game) layoutMachinePanel() {
	m := g.sel
	d := m.Def()
	x := float64(panelX)
	y := float64(panelY) + 62
	if d.Kind == KindGame || d.Kind == KindCrane {
		g.btn(Button{X: x + 80, Y: y, W: 18, H: 15, Label: "-", Icon: -1, Thumb: -1, Tip: "料金を下げる", On: func() { m.Price = stepPrice(m.Price, -1); Snd.Play("click", 0.5, 2) }})
		g.btn(Button{X: x + 160, Y: y, W: 18, H: 15, Label: "+", Icon: -1, Thumb: -1, Tip: "料金を上げる", On: func() { m.Price = stepPrice(m.Price, 1); Snd.Play("click", 0.5, 2) }})
		y += 18
	}
	if d.Kind == KindCrane {
		g.btn(Button{X: x + 52, Y: y, W: 18, H: 15, Label: "<", Icon: -1, Thumb: -1, Tip: "景品を変える", On: func() { m.Prize = g.nextPrize(m, -1); Snd.Play("click", 0.5, 2) }})
		g.btn(Button{X: x + 160, Y: y, W: 18, H: 15, Label: ">", Icon: -1, Thumb: -1, Tip: "景品を変える", On: func() { m.Prize = g.nextPrize(m, 1); Snd.Play("click", 0.5, 2) }})
		y += 18
		g.btn(Button{X: x + 80, Y: y, W: 18, H: 15, Label: "-", Icon: -1, Thumb: -1, Tip: "取りにくくする", On: func() { m.Rate = clampf(m.Rate-0.02, CraneRateMin, CraneRateMax); Snd.Play("click", 0.5, 2) }})
		g.btn(Button{X: x + 160, Y: y, W: 18, H: 15, Label: "+", Icon: -1, Thumb: -1, Tip: "取りやすくする", On: func() { m.Rate = clampf(m.Rate+0.02, CraneRateMin, CraneRateMax); Snd.Play("click", 0.5, 2) }})
	}
	by := float64(panelY + 236)
	g.btn(Button{X: x + 6, Y: by, W: 52, H: 18, Icon: 11, Label: "反転", Thumb: -1, Tip: "正面の向きを変える (Q)", On: func() { g.flipSelected() }})
	g.btn(Button{X: x + 61, Y: by, W: 52, H: 18, Icon: 8, Label: "移動", Thumb: -1, Tip: "別の場所に置き直す(タダ) (E)", On: func() { g.startMove() }})
	back := int(float64(m.Cost) * SellRatio)
	g.btn(Button{X: x + 116, Y: by, W: 68, H: 18, Icon: 10, Label: man(back), Thumb: -1, Tip: fmt.Sprintf("売る(%s 戻る) Delete", yen(back)), On: func() { g.sellSelected() }})
}

func (g *Game) nextPrize(m *Machine, dir int) int {
	n := len(Prizes)
	p := m.Prize
	for i := 0; i < n; i++ {
		p = (p + dir + n) % n
		if !Prizes[p].Big || m.Genre == GBigCrane {
			return p
		}
	}
	return m.Prize
}

func (g *Game) panelFrame(dst *ebiten.Image, h float64) (float64, float64) {
	x, y := float64(panelX), float64(panelY)
	fillRect(dst, x, y, PanelW, h, colPanel)
	strokeRect(dst, x, y, PanelW, h, colEdge)
	fillRect(dst, x+1, y+1, PanelW-2, 2, colPink)
	return x, y
}

func bar(dst *ebiten.Image, x, y, w, v float64, c color.RGBA) {
	fillRect(dst, x, y, w, 5, color.RGBA{50, 40, 80, 255})
	fillRect(dst, x, y, w*clampf(v, 0, 1), 5, c)
}

func (g *Game) drawMachinePanel(dst *ebiten.Image) {
	m := g.sel
	d := m.Def()
	w := g.W
	x, y := g.panelFrame(dst, 260)
	tx := x + 8
	ty := y + 6
	if d.HalfLife > 0 {
		g.text(dst, "『"+m.Title+"』", tx, ty, colGold, true)
	} else {
		g.text(dst, d.Name, tx, ty, colGold, true)
	}
	ty += 15
	g.text(dst, d.Name, tx, ty, colDim, false)
	if d.HalfLife > 0 {
		age := w.DayN - m.Bought
		s := fmt.Sprintf("置いて%d日", age)
		if age == 0 {
			s = "今日置いた"
		}
		g.text(dst, s, x+PanelW-8-textW(s), ty, colDim, false)
		ty += 16
		pop := m.Popularity(w.DayN)
		g.text(dst, "人気", tx, ty-2, colText, false)
		c := colGreen
		if pop < 0.6 {
			c = colRed
		} else if pop < 0.85 {
			c = colGold
		}
		bar(dst, tx+30, ty+3, 110, pop/1.4, c)
		g.text(dst, fmt.Sprintf("%.0f%%", pop*100), tx+146, ty-2, c, false)
		ty += 12
		g.text(dst, fmt.Sprintf("飽きて半分になるまで %.0f日", d.HalfLife), tx, ty, colDim, false)
	} else {
		ty += 16
	}
	ty = float64(panelY) + 62
	if d.Kind == KindGame || d.Kind == KindCrane {
		g.text(dst, "料金", tx, ty+1, colText, false)
		p := yen(m.Price)
		g.text(dst, p, x+129-textW(p)/2, ty+1, colGold, true)
		ty += 18
	}
	if d.Kind == KindCrane {
		pz := Prizes[m.Prize]
		g.text(dst, "景品", tx, ty+1, colText, false)
		if img := A.Prize.Frame(m.Prize); img != nil {
			op := &ebiten.DrawImageOptions{}
			op.GeoM.Translate(x+74, ty+1)
			dst.DrawImage(img, op)
		}
		pn := []rune(pz.Name)
		if len(pn) > 5 {
			pn = append(pn[:5], '…')
		}
		g.text(dst, string(pn), x+88, ty+1, colText, false)
		ty += 18
		g.text(dst, "取れる", tx, ty+1, colText, false)
		r := fmt.Sprintf("%.0f%%", m.Rate*100)
		g.text(dst, r, x+129-textW(r)/2, ty+1, colGold, true)
		ty += 16
		g.text(dst, fmt.Sprintf("原価 %s / 1回あたり %s", yen(pz.Cost), yen(int(float64(pz.Cost)*m.Rate))), tx, ty, colDim, false)
		ty += 14
	}
	ty += 4
	fillRect(dst, tx, ty, PanelW-16, 1, colEdge)
	ty += 5
	switch d.Kind {
	case KindGame, KindCrane:
		g.text(dst, fmt.Sprintf("今日 %d回  %s", m.PlaysDay, yen(m.RevDay)), tx, ty, colGreen, false)
		ty += 14
		if d.Kind == KindCrane {
			g.text(dst, fmt.Sprintf("取られた %d個  -%s", m.WinsDay, yen(m.PrizeDay)), tx, ty, colRed, false)
			ty += 14
		}
		span := math.Max(1, w.Minute-OpenMinute)
		g.text(dst, "稼働", tx, ty, colText, false)
		bar(dst, tx+30, ty+5, 110, m.Busy/span, colCyan)
		g.text(dst, fmt.Sprintf("%.0f%%", 100*m.Busy/span), tx+146, ty, colCyan, false)
		ty += 14
		g.text(dst, fmt.Sprintf("累計 %d回  %s", m.PlaysAll, yen(m.RevAll)), tx, ty, colDim, false)
		ty += 14
		g.text(dst, fmt.Sprintf("並び %d人   保守 %s/日", len(m.Queue), yen(d.Upkeep)), tx, ty, colDim, false)
		ty += 14
		g.text(dst, "好き: "+fans(m.Genre), tx, ty, colDim, false)
		if d := g.W.Store().nearest(GChange, m.X, m.Y); d > ChangeRadius {
			ty += 14
			g.text(dst, "! 両替機が遠い", tx, ty, colRed, true)
		}
	default:
		g.text(dst, oneLine(g.machineTip(m.Genre), 1), tx, ty, colDim, false)
	}
}

func oneLine(s string, idx int) string {
	l := 0
	start := 0
	for i, c := range s {
		if c == '\n' {
			if l == idx {
				return s[start:i]
			}
			l++
			start = i + 1
		}
	}
	return s[start:]
}

func (g *Game) drawCustPanel(dst *ebiten.Image) {
	c := g.selCust
	d := c.Def()
	x, y := g.panelFrame(dst, 120)
	tx, ty := x+8, y+6
	g.text(dst, d.Name, tx, ty, colGold, true)
	if img := A.Cust[c.Type].Frame(0); img != nil {
		op := &ebiten.DrawImageOptions{}
		op.GeoM.Scale(2, 2)
		op.GeoM.Translate(x+PanelW-44, y+8)
		dst.DrawImage(img, op)
	}
	ty += 16
	g.text(dst, fmt.Sprintf("財布 %s(使った %s)", yen(c.Money), yen(c.Spent)), tx, ty, colText, false)
	ty += 15
	g.text(dst, "満足", tx, ty, colText, false)
	sc := colGreen
	if c.Sat < 40 {
		sc = colRed
	}
	bar(dst, tx+30, ty+5, 100, c.Sat/100, sc)
	ty += 14
	g.text(dst, "体力", tx, ty, colText, false)
	bar(dst, tx+30, ty+5, 100, c.Stamina/d.Stamina, colCyan)
	ty += 16
	st := map[CState]string{SWalk: "歩いている", SQueue: "並んでいる", SPlay: "遊んでいる", SThink: "考え中", SLeave: "帰るところ"}[c.State]
	if m := g.W.Store().ByID(c.Target); m != nil && c.State != SLeave {
		st += ": " + m.Def().Name
	}
	g.text(dst, st, tx, ty, colDim, false)
	ty += 14
	if c.Voice != "" {
		g.text(dst, "「"+Voices[c.Voice]+"」", tx, ty, colPink, false)
	}
}

// ---- 日報 ----
func (g *Game) layoutReport() {
	r := g.W.Report
	bx, by := 70.0, 30.0
	g.btn(Button{X: bx + 500 - 120, Y: by + 300 - 26, W: 110, H: 20, Label: "次の日へ", Icon: -1, Thumb: -1, Hot: true, On: func() {
		g.W.NextDay()
		Snd.Play("click", 0.6, 2)
	}})
	if len(r.Stores) > 1 {
		for i := range r.Stores {
			i := i
			g.btn(Button{X: bx + 10 + float64(i)*86, Y: by + 300 - 26, W: 82, H: 20, Label: r.Stores[i].Name, Icon: -1, Thumb: -1, Active: g.reportTab == i, On: func() { g.reportTab = i }})
		}
	}
}

func (g *Game) drawReport(dst *ebiten.Image) {
	r := g.W.Report
	fillRect(dst, 0, 0, ScreenW, ScreenH, color.RGBA{0, 0, 0, 140})
	bx, by, bw, bh := 70.0, 30.0, 500.0, 300.0
	fillRect(dst, bx, by, bw, bh, colPanel)
	strokeRect(dst, bx, by, bw, bh, colPink)
	g.text(dst, fmt.Sprintf("%d日目(%s)の日報", r.Day, WeekdayName[(r.Day-1)%7]), bx+10, by+6, colGold, true)
	pc := colGreen
	if r.Profit < 0 {
		pc = colRed
	}
	g.text(dst, fmt.Sprintf("全店の利益 %s   所持金 %s", yen(r.Profit), yen(r.Money)), bx+170, by+6, pc, true)
	tab := clampi(g.reportTab, 0, len(r.Stores)-1)
	sr := r.Stores[tab]
	// 左: お金
	x, y := bx+10, by+26
	g.text(dst, sr.Name, x, y, colCyan, true)
	y += 16
	rows := []struct {
		k string
		v int
		c color.RGBA
	}{
		{"売上", sr.Revenue, colGreen}, {"自販機", sr.Vending, colGreen},
		{"景品の原価", -sr.PrizeCost, colRed}, {"電気・保守", -sr.Upkeep, colRed}, {"家賃", -sr.Rent, colRed},
	}
	tot := 0
	for _, rw := range rows {
		g.text(dst, rw.k, x, y, colText, false)
		v := yen(rw.v)
		g.text(dst, v, x+150-textW(v), y, rw.c, false)
		tot += rw.v
		y += 13
	}
	fillRect(dst, x, y+1, 150, 1, colEdge)
	y += 4
	g.text(dst, "利益", x, y, colGold, false)
	v := yen(tot)
	g.text(dst, v, x+150-textW(v), y, colGold, true)
	y += 18
	g.text(dst, fmt.Sprintf("来客 %d人(怒って帰った %d)", sr.Visitors, sr.Angry), x, y, colText, false)
	y += 13
	g.text(dst, fmt.Sprintf("満足 %.0f  評判 ★%.2f", sr.AvgSat, sr.Rep), x, y, colText, false)
	y += 18
	g.text(dst, "客の声", x, y, colCyan, false)
	y += 14
	for i, vc := range sr.Voices {
		if i >= 5 {
			break
		}
		g.text(dst, fmt.Sprintf("「%s」×%d", Voices[vc.Key], vc.N), x+4, y, colPink, false)
		y += 13
	}
	// 右: 台ごとの売上
	x, y = bx+180, by+26
	g.text(dst, "台ごとの稼ぎ(上位)", x, y, colCyan, true)
	y += 16
	maxRev := 1
	for _, m := range sr.Machines {
		if m.Rev > maxRev {
			maxRev = m.Rev
		}
	}
	for i, m := range sr.Machines {
		if i >= 9 {
			break
		}
		g.thumb(dst, m.Genre, x, y-4, 14, 16, false)
		name := m.Name
		if len([]rune(name)) > 9 {
			name = string([]rune(name)[:9]) + "…"
		}
		g.text(dst, name, x+16, y, colText, false)
		bw := 90 * float64(m.Rev) / float64(maxRev)
		fillRect(dst, x+140, y+3, bw, 7, colGreen)
		if m.Prize > 0 {
			fillRect(dst, x+140, y+3, 90*float64(m.Prize)/float64(maxRev), 7, colRed)
		}
		g.text(dst, man(m.Rev), x+236, y, colText, false)
		g.text(dst, fmt.Sprintf("%d回", m.Plays), x+276, y, colDim, false)
		y += 15
	}
	// 利益の推移
	y = by + 196
	g.text(dst, "利益の推移", x, y, colCyan, true)
	h := g.W.History
	if len(h) > 24 {
		h = h[len(h)-24:]
	}
	mx := 1.0
	for _, d := range h {
		mx = math.Max(mx, math.Abs(float64(d.Profit)))
	}
	base := y + 50
	fillRect(dst, x, base, 300, 1, colEdge)
	for i, d := range h {
		bh := 34 * float64(d.Profit) / mx
		c := colGreen
		if bh < 0 {
			c = colRed
			fillRect(dst, x+float64(i)*12, base, 9, -bh, c)
		} else {
			fillRect(dst, x+float64(i)*12, base-bh, 9, bh, c)
		}
	}
	if len(r.Releases) > 0 {
		g.text(dst, "明日の新作: "+r.Releases[0], bx+10, by+bh-46, colGold, true)
	}
}

// ---- タイトル ----
func (g *Game) layoutTitle() {
	y := 220.0
	if g.hasSave {
		g.btn(Button{X: ScreenW/2 - 70, Y: y, W: 140, H: 22, Label: "つづきから", Icon: -1, Thumb: -1, Hot: true, On: func() {
			if g.load() {
				g.scene = ScenePlay
			}
		}})
		y += 28
	}
	g.btn(Button{X: ScreenW/2 - 70, Y: y, W: 140, H: 22, Label: "はじめから", Icon: -1, Thumb: -1, Hot: !g.hasSave, On: func() {
		g.W = NewWorld()
		g.scene = ScenePlay
		g.centerCamera()
		g.help = true
	}})
}

func (g *Game) drawTitle(dst *ebiten.Image) {
	fillRect(dst, 0, 0, ScreenW, ScreenH, color.RGBA{0, 0, 0, 150})
	t := "ゲーセン経営"
	// 大きく(2倍)
	op := &ebiten.DrawImageOptions{}
	tmp := ebiten.NewImage(int(textW(t))+4, 16)
	defer tmp.Deallocate()
	g.text(tmp, t, 1, 1, colPink, true)
	op.GeoM.Scale(4, 4)
	op.GeoM.Translate(ScreenW/2-textW(t)*2, 90)
	dst.DrawImage(tmp, op)
	sub := "筐体を買って置き、料金と景品を決めて、店を育てる"
	g.text(dst, sub, ScreenW/2-textW(sub)/2, 160, colCyan, true)
	for _, b := range g.btns {
		g.drawButton(dst, b)
	}
	g.text(dst, "day61 / Go + Ebitengine", 6, ScreenH-16, colDim, false)
}
