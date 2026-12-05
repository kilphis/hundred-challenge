package main

import (
	"fmt"
	"image/color"
	"math"
	"sort"
	"strings"

	"github.com/hajimehoshi/ebiten/v2"
	"github.com/hajimehoshi/ebiten/v2/vector"
)

var (
	colText   = color.RGBA{235, 230, 255, 255}
	colDim    = color.RGBA{150, 140, 190, 255}
	colGold   = color.RGBA{255, 214, 90, 255}
	colRed    = color.RGBA{255, 100, 110, 255}
	colGreen  = color.RGBA{110, 240, 150, 255}
	colCyan   = color.RGBA{90, 230, 255, 255}
	colPink   = color.RGBA{255, 90, 200, 255}
	colPanel  = color.RGBA{20, 14, 40, 235}
	colPanel2 = color.RGBA{38, 26, 70, 255}
	colEdge   = color.RGBA{120, 70, 200, 255}
)

const (
	TopH    = 20
	BottomH = 58
	PanelW  = 190
)

type Button struct {
	X, Y, W, H float64
	Label      string
	Icon       int
	Thumb      Genre
	Sub        string
	Tip        string
	On         func()
	Disabled   bool
	Active     bool
	Hot        bool // ネオンのふち
}

func (b *Button) Hit(x, y float64) bool {
	return x >= b.X && x < b.X+b.W && y >= b.Y && y < b.Y+b.H
}

func fillRect(dst *ebiten.Image, x, y, w, h float64, c color.Color) {
	vector.DrawFilledRect(dst, float32(x), float32(y), float32(w), float32(h), c, false)
}

func strokeRect(dst *ebiten.Image, x, y, w, h float64, c color.Color) {
	vector.StrokeRect(dst, float32(x)+0.5, float32(y)+0.5, float32(w)-1, float32(h)-1, 1, c, false)
}

func (g *Game) icon(dst *ebiten.Image, i int, x, y float64) {
	if img := A.Icons.Frame(i); img != nil {
		op := &ebiten.DrawImageOptions{}
		op.GeoM.Translate(math.Round(x), math.Round(y))
		dst.DrawImage(img, op)
	}
}

// 筐体の縮小図
func (g *Game) thumb(dst *ebiten.Image, gen Genre, x, y, w, h float64, dim bool) {
	sh := A.Mach[gen]
	if sh == nil {
		fillRect(dst, x+w/4, y+h/4, w/2, h/2, rgba(Machines[gen].Color))
		return
	}
	img := sh.Frame(int(g.tick/20) % 4)
	iw, ih := float64(sh.FW), float64(sh.FH)
	sc := math.Min(w/iw, h/ih)
	if sc > 1 {
		sc = 1
	}
	op := &ebiten.DrawImageOptions{}
	op.GeoM.Scale(sc, sc)
	op.GeoM.Translate(math.Round(x+(w-iw*sc)/2), math.Round(y+h-ih*sc))
	if dim {
		op.ColorScale.Scale(0.35, 0.35, 0.45, 1)
	}
	dst.DrawImage(img, op)
}

func (g *Game) drawButton(dst *ebiten.Image, b *Button) {
	bg := colPanel2
	if b.Active {
		bg = color.RGBA{90, 40, 140, 255}
	}
	hover := b.Hit(float64(g.mx), float64(g.my)) && !b.Disabled
	if hover {
		bg = color.RGBA{bg.R + 30, bg.G + 20, bg.B + 40, 255}
	}
	fillRect(dst, b.X, b.Y, b.W, b.H, bg)
	edge := colEdge
	if b.Active || b.Hot {
		edge = colPink
	}
	strokeRect(dst, b.X, b.Y, b.W, b.H, edge)
	tc := colText
	if b.Disabled {
		tc = colDim
	}
	if b.Thumb >= 0 {
		g.thumb(dst, b.Thumb, b.X+2, b.Y+2, b.W-4, b.H-16, b.Disabled)
		g.text(dst, b.Sub, b.X+(b.W-textW(b.Sub))/2, b.Y+b.H-14, tc, true)
		return
	}
	x := b.X + 4
	if b.Icon >= 0 {
		g.icon(dst, b.Icon, b.X+(b.W-16)/2*boolf(b.Label == ""), b.Y+(b.H-16)/2)
		x += 18
	}
	if b.Label != "" {
		if b.Icon < 0 {
			x = b.X + (b.W-textW(b.Label))/2
		}
		g.text(dst, b.Label, x, b.Y+(b.H-12)/2-1, tc, false)
	}
}

func boolf(v bool) float64 {
	if v {
		return 1
	}
	return 0
}

func (g *Game) btn(b Button) *Button {
	if b.Thumb == 0 && b.Label != "" {
		b.Thumb = -1
	}
	nb := b
	g.btns = append(g.btns, &nb)
	return &nb
}

// ---- 画面の部品を組み立てる(Update と Draw の両方で同じものを使う) ----
func (g *Game) layoutUI() {
	g.btns = g.btns[:0]
	w := g.W
	if g.scene == SceneTitle {
		g.layoutTitle()
		return
	}
	if w.Closed && w.Report != nil {
		g.layoutReport()
		return
	}
	// 上の帯: 速度
	speeds := []struct {
		icon int
		v    int
		tip  string
	}{{4, 0, "一時停止 (Space)"}, {5, 1, "1倍 (1)"}, {6, 2, "2倍 (2)"}, {7, 4, "4倍 (3)"}}
	x := 236.0
	for _, sp := range speeds {
		sp := sp
		g.btn(Button{X: x, Y: 2, W: 20, H: 16, Icon: sp.icon, Thumb: -1, Active: g.speed == sp.v, Tip: sp.tip, On: func() { g.speed = sp.v }})
		x += 21
	}
	g.btn(Button{X: x + 2, Y: 2, W: 22, H: 16, Label: "8", Icon: -1, Thumb: -1, Active: g.speed == 8, Tip: "8倍 (4)", On: func() { g.speed = 8 }})
	// 店のタブ
	x = 336
	for i, s := range w.Stores {
		i := i
		name := Locations[s.Loc].Name
		bw := textW(name) + 10
		g.btn(Button{X: x, Y: 2, W: bw, H: 16, Label: name, Icon: -1, Thumb: -1, Active: w.Cur == i, Tip: "店を切り替える (Tab)", On: func() { g.switchStore(i) }})
		x += bw + 2
	}
	if loc := w.NextLocation(); loc >= 0 {
		L := Locations[loc]
		g.btn(Button{X: x, Y: 2, W: 40, H: 16, Label: "+出店", Icon: -1, Thumb: -1, Hot: w.Money >= L.Cost, Disabled: w.Money < L.Cost,
			Tip: fmt.Sprintf("%sを出す %s\n客: %s", L.Name, yen(L.Cost), mixText(L)), On: func() {
				if ok, why := w.OpenStore(); !ok {
					g.toast(why, colRed)
					Snd.Play("error", 0.6, 4)
				} else {
					g.centerCamera()
				}
			}})
	}
	// 音・保存
	g.btn(Button{X: ScreenW - 60, Y: 2, W: 18, H: 16, Icon: 12, Thumb: -1, Active: g.stats, Tip: "客層の分析 (I)", On: func() { g.stats = !g.stats }})
	g.btn(Button{X: ScreenW - 40, Y: 2, W: 18, H: 16, Icon: 13, Thumb: -1, Tip: "保存(閉店時にも自動で保存)", On: func() { g.save(true) }})
	mut := "♪"
	if Snd != nil && Snd.Muted {
		mut = "×"
	}
	g.btn(Button{X: ScreenW - 20, Y: 2, W: 18, H: 16, Label: mut, Icon: -1, Thumb: -1, Tip: "音を消す (M)", On: func() { Snd.Toggle() }})

	// 下の帯: 建てるメニュー
	y := float64(ScreenH - BottomH + 3)
	x = 3
	for gen := Genre(0); gen < GenreCount; gen++ {
		gen := gen
		d := &Machines[gen]
		locked := !w.Unlocked(gen)
		cost := w.PriceOf(gen)
		sub := man(cost)
		if locked {
			sub = fmt.Sprintf("★%.1f", d.Unlock)
		}
		tip := g.machineTip(gen)
		isNew := w.Titles[gen].Day > 0 && w.DayN-w.Titles[gen].Day < 4
		g.btn(Button{X: x, Y: y, W: 36, H: 52, Thumb: gen, Sub: sub, Tip: tip, Active: g.tool == int(gen), Disabled: locked || w.Money < cost, Hot: isNew,
			On: func() {
				if locked {
					g.toast(fmt.Sprintf("評判★%.1f で解禁", d.Unlock), colRed)
					Snd.Play("error", 0.6, 4)
					return
				}
				if g.tool == int(gen) {
					g.tool = -1
				} else {
					g.tool = int(gen)
					g.sel, g.selCust = nil, nil
				}
				Snd.Play("click", 0.5, 2)
			}})
		x += 37
		if gen == GBigCrane {
			x += 4
		}
	}
	// 床を広げる
	s := w.Store()
	cx, cy := w.ExpandCost(s, 1, 0), w.ExpandCost(s, 0, 1)
	g.btn(Button{X: x + 2, Y: y, W: 34, H: 25, Label: "列+", Icon: -1, Thumb: -1, Disabled: w.Money < cx || s.W >= MaxFloor,
		Tip: fmt.Sprintf("床を右奥へ1列広げる %s\n(家賃が1日 %s 増える)", yen(cx), yen(RentPerTile*s.H)), On: func() { g.expand(1, 0) }})
	g.btn(Button{X: x + 2, Y: y + 27, W: 34, H: 25, Label: "行+", Icon: -1, Thumb: -1, Disabled: w.Money < cy || s.H >= MaxFloor,
		Tip: fmt.Sprintf("床を左手前へ1行広げる %s\n(家賃が1日 %s 増える。入口も動く)", yen(cy), yen(RentPerTile*s.W)), On: func() { g.expand(0, 1) }})

	// 右のパネル
	if g.sel != nil {
		g.layoutMachinePanel()
	}
}

func mixText(L Location) string {
	type kv struct {
		n string
		v float64
	}
	var a []kv
	for t := 0; t < CustCount; t++ {
		a = append(a, kv{Custs[t].Name, L.Mix[t]})
	}
	sort.SliceStable(a, func(i, j int) bool { return a[i].v > a[j].v })
	seen := map[string]bool{}
	var out []string
	for _, k := range a {
		if !seen[k.n] && len(out) < 3 {
			out = append(out, k.n)
			seen[k.n] = true
		}
	}
	return strings.Join(out, "・") + "が多い"
}

func (g *Game) machineTip(gen Genre) string {
	d := &Machines[gen]
	w := g.W
	var b strings.Builder
	t := w.Titles[gen]
	if d.HalfLife > 0 {
		fmt.Fprintf(&b, "『%s』 %s\n", t.Name, d.Name)
	} else {
		fmt.Fprintf(&b, "%s\n", d.Name)
	}
	fmt.Fprintf(&b, "買値 %s  保守 %s/日\n", yen(w.PriceOf(gen)), yen(d.Upkeep))
	switch d.Kind {
	case KindGame, KindCrane:
		fmt.Fprintf(&b, "料金 %s  1プレイ %.0f分\n", yen(d.Price), d.PlayMin)
		fmt.Fprintf(&b, "好き: %s\n", fans(gen))
		if d.Kind == KindCrane {
			b.WriteString("景品と取れやすさを決める\n")
		}
	case KindService:
		if gen == GChange {
			fmt.Fprintf(&b, "%dマスより遠い台では客が不満\n", ChangeRadius)
		} else {
			fmt.Fprintf(&b, "のどが渇いた客が買う(1本 %s の儲け)\n", yen(VendingMargin))
		}
	case KindBench:
		b.WriteString("疲れた客が座って休み、長くいる\n")
	case KindDecor:
		fmt.Fprintf(&b, "%dマス以内の台で遊ぶ客が少し喜ぶ\n", DecorRadius)
	}
	if t.Day > 0 && w.DayN-t.Day < 6 && d.HalfLife > 0 {
		b.WriteString("新作! しばらく割高\n")
	}
	if !w.Unlocked(gen) {
		fmt.Fprintf(&b, "評判★%.1f で解禁\n", d.Unlock)
	}
	b.WriteString("Q で向きを反転")
	return b.String()
}

func fans(gen Genre) string {
	type kv struct {
		n string
		v float64
	}
	var a []kv
	for t := 0; t < CustCount; t++ {
		a = append(a, kv{Custs[t].Name, Custs[t].Pref[gen]})
	}
	sort.SliceStable(a, func(i, j int) bool { return a[i].v > a[j].v })
	seen := map[string]bool{}
	var out []string
	for _, k := range a {
		if k.v >= 0.8 && !seen[k.n] {
			out = append(out, k.n)
			seen[k.n] = true
		}
	}
	if len(out) == 0 {
		return "みんな少しずつ"
	}
	return strings.Join(out, "・")
}

func (g *Game) drawUI(dst *ebiten.Image) {
	w := g.W
	if g.scene == SceneTitle {
		g.drawTitle(dst)
		return
	}
	// 上の帯
	fillRect(dst, 0, 0, ScreenW, TopH, colPanel)
	fillRect(dst, 0, TopH-1, ScreenW, 1, colPink)
	g.icon(dst, 0, 3, 2)
	mc := colGold
	if w.Money < 0 {
		mc = colRed
	}
	g.text(dst, yen(w.Money), 21, 3, mc, true)
	g.icon(dst, 2, 104, 2)
	g.text(dst, fmt.Sprintf("%d日目(%s) %s", w.DayN, WeekdayName[w.Weekday()], w.TimeString()), 121, 3, colText, true)
	// 評判と客数は店の帯の下に
	s := w.Store()
	fillRect(dst, 0, TopH, 168, 16, color.RGBA{20, 14, 40, 200})
	g.icon(dst, 1, 3, TopH)
	g.text(dst, fmt.Sprintf("%.2f", s.Rep), 20, TopH+2, colGold, true)
	g.icon(dst, 3, 56, TopH)
	g.text(dst, fmt.Sprintf("%d人", len(s.Custs)), 73, TopH+2, colText, true)
	g.text(dst, fmt.Sprintf("今日 %s", yen(s.Day.Revenue+s.Day.Vending)), 105, TopH+2, colGreen, true)
	// 下の帯
	fillRect(dst, 0, ScreenH-BottomH, ScreenW, BottomH, colPanel)
	fillRect(dst, 0, ScreenH-BottomH, ScreenW, 1, colPink)
	if g.sel != nil {
		g.drawMachinePanel(dst)
	} else if g.selCust != nil {
		g.drawCustPanel(dst)
	}
	for _, b := range g.btns {
		g.drawButton(dst, b)
	}
	// お知らせ
	g.drawToasts(dst)
	// 置けない理由
	if g.tool >= 0 && g.hoverIn && !g.hoverOK && g.hoverWhy != "" {
		g.text(dst, g.hoverWhy, float64(g.mx)+10, float64(g.my)-14, colRed, true)
	}
	if g.speed == 0 {
		g.text(dst, "一時停止中", ScreenW/2-30, TopH+4, colCyan, true)
	}
	if g.stats {
		g.drawStats(dst)
	}
	if g.help {
		g.drawHelp(dst)
	}
	g.drawTip(dst)
}

func (g *Game) drawTip(dst *ebiten.Image) {
	for _, b := range g.btns {
		if b.Tip == "" || !b.Hit(float64(g.mx), float64(g.my)) {
			continue
		}
		lines := strings.Split(b.Tip, "\n")
		wmax := 0.0
		for _, l := range lines {
			wmax = math.Max(wmax, textW(l))
		}
		bw, bh := wmax+10, float64(len(lines))*13+6
		x := math.Min(float64(g.mx)+8, ScreenW-bw-2)
		y := float64(g.my) - bh - 4
		if y < 2 {
			y = float64(g.my) + 16
		}
		fillRect(dst, x, y, bw, bh, color.RGBA{10, 6, 24, 245})
		strokeRect(dst, x, y, bw, bh, colCyan)
		for i, l := range lines {
			c := colText
			if i == 0 {
				c = colGold
			}
			g.text(dst, l, x+5, y+3+float64(i)*13, c, false)
		}
		return
	}
}

type Toast struct {
	Text string
	Col  color.RGBA
	Life float64
}

func (g *Game) toast(s string, c color.RGBA) {
	g.toasts = append(g.toasts, Toast{s, c, 1})
	if len(g.toasts) > 5 {
		g.toasts = g.toasts[len(g.toasts)-5:]
	}
}

func (g *Game) drawToasts(dst *ebiten.Image) {
	y := float64(ScreenH-BottomH) - 16
	for i := len(g.toasts) - 1; i >= 0; i-- {
		t := g.toasts[i]
		a := uint8(255 * math.Min(1, t.Life*3))
		c := t.Col
		c.A = a
		fillRect(dst, 4, y-1, textW(t.Text)+8, 14, color.RGBA{10, 6, 24, a / 2 * 1})
		g.text(dst, t.Text, 8, y, c, true)
		y -= 15
	}
}

func (g *Game) updateToasts() {
	alive := g.toasts[:0]
	for _, t := range g.toasts {
		t.Life -= 1.0 / 300
		if t.Life > 0 {
			alive = append(alive, t)
		}
	}
	g.toasts = alive
}

func (g *Game) drawHelp(dst *ebiten.Image) {
	lines := []string{
		"操作",
		"左クリック: 選ぶ / 建てる   右クリック・Esc: やめる",
		"右ドラッグ・WASD・矢印: 見回す   ホイール: 拡大",
		"Q: 向きを反転  E: 移動  Delete: 売る  Tab: 店の切替",
		"F: 客の通り道を色で見る   Shift+クリック: 続けて建てる",
		"Space: 一時停止   1〜4: 速さ   M: 音   H: このヘルプ",
		"",
		"台を買って置き、料金を決める。台は日がたつと飽きられる。",
		"数日ごとに新作が出る。評判が上がると客が増え、台が解禁。",
		"客の声は閉店の日報に出る。",
	}
	bw, bh := 380.0, float64(len(lines))*14+10
	x, y := (ScreenW-bw)/2, 60.0
	fillRect(dst, x, y, bw, bh, color.RGBA{10, 6, 24, 240})
	strokeRect(dst, x, y, bw, bh, colPink)
	for i, l := range lines {
		c := colText
		if i == 0 {
			c = colGold
		}
		g.text(dst, l, x+8, y+5+float64(i)*14, c, false)
	}
}
