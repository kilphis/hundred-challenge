import SwiftUI

/// テープ: ゆっくり引いてはがす。速すぎると破れ、端を爪でカリカリして起こし直す
final class Tape: Game {
    let x1 = 690.0, cy = 260.0, half = 34.0
    let limit = 430.0                       // はがせる速さ(px/秒)
    var front = 80.0, last = CGPoint.zero, strain = 0.0, torn = false, scratch = 0.0, ripped = 1.0

    init() { super.init("テープ", "右へゆっくり引いて、破らずにはがす") }

    override func touch(_ p: CGPoint, began: Bool) {
        if began { last = p }
        let dx = p.x - last.x, d = hypot(dx, p.y - last.y), before = front
        last = p
        if torn {
            if hypot(p.x - front, p.y - cy) < 70 { scratch += d }
            if d > 4 { Sfx.play(.tick, 0.4) }
            if scratch > 220 { torn = false; scratch = 0; strain = 0; Sfx.play(.clack); haptic() }
            return
        }
        front = min(front + max(0, dx), x1)
        if Int(front / 14) != Int(before / 14) { Sfx.play(.rub, Float(0.3 + strain * 0.5)); haptic() }
        if front >= x1 { cleared = true; haptic(.levelChange) }
    }

    override func step(_ dt: Double) {
        ripped += dt * 2
        if cleared || torn { return }
        strain += ((down ? max(0, velocity.dx) : 0) / limit - strain) * min(1, 12 * dt)
        if strain > 1.2 { torn = true; scratch = 0; ripped = 0; Sfx.play(.thunk); haptic(.levelChange) }
    }

    override func draw(_ c: inout GraphicsContext) {
        c.fill(rect(0, 0, 760, 460), with: .color(rgb(0xE8E2D6)))
        c.fill(rect(40, 50, 690, 380, r: 6), with: .color(rgb(0xC99A63)))
        c.fill(rect(40, cy - 1.5, 690, 3), with: .color(rgb(0x7D5A34)))
        c.fill(rect(80, cy - half, max(0, front - 80), half * 2), with: .color(.white.opacity(0.12)))     // はがした跡
        c.fill(rect(front, cy - half, x1 - front, half * 2), with: .color(rgb(0xF0DDA8).opacity(0.85)))

        if torn || ripped < 1 {
            c.fill(rect(front - 60, cy - 130 + 400 * ripped * ripped, 90, 58, r: 4), with: .color(rgb(0xF6E9C4).opacity(max(0, 1 - ripped))))
        }
        if torn {
            c.draw(Text("破れた！ 端をカリカリ").font(.title2.bold()).foregroundStyle(.white), at: CGPoint(x: min(max(front, 190), 570), y: 110))
            c.stroke(rect(front - 4, cy - half - 4, 26, half * 2 + 8, r: 5), with: .color(.white.opacity(0.4 + scratch / 370)), lineWidth: 3)
        } else {
            let ex = front + 105, ey = down && !cleared ? min(max(last.y, cy - 130), cy + 60) : cy - 70
            var p = Path()                                        // めくれて、指のほうへのびている部分
            p.move(to: CGPoint(x: front, y: cy - half))
            p.addQuadCurve(to: CGPoint(x: ex, y: ey - half), control: CGPoint(x: front + 30, y: ey - half - 14))
            p.addLine(to: CGPoint(x: ex, y: ey + half))
            p.addQuadCurve(to: CGPoint(x: front, y: cy + half), control: CGPoint(x: front + 30, y: ey + half - 14))
            p.closeSubpath()
            c.fill(p, with: .color(rgb(0xF8EBC6)))
            c.fill(p, with: .color(.red.opacity(min(0.55, max(0, strain - 0.6)))))      // 赤くなったら破れそう
            c.stroke(p, with: .color(rgb(0xCDB270)), lineWidth: 1.5)
        }
    }
}
