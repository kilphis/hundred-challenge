// Go: 氷の上。はじいて離しても滑っていく
package main

import (
	"fmt"
	"math"
)

func main() {
	var finger, dt, x, v float64
	var down int
	for {
		if n, _ := fmt.Scan(&finger, &down, &dt); n != 3 {
			return
		}
		switch {
		case down == 2:
			x, v = 0, 0
		case down == 1:
			if dt > 0 {
				v += ((finger-x)/dt - v) * 0.3
			}
			x = finger
		case math.Abs(v) > 0.15: // 滑っている
			x += v * dt
			v -= v * 1.2 * dt
		default: // 止まったら、ゆっくり戻る
			v = 0
			x -= x * 3 * dt
		}
		x = math.Max(x, 0)
		fmt.Printf("%.5f\n", x)
	}
}
