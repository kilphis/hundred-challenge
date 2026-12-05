package main

import (
	"bytes"
	"embed"
	"image"
	"image/color"
	_ "image/png"
	"io/fs"

	"github.com/hajimehoshi/bitmapfont/v4"
	"github.com/hajimehoshi/ebiten/v2"
	"github.com/hajimehoshi/ebiten/v2/text/v2"
)

//go:embed assets
var assetFS embed.FS

// 横並びのコマ
type Sheet struct {
	Img    *ebiten.Image
	FW, FH int
	N      int
	frames []*ebiten.Image
}

func (s *Sheet) Frame(i int) *ebiten.Image {
	if s == nil || s.N == 0 {
		return nil
	}
	return s.frames[((i%s.N)+s.N)%s.N]
}

func loadSheet(path string, fw, fh int) *Sheet {
	b, err := fs.ReadFile(assetFS, path)
	if err != nil {
		return nil
	}
	im, _, err := image.Decode(bytes.NewReader(b))
	if err != nil {
		return nil
	}
	img := ebiten.NewImageFromImage(im)
	w, h := img.Bounds().Dx(), img.Bounds().Dy()
	if fw <= 0 {
		fw = w
	}
	if fh <= 0 {
		fh = h
	}
	s := &Sheet{Img: img, FW: fw, FH: fh, N: w / fw}
	for i := 0; i < s.N; i++ {
		s.frames = append(s.frames, img.SubImage(image.Rect(i*fw, 0, (i+1)*fw, fh)).(*ebiten.Image))
	}
	return s
}

type Assets struct {
	Floor, WallL, WallR *Sheet
	Mach                [GenreCount]*Sheet
	Cust                [CustCount]*Sheet
	Bubble, Prize       *Sheet
	Icons, FX           *Sheet
	Sign                *Sheet
	Diamond             *ebiten.Image // 白いひし形(ハイライト用)
	DiamondLine         *ebiten.Image
	Pixel               *ebiten.Image
	Face                text.Face
}

var A *Assets

func loadAssets() {
	a := &Assets{}
	a.Floor = loadSheet("assets/img/floor.png", 32, 16)
	a.WallL = loadSheet("assets/img/wall_l.png", 16, 40)
	a.WallR = loadSheet("assets/img/wall_r.png", 16, 40)
	for g := Genre(0); g < GenreCount; g++ {
		d := &Machines[g]
		a.Mach[g] = loadSheet("assets/img/m_"+d.ID+".png", 16*(d.W+d.H), d.ImgH)
	}
	for t := 0; t < CustCount; t++ {
		a.Cust[t] = loadSheet("assets/img/cust_"+Custs[t].ID+".png", 16, 24)
	}
	a.Bubble = loadSheet("assets/img/bubble.png", 12, 12)
	a.Prize = loadSheet("assets/img/prize.png", 12, 12)
	a.Icons = loadSheet("assets/img/icons.png", 16, 16)
	a.FX = loadSheet("assets/img/fx.png", 8, 8)
	a.Sign = loadSheet("assets/img/sign.png", 0, 0)
	a.Diamond = makeDiamond(false)
	a.DiamondLine = makeDiamond(true)
	a.Pixel = ebiten.NewImage(1, 1)
	a.Pixel.Fill(color.White)
	a.Face = text.NewGoXFace(bitmapfont.FaceEA)
	A = a
}

// 32x16 のひし形
func makeDiamond(line bool) *ebiten.Image {
	im := image.NewRGBA(image.Rect(0, 0, 32, 16))
	for y := 0; y < 16; y++ {
		// 上半分は中心から広がり、下半分は狭まる
		var half int
		if y < 8 {
			half = 2 * (y + 1)
		} else {
			half = 2 * (16 - y)
		}
		for x := 16 - half; x < 16+half; x++ {
			edge := x < 16-half+2 || x >= 16+half-2
			if !line || edge {
				im.Set(x, y, color.White)
			}
		}
	}
	return ebiten.NewImageFromImage(im)
}

func rgba(c uint32) color.RGBA {
	return color.RGBA{uint8(c >> 24), uint8(c >> 16), uint8(c >> 8), uint8(c)}
}
