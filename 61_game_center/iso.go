package main

import "math"

// マス (gx, gy) の上の頂点の、世界での画面座標(カメラ前)
func isoTop(gx, gy float64) (float64, float64) {
	return (gx - gy) * 16, (gx + gy) * 8
}

// マスの中心(足元)
func isoCenter(gx, gy float64) (float64, float64) {
	return isoTop(gx+0.5, gy+0.5)
}

// 世界の画面座標 → マス(小数)
func isoToGrid(wx, wy float64) (float64, float64) {
	a := wx / 16
	b := wy / 8
	return (a + b) / 2, (b - a) / 2
}

func isoToTile(wx, wy float64) (int, int) {
	fx, fy := isoToGrid(wx, wy)
	return int(math.Floor(fx)), int(math.Floor(fy))
}

// 足場 w×h の左下の起点(画像の左端・下端)
func footprintAnchor(gx, gy, w, h int) (left, bottom float64) {
	sx, sy := isoTop(float64(gx), float64(gy))
	return sx - float64(16*h), sy + float64(8*(w+h))
}

type Pt struct{ X, Y int }

func absi(a int) int {
	if a < 0 {
		return -a
	}
	return a
}

func clampf(v, lo, hi float64) float64 {
	if v < lo {
		return lo
	}
	if v > hi {
		return hi
	}
	return v
}

func clampi(v, lo, hi int) int {
	if v < lo {
		return lo
	}
	if v > hi {
		return hi
	}
	return v
}
