// Odin: 坂道。離すと転がり落ちて、下で弾む
package slide

import "core:c"
import "core:c/libc"

main :: proc() {
	finger, dt, x, v: f64
	down: c.int
	for libc.scanf("%lf %d %lf", &finger, &down, &dt) == 3 {
		if down == 1 {
			x, v = finger, 0
		} else {
			v -= 4 * dt
			x += v * dt
			if x < 0 {x, v = 0, -v * 0.55}
		}
		if down == 2 {x, v = 0, 0}
		libc.printf("%f\n", x)
		libc.fflush(nil)
	}
}
