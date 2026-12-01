package main

import "math"

type Piece struct {
	X, Y, VX, VY float64
	Owner        int
}

func (p *Piece) speed() float64 { return math.Hypot(p.VX, p.VY) }

// step: 1フレーム進める。2回に分けて貫通を防ぐ。
func step(ps []*Piece) {
	const sub = 2
	for s := 0; s < sub; s++ {
		for _, p := range ps {
			p.X += p.VX / sub
			p.Y += p.VY / sub
			wall(p)
		}
		for i := 0; i < len(ps); i++ {
			for j := i + 1; j < len(ps); j++ {
				collide(ps[i], ps[j])
			}
		}
	}
	for _, p := range ps {
		p.VX *= Friction
		p.VY *= Friction
		if p.speed() < StopSpeed {
			p.VX, p.VY = 0, 0
		}
	}
}

func wall(p *Piece) {
	l, r := RinkX+PieceR, RinkX+RinkW-PieceR
	t, b := RinkY+PieceR, RinkY+RinkH-PieceR
	if p.X < l {
		p.X, p.VX = l, -p.VX*WallBounce
	} else if p.X > r {
		p.X, p.VX = r, -p.VX*WallBounce
	}
	if p.Y < t {
		p.Y, p.VY = t, -p.VY*WallBounce
	} else if p.Y > b {
		p.Y, p.VY = b, -p.VY*WallBounce
	}
}

func collide(a, b *Piece) {
	dx, dy := b.X-a.X, b.Y-a.Y
	d := math.Hypot(dx, dy)
	if d >= 2*PieceR || d == 0 {
		return
	}
	nx, ny := dx/d, dy/d
	over := 2*PieceR - d
	a.X -= nx * over / 2
	a.Y -= ny * over / 2
	b.X += nx * over / 2
	b.Y += ny * over / 2
	// 法線方向の相対速度(等質量)
	rv := (b.VX-a.VX)*nx + (b.VY-a.VY)*ny
	if rv >= 0 {
		return
	}
	j := -(1 + PieceBounce) * rv / 2
	a.VX -= j * nx
	a.VY -= j * ny
	b.VX += j * nx
	b.VY += j * ny
}

func allStopped(ps []*Piece) bool {
	for _, p := range ps {
		if p.VX != 0 || p.VY != 0 {
			return false
		}
	}
	return true
}

// 重ならない置き場所を探す。
func freeSpot(ps []*Piece, x, y float64) (float64, float64) {
	for k := 0; k < 40; k++ {
		off := float64((k+1)/2) * 2 * PieceR * 1.05
		if k%2 == 1 {
			off = -off
		}
		yy := y + off
		if yy < RinkY+PieceR || yy > RinkY+RinkH-PieceR {
			continue
		}
		ok := true
		for _, p := range ps {
			if math.Hypot(p.X-x, p.Y-yy) < 2*PieceR {
				ok = false
				break
			}
		}
		if ok {
			return x, yy
		}
	}
	return x, y
}
