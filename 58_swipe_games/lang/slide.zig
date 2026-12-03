// Zig: ひっかかる。しばらく動かず、急にズルッと追いつく
extern fn scanf(fmt: [*:0]const u8, ...) c_int;
extern fn printf(fmt: [*:0]const u8, ...) c_int;
extern fn fflush(f: ?*anyopaque) c_int;

pub fn main() void {
    var finger: f64 = 0;
    var dt: f64 = 0;
    var down: c_int = 0;
    var x: f64 = 0;
    var slipping = false;
    while (scanf("%lf %d %lf", &finger, &down, &dt) == 3) {
        if (down == 1) {
            if (@abs(finger - x) > 0.18 or finger >= 1) slipping = true;
            if (slipping) x += (finger - x) * @min(1.0, 25 * dt);
            if (@abs(finger - x) < 0.01 and finger < 1) slipping = false;
        } else {
            x -= x * @min(1.0, 12 * dt);
            slipping = false;
        }
        if (down == 2) x = 0;
        _ = printf("%f\n", x);
        _ = fflush(null);
    }
}
