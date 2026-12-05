package main

import (
	"fmt"
	"image"
	"image/color"
	"image/png"
	"log"
	"math"
	"os"

	"github.com/hajimehoshi/ebiten/v2"
	"github.com/hajimehoshi/ebiten/v2/inpututil"
)

type Scene int

const (
	SceneTitle Scene = iota
	ScenePlay
)

type Game struct {
	W          *World
	scene      Scene
	camX, camY float64
	zoom       int
	tool       int // -1 = 選ぶ、それ以外 = 建てるジャンル
	flip       bool
	sel        *Machine
	selCust    *Customer
	hoverX     int
	hoverY     int
	hoverIn    bool
	hoverOK    bool
	hoverWhy   string
	speed      int
	floats     []Float
	toasts     []Toast
	btns       []*Button
	tick       int
	mx, my     int
	rdown      bool
	rx, ry     int
	rmoved     bool
	reportTab  int
	help       bool
	hasSave    bool
	opts       Opts
	shotDone   bool
	acc        float64
	moving     *Machine // 置き直し中の台
	heat       bool     // 客の通り道を色で見る
	stats      bool     // 客層の分析
}

func NewGame(o Opts) *Game {
	g := &Game{W: NewWorld(), zoom: clampi(o.Zoom, 1, 2), tool: -1, speed: 1, opts: o}
	if _, err := readSave(); err == nil && !o.New {
		g.hasSave = true
	}
	if o.Demo > 0 {
		// 自動で進めた店(撮影・見本用)
		for d := 0; d < o.Demo; d++ {
			g.W.AutoPlay()
			for !g.W.Closed {
				g.W.Step(0.25)
			}
			g.W.NextDay()
		}
		g.W.AutoPlay()
		g.W.TakeEvents()
		g.W.Log = nil
		g.scene = ScenePlay
	}
	if o.At > 0 {
		for g.W.Minute < float64(o.At*60) && !g.W.Closed {
			g.W.Step(0.25)
		}
		g.W.TakeEvents()
	}
	if o.Report {
		for !g.W.Closed {
			g.W.Step(0.25)
		}
		g.W.TakeEvents()
		g.scene = ScenePlay
	}
	if o.Sel {
		best := 0
		for _, m := range g.W.Store().Machines {
			if m.RevDay+m.PlaysDay > best && m.Def().Kind == KindCrane {
				best, g.sel = m.RevDay+m.PlaysDay, m
			}
		}
		if g.sel == nil && len(g.W.Store().Machines) > 0 {
			g.sel = g.W.Store().Machines[0]
		}
	}
	if o.Build >= 0 && o.Build < int(GenreCount) {
		g.tool = o.Build
		g.scene = ScenePlay
	}
	g.stats, g.heat = o.Stats, o.Heat
	g.centerCamera()
	return g
}

func (g *Game) centerCamera() {
	s := g.W.Store()
	cx, cy := isoTop(float64(s.W)/2, float64(s.H)/2)
	g.camX, g.camY = cx, cy-10
}

func (g *Game) switchStore(i int) {
	if i == g.W.Cur || i >= len(g.W.Stores) {
		return
	}
	g.W.Cur = i
	g.sel, g.selCust, g.tool = nil, nil, -1
	g.floats = nil
	g.centerCamera()
	Snd.Play("click", 0.5, 2)
}

func (g *Game) expand(dx, dy int) {
	if ok, why := g.W.Expand(g.W.Store(), dx, dy); !ok {
		g.toast(why, colRed)
		Snd.Play("error", 0.6, 4)
		return
	}
	g.toast("床を広げた", colGreen)
}

func (g *Game) flipSelected() {
	if g.sel == nil {
		return
	}
	if !g.W.Flip(g.W.Store(), g.sel) {
		g.toast("その向きには置けない", colRed)
		Snd.Play("error", 0.6, 4)
		return
	}
	Snd.Play("build", 0.4, 4)
}

func (g *Game) startMove() {
	if g.sel == nil {
		return
	}
	g.moving = g.sel
	g.tool = int(g.sel.Genre)
	g.flip = g.sel.Flip
	g.sel = nil
	Snd.Play("click", 0.5, 2)
}

func (g *Game) sellSelected() {
	if g.sel == nil {
		return
	}
	g.W.Sell(g.W.Store(), g.sel)
	g.sel = nil
}

func (g *Game) save(show bool) {
	b, err := g.W.Marshal()
	if err == nil {
		err = writeSave(b)
	}
	if err != nil {
		g.toast("保存できなかった: "+err.Error(), colRed)
		return
	}
	g.hasSave = true
	if show {
		g.toast("保存した", colGreen)
		Snd.Play("click", 0.6, 2)
	}
}

func (g *Game) load() bool {
	b, err := readSave()
	if err != nil {
		return false
	}
	w, err := Unmarshal(b)
	if err != nil {
		g.toast("保存が読めない: "+err.Error(), colRed)
		return false
	}
	g.W = w
	g.centerCamera()
	return true
}

func (g *Game) Update() error {
	g.tick++
	Snd.Tick()
	mx, my := ebiten.CursorPosition()
	g.mx, g.my = mx, my
	g.layoutUI()

	// ボタン
	overUI := false
	for _, b := range g.btns {
		if b.Hit(float64(mx), float64(my)) {
			overUI = true
		}
	}
	if g.scene == ScenePlay && !g.W.Closed {
		if my < TopH || my >= ScreenH-BottomH || (g.sel != nil && mx >= panelX && my < panelY+262) || (g.selCust != nil && mx >= panelX && my < panelY+122) {
			overUI = true
		}
	}
	if inpututil.IsMouseButtonJustPressed(ebiten.MouseButtonLeft) {
		for _, b := range g.btns {
			if b.Hit(float64(mx), float64(my)) && !b.Disabled && b.On != nil {
				b.On()
				break
			}
		}
	}
	if g.scene == SceneTitle {
		return nil
	}
	if g.W.Closed {
		if inpututil.IsKeyJustPressed(ebiten.KeyEnter) || inpututil.IsKeyJustPressed(ebiten.KeySpace) {
			g.W.NextDay()
		}
		g.handleEvents()
		g.updateFloats()
		g.updateToasts()
		return nil
	}
	g.handleKeys()
	g.handleMouse(overUI)

	// 時間を進める
	if g.speed > 0 {
		for i := 0; i < g.speed; i++ {
			g.W.Step(MinPerTick1x)
			if g.W.Closed {
				g.sel, g.selCust, g.tool, g.moving = nil, nil, -1, nil
				g.reportTab = g.W.Cur
				Snd.Play("register", 0.8, 0)
				g.save(false)
				break
			}
		}
	}
	// 選んだ客が帰ったら外す
	if g.selCust != nil && g.selCust.State == SGone {
		g.selCust = nil
	}
	g.handleEvents()
	g.updateFloats()
	g.updateToasts()
	return nil
}

func (g *Game) handleKeys() {
	pan := 4.0 / float64(g.zoom)
	if ebiten.IsKeyPressed(ebiten.KeyA) || ebiten.IsKeyPressed(ebiten.KeyArrowLeft) {
		g.camX -= pan
	}
	if ebiten.IsKeyPressed(ebiten.KeyD) || ebiten.IsKeyPressed(ebiten.KeyArrowRight) {
		g.camX += pan
	}
	if ebiten.IsKeyPressed(ebiten.KeyW) || ebiten.IsKeyPressed(ebiten.KeyArrowUp) {
		g.camY -= pan
	}
	if ebiten.IsKeyPressed(ebiten.KeyS) || ebiten.IsKeyPressed(ebiten.KeyArrowDown) {
		g.camY += pan
	}
	jp := inpututil.IsKeyJustPressed
	switch {
	case jp(ebiten.KeySpace):
		if g.speed == 0 {
			g.speed = 1
		} else {
			g.speed = 0
		}
	case jp(ebiten.Key1):
		g.speed = 1
	case jp(ebiten.Key2):
		g.speed = 2
	case jp(ebiten.Key3):
		g.speed = 4
	case jp(ebiten.Key4):
		g.speed = 8
	case jp(ebiten.KeyQ):
		if g.tool >= 0 {
			g.flip = !g.flip
		} else {
			g.flipSelected()
		}
	case jp(ebiten.KeyEscape):
		g.tool, g.sel, g.selCust, g.moving = -1, nil, nil, nil
	case jp(ebiten.KeyI):
		g.stats = !g.stats
	case jp(ebiten.KeyF):
		g.heat = !g.heat
	case jp(ebiten.KeyE):
		g.startMove()
	case jp(ebiten.KeyDelete), jp(ebiten.KeyBackspace), jp(ebiten.KeyX):
		g.sellSelected()
	case jp(ebiten.KeyTab):
		g.switchStore((g.W.Cur + 1) % len(g.W.Stores))
	case jp(ebiten.KeyM):
		Snd.Toggle()
	case jp(ebiten.KeyH), jp(ebiten.KeySlash):
		g.help = !g.help
	}
	if _, wy := ebiten.Wheel(); wy != 0 {
		if wy > 0 {
			g.zoom = 2
		} else {
			g.zoom = 1
		}
	}
}

func (g *Game) handleMouse(overUI bool) {
	mx, my := g.mx, g.my
	wx, wy := g.toWorld(float64(mx), float64(my))
	s := g.W.Store()
	// 足元のマス(台は高さがあるので、置くときは中心を合わせる)
	tx, ty := isoToTile(wx, wy)
	if g.tool >= 0 {
		d := &Machines[g.tool]
		w, h := d.W, d.H
		if g.flip {
			w, h = h, w
		}
		fx, fy := isoToGrid(wx, wy)
		tx, ty = int(math.Floor(fx-float64(w-1)/2)), int(math.Floor(fy-float64(h-1)/2))
	}
	g.hoverX, g.hoverY = tx, ty
	g.hoverIn = !overUI && s.In(tx, ty)
	if g.tool >= 0 && g.hoverIn {
		ign := 0
		if g.moving != nil {
			ign = g.moving.ID
		}
		g.hoverOK, g.hoverWhy = s.CanPlace(Genre(g.tool), tx, ty, g.flip, ign)
		if g.hoverOK && g.moving == nil && g.W.Money < g.W.PriceOf(Genre(g.tool)) {
			g.hoverOK, g.hoverWhy = false, "お金が足りない"
		}
	}
	// 右ドラッグで見回す・右クリックでやめる
	if inpututil.IsMouseButtonJustPressed(ebiten.MouseButtonRight) || inpututil.IsMouseButtonJustPressed(ebiten.MouseButtonMiddle) {
		g.rdown, g.rx, g.ry, g.rmoved = true, mx, my, false
	}
	if g.rdown {
		if ebiten.IsMouseButtonPressed(ebiten.MouseButtonRight) || ebiten.IsMouseButtonPressed(ebiten.MouseButtonMiddle) {
			dx, dy := mx-g.rx, my-g.ry
			if absi(dx)+absi(dy) > 2 || g.rmoved {
				g.rmoved = true
				g.camX -= float64(dx) / float64(g.zoom)
				g.camY -= float64(dy) / float64(g.zoom)
				g.rx, g.ry = mx, my
			}
		} else {
			if !g.rmoved {
				g.tool, g.sel, g.selCust, g.moving = -1, nil, nil, nil
			}
			g.rdown = false
		}
	}
	// カメラを店の近くに留める
	cx, cy := isoTop(float64(s.W)/2, float64(s.H)/2)
	r := float64(16 * (s.W + s.H) / 2)
	g.camX = clampf(g.camX, cx-r, cx+r)
	g.camY = clampf(g.camY, cy-r/2-40, cy+r/2+40)

	if overUI || !inpututil.IsMouseButtonJustPressed(ebiten.MouseButtonLeft) {
		return
	}
	if g.moving != nil {
		ok, why := g.W.Move(s, g.moving, tx, ty, g.flip)
		if !ok {
			g.toast(why, colRed)
			Snd.Play("error", 0.6, 4)
			return
		}
		g.sel, g.moving, g.tool = g.moving, nil, -1
		return
	}
	if g.tool >= 0 {
		ok, why := g.W.Buy(s, Genre(g.tool), tx, ty, g.flip)
		if !ok {
			g.toast(why, colRed)
			Snd.Play("error", 0.6, 4)
			return
		}
		// Shift を押していなければ1台で終わる
		if !ebiten.IsKeyPressed(ebiten.KeyShift) {
			g.sel = s.MachineAt(tx, ty)
			g.tool = -1
		}
		return
	}
	// 客を選ぶ(足元の近く)
	g.selCust = nil
	best := 9.0
	for _, c := range s.Custs {
		sx, sy := isoTop(c.X, c.Y)
		d := math.Hypot(wx-sx, (wy-(sy-10))*0.8)
		if d < best {
			best, g.selCust = d, c
		}
	}
	if g.selCust != nil {
		g.sel = nil
		Snd.Play("click", 0.4, 2)
		return
	}
	// 台を選ぶ: 画像の上をクリックしても選べるように、手前から当たり判定
	g.sel = g.pickMachine(wx, wy)
	if g.sel != nil {
		Snd.Play("click", 0.4, 2)
	}
}

// 画面上の点にある台(手前を優先)
func (g *Game) pickMachine(wx, wy float64) *Machine {
	s := g.W.Store()
	var best *Machine
	bestDepth := -1
	for _, m := range s.Machines {
		w, h := m.Size()
		left, bottom := footprintAnchor(m.X, m.Y, w, h)
		top := bottom - float64(m.Def().ImgH)
		if wx < left+2 || wx > left+float64(16*(w+h))-2 || wy < top+4 || wy > bottom {
			continue
		}
		if d := m.X + m.Y + w + h; d > bestDepth {
			bestDepth, best = d, m
		}
	}
	return best
}

// シミュレーションの出来事 → 音と浮かぶ文字
func (g *Game) handleEvents() {
	cur := g.W.Store()
	for _, e := range g.W.TakeEvents() {
		here := e.Store == nil || e.Store == cur
		switch e.Kind {
		case EvCoin:
			if here {
				g.addFloat(e.Store, e.X, e.Y, "+"+yen(e.Amount), colGold, -1)
				Snd.Play("coin", 0.35, 3)
			}
		case EvWin:
			if here {
				g.addFloat(e.Store, e.X, e.Y, "-"+yen(e.Amount), colRed, e.Prize)
				Snd.Play("win", 0.6, 20)
			}
		case EvLose:
			if here {
				Snd.Play("lose", 0.25, 30)
			}
		case EvAngry:
			if here {
				Snd.Play("angry", 0.35, 30)
			}
		case EvBuild:
			Snd.Play("build", 0.7, 2)
			if e.Amount != 0 {
				g.toast(yen(e.Amount), colRed)
			}
		case EvSell:
			Snd.Play("sell", 0.7, 2)
			g.toast("売った +"+yen(e.Amount), colGreen)
		case EvChime:
			Snd.Play("chime", 0.7, 0)
		case EvFanfare:
			Snd.Play("fanfare", 0.7, 0)
		}
	}
	for len(g.W.Log) > 0 {
		g.toast(g.W.Log[0], colGold)
		g.W.Log = g.W.Log[1:]
	}
}

func (g *Game) Draw(screen *ebiten.Image) {
	g.drawWorld(screen)
	if g.scene == ScenePlay && g.W.Closed && g.W.Report != nil {
		g.drawUIBarsOnly(screen)
		g.drawReport(screen)
		for _, b := range g.btns {
			g.drawButton(screen, b)
		}
	} else {
		g.drawUI(screen)
	}
	if g.opts.Shot != "" && !g.shotDone && g.tick > 3 {
		g.shotDone = true
		writePNG(screen, g.opts.Shot)
	}
}

func (g *Game) drawUIBarsOnly(dst *ebiten.Image) {
	fillRect(dst, 0, 0, ScreenW, TopH, colPanel)
	fillRect(dst, 0, TopH-1, ScreenW, 1, colPink)
	g.text(dst, yen(g.W.Money), 21, 3, colGold, true)
	g.text(dst, fmt.Sprintf("%d日目 閉店", g.W.DayN), 121, 3, colText, true)
}

func writePNG(img *ebiten.Image, path string) {
	f, err := os.Create(path)
	if err != nil {
		log.Println(err)
		return
	}
	defer f.Close()
	b := img.Bounds()
	pix := make([]byte, 4*b.Dx()*b.Dy())
	img.ReadPixels(pix)
	png.Encode(f, &image.RGBA{Pix: pix, Stride: 4 * b.Dx(), Rect: image.Rect(0, 0, b.Dx(), b.Dy())})
}

func (g *Game) Layout(_, _ int) (int, int) { return ScreenW, ScreenH }

var _ = color.White

func main() {
	o := parseOpts()
	if o.Sim > 0 {
		fmt.Print(RunSim(o.Sim, true))
		return
	}
	loadAssets()
	initSound(o.Mute)
	g := NewGame(o)
	ebiten.SetWindowSize(ScreenW*2, ScreenH*2)
	ebiten.SetWindowTitle("ゲーセン経営 — day61")
	ebiten.SetWindowResizingMode(ebiten.WindowResizingModeEnabled)
	ebiten.SetTPS(TPS)
	if err := ebiten.RunGame(g); err != nil && err != ebiten.Termination {
		log.Fatal(err)
	}
}
