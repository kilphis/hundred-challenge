import SwiftUI

/// マッチ: やすりの上を速く擦ると火がつく。遅いと冷めてしまう
final class Match: Game {
    let strip = CGRect(x: 130, y: 250, width: 500, height: 84)
    let slow = 900.0                        // これより遅いと温まらない(px/秒)
    var heat = 0.0, glow = 0.0, clock = 0.0, scratched = 0.0
    var sparks: [(p: CGPoint, v: CGVector, life: Double)] = []

    init() { super.init("マッチ", "やすりの上を、勢いよく擦る"); finger = CGPoint(x: 190, y: 170) }

    override func step(_ dt: Double) {
        clock += dt
        let speed = hypot(velocity.dx, velocity.dy)
        if !cleared {
            heat = max(0, heat - dt * 1.5)
            if down && speed > 60 && strip.insetBy(dx: -10, dy: -18).contains(finger) {
                heat += max(0, speed - slow) * dt / 130
                scratched += speed * dt
                if scratched > 40 {
                    scratched = 0
                    Sfx.play(.rub, speed > slow ? 1 : 0.3); haptic()
                    if speed > slow {
                        for _ in 0..<5 { sparks.append((finger, CGVector(dx: -velocity.dx * 0.1 + .random(in: -150...150), dy: .random(in: -320 ... -60)), 0.4)) }
                    }
                }
                if heat >= 1 { cleared = true; haptic(.levelChange) }
            }
        }
        glow += ((cleared ? 1 : heat * 0.3) - glow) * min(1, 7 * dt)
        for i in sparks.indices {
            sparks[i].p.x += sparks[i].v.dx * dt; sparks[i].p.y += sparks[i].v.dy * dt
            sparks[i].v.dy += 900 * dt; sparks[i].life -= dt
        }
        sparks.removeAll { $0.life <= 0 }
    }

    override func draw(_ c: inout GraphicsContext) {
        c.fill(rect(0, 0, 760, 460), with: .color(rgb(0x1D1920)))
        c.fill(rect(90, 205, 580, 175, r: 10), with: .color(rgb(0x9C3B2E)))
        c.fill(Path(strip), with: .color(rgb(0x4A3028)))
        for k in 0..<250 { c.fill(circle(strip.minX + 6 + Double(k * 37 % 489), strip.minY + 5 + Double(k * 53 % 75), 1.5), with: .color(rgb(0x7D5A4B))) }
        c.fill(rect(0, 0, 760, 460), with: .radialGradient(Gradient(colors: [rgb(0xFFB84D).opacity(0.6 * glow), .clear]),
               center: finger, startRadius: 0, endRadius: 120 + 420 * glow))
        for s in sparks { c.fill(circle(s.p.x, s.p.y, 2.5), with: .color(rgb(0xFFD36B).opacity(s.life * 2.5))) }

        c.translateBy(x: finger.x, y: finger.y)
        var stick = c
        stick.rotate(by: .degrees(-38))
        stick.fill(rect(-5, 0, 10, 170, r: 2), with: .color(rgb(0xE2C391)))
        stick.fill(Path(ellipseIn: CGRect(x: -9, y: -13, width: 18, height: 28)), with: .color(cleared ? rgb(0x2B2022) : rgb(0xC8382E)))
        if cleared {
            for (w, h, color) in [(38.0, 92.0, 0xFF8A2B), (24, 62, 0xFFD045), (11, 32, 0xFFF6D0)] {
                let hh = h * glow * (1 + 0.07 * sin(clock * 17)), sway = 5 * sin(clock * 9)
                var f = Path()
                f.move(to: CGPoint(x: sway, y: -hh))
                f.addCurve(to: CGPoint(x: 0, y: 10), control1: CGPoint(x: w * 0.3, y: -hh * 0.5), control2: CGPoint(x: w, y: 8))
                f.addCurve(to: CGPoint(x: sway, y: -hh), control1: CGPoint(x: -w, y: 8), control2: CGPoint(x: -w * 0.3, y: -hh * 0.5))
                c.fill(f, with: .color(rgb(color).opacity(0.9)))
            }
        }
    }
}
