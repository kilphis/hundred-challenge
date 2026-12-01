package main

import (
	"bytes"
	"fmt"
	"image/color"
	"math"
	"os"

	"github.com/hajimehoshi/ebiten/v2"
	"github.com/hajimehoshi/ebiten/v2/inpututil"
	"github.com/hajimehoshi/ebiten/v2/text/v2"
	"github.com/hajimehoshi/ebiten/v2/vector"
	"golang.org/x/image/font/gofont/goregular"
)

type Phase int

const (
	Aim    Phase = iota // 引っ張って狙う
	Moving              // 駒が動いている
	Over
)

type Game struct {
	pieces []*Piece
	cur    *Piece // 発射待ちの駒
	turn   int    // 0..2*TurnsEach-1
	phase  Phase

	dragging bool
	touchID  ebiten.TouchID
	dx, dy   float64 // 引っ張り中の現在地
	sx, sy   float64 // 引っ張り開始位置
}

var face *text.GoTextFace

func (g *Game) player() int { return g.turn % 2 }

func (g *Game) nextPiece() {
	x, y := spawnPos(g.player())
	x, y = freeSpot(g.pieces, x, y)
	g.cur = &Piece{X: x, Y: y, Owner: g.player()}
	g.pieces = append(g.pieces, g.cur)
	g.phase = Aim
}

func (g *Game) reset() {
	g.pieces, g.turn, g.dragging = nil, 0, false
	g.nextPiece()
}

// 押された/離された位置を、マウスとタッチの両方から拾う。
func (g *Game) pointer() (x, y int, down, pressed, released bool) {
	if g.dragging && g.touchID >= 0 {
		for _, id := range ebiten.AppendTouchIDs(nil) {
			if id == g.touchID {
				x, y = ebiten.TouchPosition(id)
				return x, y, true, false, false
			}
		}
		return 0, 0, false, false, true
	}
	for _, id := range inpututil.AppendJustPressedTouchIDs(nil) {
		g.touchID = id
		x, y = ebiten.TouchPosition(id)
		return x, y, true, true, false
	}
	x, y = ebiten.CursorPosition()
	if g.dragging && g.touchID < 0 {
		return x, y, ebiten.IsMouseButtonPressed(ebiten.MouseButtonLeft), false,
			inpututil.IsMouseButtonJustReleased(ebiten.MouseButtonLeft)
	}
	pr := inpututil.IsMouseButtonJustPressed(ebiten.MouseButtonLeft)
	if pr {
		g.touchID = -1
	}
	return x, y, pr, pr, false
}

func (g *Game) Update() error {
	switch g.phase {
	case Aim:
		x, y, _, pressed, released := g.pointer()
		if pressed && !g.dragging {
			g.dragging, g.sx, g.sy = true, float64(x), float64(y)
		}
		if g.dragging {
			if !(released && g.touchID >= 0) { // タッチを離した瞬間は座標が取れない
				g.dx, g.dy = float64(x), float64(y)
			}
			if released {
				g.dragging = false
				vx, vy := g.sx-g.dx, g.sy-g.dy
				d := math.Hypot(vx, vy)
				if d >= MinPull {
					k := math.Min(d, MaxPull) / MaxPull * MaxSpeed / d
					g.cur.VX, g.cur.VY = vx*k, vy*k
					g.phase = Moving
				}
			}
		}
	case Moving:
		step(g.pieces)
		if allStopped(g.pieces) {
			g.turn++
			if g.turn >= 2*TurnsEach {
				g.phase = Over
			} else {
				g.nextPiece()
			}
		}
	case Over:
		if inpututil.IsMouseButtonJustPressed(ebiten.MouseButtonLeft) ||
			len(inpututil.AppendJustPressedTouchIDs(nil)) > 0 {
			g.reset()
		}
	}
	return nil
}

func (g *Game) scores() [2]int {
	var s [2]int
	for _, p := range g.pieces {
		s[p.Owner] += piecePoints(p.Owner, p.X)
	}
	return s
}

func drawText(dst *ebiten.Image, s string, size, x, y float64, c color.Color, center bool) {
	f := &text.GoTextFace{Source: face.Source, Size: size}
	op := &text.DrawOptions{}
	if center {
		w, _ := text.Measure(s, f, 0)
		x -= w / 2
	}
	op.GeoM.Translate(x, y)
	op.ColorScale.ScaleWithColor(c)
	text.Draw(dst, s, f, op)
}

func (g *Game) Draw(screen *ebiten.Image) {
	screen.Fill(ColBG)
	vector.DrawFilledRect(screen, RinkX, RinkY, RinkW, RinkH, ColIce, false)
	for pl := 0; pl < 2; pl++ {
		x0, x1 := zoneRange(pl)
		vector.DrawFilledRect(screen, float32(x0), RinkY, float32(x1-x0), RinkH, ColZone[pl], false)
		for i := 1; i < 3; i++ { // 3帯の境界
			lx := x0 + ZoneW*float64(i)/3
			vector.StrokeLine(screen, float32(lx), RinkY, float32(lx), RinkY+RinkH, 1, ColLine, false)
		}
		for i := 0; i < 3; i++ { // 帯の点数
			cx := x0 + ZoneW*(float64(i)+0.5)/3
			n := ZonePoints[i]
			if pl == 1 {
				cx = x1 - ZoneW*(float64(i)+0.5)/3
			}
			drawText(screen, fmt.Sprint(n), 40, cx, RinkY+RinkH/2-24, ColLine, true)
		}
		edge := x0
		if pl == 1 {
			edge = x1
		}
		vector.StrokeLine(screen, float32(edge), RinkY, float32(edge), RinkY+RinkH, 3, ColLine, false)
	}
	vector.StrokeRect(screen, RinkX, RinkY, RinkW, RinkH, 6, ColWall, false)

	for _, p := range g.pieces {
		vector.DrawFilledCircle(screen, float32(p.X), float32(p.Y), PieceR, ColP[p.Owner], true)
		vector.DrawFilledCircle(screen, float32(p.X), float32(p.Y), PieceR*0.55, color.RGBA{255, 255, 255, 70}, true)
	}

	if g.phase == Aim && g.dragging {
		vx, vy := g.sx-g.dx, g.sy-g.dy
		d := math.Hypot(vx, vy)
		if d >= MinPull {
			m := math.Min(d, MaxPull) / d
			ex, ey := g.cur.X+vx*m*1.6, g.cur.Y+vy*m*1.6
			vector.StrokeLine(screen, float32(g.cur.X), float32(g.cur.Y), float32(ex), float32(ey), 5, color.RGBA{30, 40, 60, 200}, true)
			vector.DrawFilledCircle(screen, float32(ex), float32(ey), 8, color.RGBA{30, 40, 60, 200}, true)
		}
	}

	s := g.scores()
	drawText(screen, fmt.Sprintf("BLUE %d", s[0]), 44, 30, 22, ColP[0], false)
	drawText(screen, fmt.Sprintf("RED %d", s[1]), 44, ScreenW-30-130, 22, ColP[1], false)
	switch g.phase {
	case Over:
		msg := "DRAW"
		if s[0] > s[1] {
			msg = "BLUE WINS"
		} else if s[1] > s[0] {
			msg = "RED WINS"
		}
		drawText(screen, msg, 56, ScreenW/2, 14, color.White, true)
		drawText(screen, "tap to restart", 22, ScreenW/2, 70, ColLine, true)
	default:
		t := g.turn/2 + 1
		drawText(screen, fmt.Sprintf("%s  %d / %d", PlayerNm[g.player()], t, TurnsEach), 34, ScreenW/2, 24, ColP[g.player()], true)
	}
}

func (g *Game) Layout(w, h int) (int, int) { return ScreenW, ScreenH }

func main() {
	src, err := text.NewGoTextFaceSource(bytes.NewReader(goregular.TTF))
	if err != nil {
		fmt.Println(err)
		os.Exit(1)
	}
	face = &text.GoTextFace{Source: src, Size: 20}
	g := &Game{touchID: -1}
	g.reset()
	ebiten.SetWindowSize(1024, 768)
	ebiten.SetWindowTitle("Ice Puck")
	if err := ebiten.RunGame(g); err != nil {
		fmt.Println(err)
		os.Exit(1)
	}
}
