package main

import "image/color"

// 調整で変わる数値・ルールはここに集める。
const (
	ScreenW = 1024
	ScreenH = 768

	// リンク(氷の面)。HUD は上の 100px。
	RinkX, RinkY = 0.0, 100.0
	RinkW, RinkH = 1024.0, 640.0

	TurnsEach   = 5
	PieceR      = 26.0
	Friction    = 0.986 // 毎フレームの減速
	WallBounce  = 0.92
	PieceBounce = 0.96
	StopSpeed   = 0.12
	MaxPull     = 220.0 // 引っ張りの上限(px)
	MaxSpeed    = 34.0  // 最大発射速度(px/フレーム)
	MinPull     = 18.0  // これ未満は取り消し
)

// 相手側のゴールゾーン。ゴール壁に近いほど高得点(幅 ZoneW を3等分)。
const ZoneW = 300.0

var ZonePoints = [3]int{1, 2, 3} // 入口側 → 奥

var (
	ColBG    = color.RGBA{0x0b, 0x14, 0x22, 0xff}
	ColIce   = color.RGBA{0xdd, 0xee, 0xf8, 0xff}
	ColLine  = color.RGBA{0x9b, 0xb8, 0xd0, 0xff}
	ColWall  = color.RGBA{0x30, 0x44, 0x5c, 0xff}
	ColP     = [2]color.RGBA{{0x2f, 0x7b, 0xe8, 0xff}, {0xe8, 0x4a, 0x4a, 0xff}}
	ColZone  = [2]color.RGBA{{0xe8, 0x4a, 0x4a, 0x30}, {0x2f, 0x7b, 0xe8, 0x30}} // [i] = P_i が狙うゾーンの色
	PlayerNm = [2]string{"BLUE", "RED"}
)

// 駒 p(0=左,1=右)が狙うゾーンの x 範囲 [x0,x1]。
func zoneRange(player int) (float64, float64) {
	if player == 0 {
		return RinkX + RinkW - ZoneW, RinkX + RinkW
	}
	return RinkX, RinkX + ZoneW
}

// 駒の得点。owner の駒が狙いゾーン内にあれば、奥ほど高い。
func piecePoints(owner int, x float64) int {
	x0, x1 := zoneRange(owner)
	if x < x0 || x > x1 {
		return 0
	}
	var depth float64 // 0=入口 1=奥
	if owner == 0 {
		depth = (x - x0) / ZoneW
	} else {
		depth = (x1 - x) / ZoneW
	}
	i := int(depth * 3)
	if i > 2 {
		i = 2
	}
	return ZonePoints[i]
}

// 次の駒の置き場所(自陣の中央あたり)。
func spawnPos(player int) (float64, float64) {
	if player == 0 {
		return RinkX + 140, RinkY + RinkH/2
	}
	return RinkX + RinkW - 140, RinkY + RinkH/2
}
