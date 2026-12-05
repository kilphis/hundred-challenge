package main

import (
	"fmt"
	"image/color"
	"math"
	"sort"

	"github.com/hajimehoshi/ebiten/v2"
	"github.com/hajimehoshi/ebiten/v2/text/v2"
	"github.com/hajimehoshi/ebiten/v2/vector"
)

const (
	ScreenW = 640
	ScreenH = 360
)

// 世界の座標 → 画面
func (g *Game) toScreen(wx, wy float64) (float64, float64) {
	z := float64(g.zoom)
	return (wx-g.camX)*z + ScreenW/2, (wy-g.camY)*z + ScreenH/2
}

func (g *Game) toWorld(sx, sy float64) (float64, float64) {
	z := float64(g.zoom)
	return (sx-ScreenW/2)/z + g.camX, (sy-ScreenH/2)/z + g.camY
}

// 画像を世界の (wx, wy) を左上にして描く
func (g *Game) blit(dst, img *ebiten.Image, wx, wy float64, flip bool, cs *ebiten.ColorScale) {
	if img == nil {
		return
	}
	op := &ebiten.DrawImageOptions{}
	if flip {
		op.GeoM.Scale(-1, 1)
		op.GeoM.Translate(float64(img.Bounds().Dx()), 0)
	}
	op.GeoM.Translate(math.Round(wx), math.Round(wy))
	op.GeoM.Translate(-g.camX, -g.camY)
	op.GeoM.Scale(float64(g.zoom), float64(g.zoom))
	op.GeoM.Translate(ScreenW/2, ScreenH/2)
	if cs != nil {
		op.ColorScale = *cs
	}
	dst.DrawImage(img, op)
}

func tint(r, gg, b, a float32) *ebiten.ColorScale {
	cs := &ebiten.ColorScale{}
	cs.Scale(r, gg, b, a)
	return cs
}

func (g *Game) drawDiamond(dst *ebiten.Image, gx, gy int, line bool, cs *ebiten.ColorScale) {
	sx, sy := isoTop(float64(gx), float64(gy))
	img := A.Diamond
	if line {
		img = A.DiamondLine
	}
	g.blit(dst, img, sx-16, sy, false, cs)
}

type drawItem struct {
	depth float64
	fn    func()
}

func (g *Game) drawWorld(dst *ebiten.Image) {
	s := g.W.Store()
	// 背景(夜の街)
	dst.Fill(color.RGBA{14, 10, 28, 255})
	// 床
	ent := s.Entrance()
	for x := 0; x < s.W; x++ {
		for y := 0; y < s.H; y++ {
			sx, sy := isoTop(float64(x), float64(y))
			f := int(s.Floor[x][y])
			if x == ent.X && y == ent.Y {
				f = 3
			}
			if img := A.Floor.Frame(f); img != nil {
				g.blit(dst, img, sx-16, sy, false, nil)
			} else {
				c := []*ebiten.ColorScale{tint(0.35, 0.2, 0.55, 1), tint(0.2, 0.2, 0.5, 1), tint(0.5, 0.5, 0.5, 1), tint(0.8, 0.3, 0.3, 1)}[f]
				g.drawDiamond(dst, x, y, false, c)
			}
		}
	}
	// 客の通り道
	if g.heat {
		var mx float32 = 1
		for x := range s.Traffic {
			for y := range s.Traffic[x] {
				if s.Traffic[x][y] > mx {
					mx = s.Traffic[x][y]
				}
			}
		}
		for x := 0; x < s.W; x++ {
			for y := 0; y < s.H; y++ {
				v := s.Traffic[x][y] / mx
				if v > 0.02 {
					g.drawDiamond(dst, x, y, false, tint(1, 0.9-0.8*v, 0.2, 0.15+0.6*v))
				}
			}
		}
	}
	// 入口の外のマット
	out := s.Outside()
	g.drawDiamond(dst, out.X, out.Y, true, tint(0.9, 0.3, 0.6, 0.5))
	// 奥の壁
	for y := 0; y < s.H; y++ {
		sx, sy := isoTop(0, float64(y))
		if img := A.WallL.Frame(int(s.WallL[y])); img != nil {
			g.blit(dst, img, sx-16, sy-32, false, nil)
		}
	}
	for x := 0; x < s.W; x++ {
		sx, sy := isoTop(float64(x), 0)
		if img := A.WallR.Frame(int(s.WallR[x])); img != nil {
			g.blit(dst, img, sx, sy-32, false, nil)
		}
	}
	// ハイライト: 選んだ台の範囲・置く場所
	if g.sel != nil {
		w, h := g.sel.Size()
		for i := 0; i < w; i++ {
			for j := 0; j < h; j++ {
				g.drawDiamond(dst, g.sel.X+i, g.sel.Y+j, true, tint(0.3, 1, 1, 1))
			}
		}
		for _, p := range g.sel.Spots() {
			g.drawDiamond(dst, p.X, p.Y, true, tint(1, 1, 0.3, 0.6))
		}
		// 観葉植物・両替機の効く範囲
		if r := effectRadius(g.sel.Genre); r > 0 {
			g.drawRange(dst, s, g.sel.X, g.sel.Y, r)
		}
	}
	if g.tool >= 0 && g.hoverIn {
		gen := Genre(g.tool)
		d := &Machines[gen]
		w, h := d.W, d.H
		if g.flip {
			w, h = h, w
		}
		col := tint(0.3, 1, 0.4, 0.55)
		if !g.hoverOK {
			col = tint(1, 0.25, 0.25, 0.55)
		}
		for i := 0; i < w; i++ {
			for j := 0; j < h; j++ {
				g.drawDiamond(dst, g.hoverX+i, g.hoverY+j, false, col)
			}
		}
		for _, p := range spotsFor(gen, g.hoverX, g.hoverY, g.flip) {
			g.drawDiamond(dst, p.X, p.Y, true, tint(1, 1, 0.3, 0.7))
		}
		if r := effectRadius(gen); r > 0 {
			g.drawRange(dst, s, g.hoverX, g.hoverY, r)
		}
	} else if g.hoverIn && g.tool < 0 {
		g.drawDiamond(dst, g.hoverX, g.hoverY, true, tint(1, 1, 1, 0.35))
	}

	// 物を奥から手前へ
	var items []drawItem
	for _, m := range s.Machines {
		m := m
		w, h := m.Size()
		var cs *ebiten.ColorScale
		if m == g.moving {
			cs = tint(0.5, 0.5, 0.6, 0.45)
		}
		items = append(items, drawItem{float64(m.X+m.Y+w+h-1) + 0.1, func() { g.drawMachine(dst, m, cs) }})
	}
	for _, c := range s.Custs {
		c := c
		items = append(items, drawItem{c.X + c.Y, func() { g.drawCustomer(dst, c) }})
	}
	if g.tool >= 0 && g.hoverIn {
		gen := Genre(g.tool)
		d := &Machines[gen]
		ghost := &Machine{Genre: gen, X: g.hoverX, Y: g.hoverY, Flip: g.flip, Anim: float64(g.tick) / 30}
		items = append(items, drawItem{float64(g.hoverX+g.hoverY+d.W+d.H-1) + 0.2, func() {
			cs := tint(0.7, 1, 0.75, 0.7)
			if !g.hoverOK {
				cs = tint(1, 0.4, 0.4, 0.6)
			}
			g.drawMachine(dst, ghost, cs)
		}})
	}
	// 入口の看板
	if A.Sign != nil {
		sx, sy := isoTop(float64(out.X)+1.7, float64(out.Y)+1.0)
		items = append(items, drawItem{float64(out.X+out.Y) + 1.5, func() {
			g.blit(dst, A.Sign.Frame(0), sx-24, sy-32, false, nil)
		}})
	}
	sort.SliceStable(items, func(i, j int) bool { return items[i].depth < items[j].depth })
	for _, it := range items {
		it.fn()
	}
	// 吹き出し(いちばん上)
	for _, c := range s.Custs {
		if c.BubbleT > 0 {
			sx, sy := isoTop(c.X, c.Y)
			bob := math.Sin(float64(g.tick)/8+float64(c.ID)) * 1
			if img := A.Bubble.Frame(c.Bubble); img != nil {
				g.blit(dst, img, sx-6, sy-36+bob, false, nil)
			}
		}
	}
	if g.selCust != nil {
		c := g.selCust
		sx, sy := isoTop(c.X, c.Y)
		x, y := g.toScreen(sx, sy-30)
		vector.StrokeCircle(dst, float32(x), float32(y+12*float64(g.zoom)), float32(10*g.zoom), 1, color.RGBA{255, 255, 80, 255}, false)
	}
	g.drawFloats(dst)
}

func effectRadius(gen Genre) int {
	switch gen {
	case GPlant:
		return DecorRadius
	case GChange:
		return ChangeRadius
	}
	return 0
}

func (g *Game) drawRange(dst *ebiten.Image, s *Store, x0, y0, r int) {
	for x := 0; x < s.W; x++ {
		for y := 0; y < s.H; y++ {
			if absi(x-x0)+absi(y-y0) <= r {
				g.drawDiamond(dst, x, y, false, tint(0.3, 0.8, 1, 0.12))
			}
		}
	}
}

func (g *Game) machineFrame(m *Machine) int {
	busy := false
	for _, u := range m.Users {
		if u >= 0 {
			busy = true
		}
	}
	if busy {
		return int(m.Anim*5) % 4
	}
	return int(m.Anim*1.2) % 4
}

func (g *Game) drawMachine(dst *ebiten.Image, m *Machine, cs *ebiten.ColorScale) {
	d := m.Def()
	w, h := m.Size()
	left, bottom := footprintAnchor(m.X, m.Y, w, h)
	sh := A.Mach[m.Genre]
	if g.sel == m && cs == nil {
		cs = tint(1.15, 1.15, 1.15, 1)
	}
	if sh != nil {
		g.blit(dst, sh.Frame(g.machineFrame(m)), left, bottom-float64(sh.FH), m.Flip, cs)
	} else {
		// 画像が無いとき: 色の箱
		c := rgba(d.Color)
		x, y := g.toScreen(left+4, bottom-float64(d.ImgH)+4)
		z := float32(g.zoom)
		vector.DrawFilledRect(dst, float32(x), float32(y), float32(16*(w+h)-8)*z, float32(d.ImgH-8)*z, c, false)
	}
	// 新作の印
	if m.IsNew(g.W.DayN) && cs == nil && d.HalfLife > 0 && (g.tick/20)%2 == 0 {
		x, y := g.toScreen(left+float64(8*(w+h)), bottom-float64(d.ImgH)-4)
		g.text(dst, "NEW", x-9, y-6, color.RGBA{255, 240, 90, 255}, true)
	}
}

func (g *Game) drawCustomer(dst *ebiten.Image, c *Customer) {
	sx, sy := isoTop(c.X, c.Y)
	// 並んでいる客は少しずらす
	if c.State == SQueue {
		sx += float64(c.ID%5-2) * 2
		sy += float64(c.ID%3-1) * 1.5
	}
	sh := A.Cust[c.Type]
	front := c.Face == 0 || c.Face == 1
	flip := c.Face == 1 || c.Face == 3
	frame := 0
	if !front {
		frame = 4
	}
	switch c.State {
	case SWalk, SLeave:
		frame += int(c.Step*3.2) % 4
	case SPlay:
		m := g.W.Store().ByID(c.Target)
		if m != nil && m.Def().Kind == KindBench {
			frame, flip = 0, m.Flip
		} else {
			frame = 8 + (g.tick/10+c.ID)%2
		}
	}
	if sh != nil {
		g.blit(dst, sh.Frame(frame), sx-8, sy-22, flip, nil)
	} else {
		x, y := g.toScreen(sx-4, sy-16)
		z := float32(g.zoom)
		col := []color.RGBA{{40, 40, 60, 255}, {40, 60, 140, 255}, {80, 80, 90, 255}, {240, 180, 60, 255}, {200, 60, 60, 255}, {220, 220, 220, 255}}[c.Type]
		vector.DrawFilledRect(dst, float32(x), float32(y), 8*z, 16*z, col, false)
	}
}

// 浮かぶ文字・景品
type Float struct {
	WX, WY float64
	Text   string
	Col    color.RGBA
	Life   float64
	Prize  int
}

func (g *Game) addFloat(s *Store, x, y int, txt string, col color.RGBA, prize int) {
	if s != g.W.Store() {
		return
	}
	sx, sy := isoTop(float64(x)+0.5, float64(y)+0.5)
	g.floats = append(g.floats, Float{sx, sy - 40, txt, col, 1, prize})
}

func (g *Game) drawFloats(dst *ebiten.Image) {
	for _, f := range g.floats {
		x, y := g.toScreen(f.WX, f.WY-(1-f.Life)*18)
		a := float32(math.Min(1, f.Life*2))
		if f.Prize >= 0 {
			if img := A.Prize.Frame(f.Prize); img != nil {
				op := &ebiten.DrawImageOptions{}
				op.GeoM.Scale(float64(g.zoom), float64(g.zoom))
				op.GeoM.Translate(x-6*float64(g.zoom), y-14*float64(g.zoom))
				op.ColorScale.ScaleAlpha(a)
				dst.DrawImage(img, op)
			}
		}
		c := f.Col
		c.A = uint8(float32(c.A) * a)
		g.text(dst, f.Text, x-float64(len([]rune(f.Text)))*3, y, c, true)
	}
}

func (g *Game) updateFloats() {
	alive := g.floats[:0]
	for _, f := range g.floats {
		f.Life -= 1.0 / 70
		if f.Life > 0 {
			alive = append(alive, f)
		}
	}
	g.floats = alive
}

// 文字(影つき)
func (g *Game) text(dst *ebiten.Image, s string, x, y float64, col color.RGBA, shadow bool) {
	op := &text.DrawOptions{}
	if shadow {
		op.GeoM.Translate(math.Round(x)+1, math.Round(y)+1)
		op.ColorScale.ScaleWithColor(color.RGBA{0, 0, 0, col.A})
		text.Draw(dst, s, A.Face, op)
		op = &text.DrawOptions{}
	}
	op.GeoM.Translate(math.Round(x), math.Round(y))
	op.ColorScale.ScaleWithColor(col)
	text.Draw(dst, s, A.Face, op)
}

func textW(s string) float64 {
	w, _ := text.Measure(s, A.Face, 0)
	return w
}

func yen(v int) string {
	neg := v < 0
	if neg {
		v = -v
	}
	s := fmt.Sprintf("%d", v)
	out := ""
	for i, c := range s {
		if i > 0 && (len(s)-i)%3 == 0 {
			out += ","
		}
		out += string(c)
	}
	if neg {
		return "-¥" + out
	}
	return "¥" + out
}

func man(v int) string {
	if v >= 10000 {
		if v%10000 == 0 {
			return fmt.Sprintf("%d万", v/10000)
		}
		return fmt.Sprintf("%.1f万", float64(v)/10000)
	}
	return fmt.Sprintf("%d", v)
}
