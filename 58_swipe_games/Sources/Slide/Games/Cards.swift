import SwiftUI

/// トランプ: カードをはじいて、3人の前で止める
final class Cards: Game {
    struct Card { var p: CGPoint, v = CGVector.zero, angle = 0.0, spin = 0.0, fade = 1.0 }
    let deck = CGPoint(x: 380, y: 392), reach = 100.0, drag = 6.0, near = 64.0      // 滑る距離 = 速さ ÷ drag
    let seats = [CGPoint(x: 145, y: 250), CGPoint(x: 325, y: 128), CGPoint(x: 630, y: 160)]
    var dealt = [false, false, false], held: Card?, sliding: [Card] = [], lying: [Card] = [], missed: [Card] = []

    init() { super.init("トランプ", "カードをはじいて、3人の前で止める") }

    override func touch(_ p: CGPoint, began: Bool) {
        if began { held = hypot(p.x - deck.x, p.y - deck.y) < 80 ? Card(p: p) : nil }
        held?.p = p
        if held != nil && hypot(p.x - deck.x, p.y - deck.y) > reach { toss() }       // 手が届くのはここまで
    }

    override func release() {
        if hypot(velocity.dx, velocity.dy) > 250 { toss() }
        held = nil
    }

    func toss() {
        guard var k = held else { return }
        held = nil
        k.v = velocity
        k.spin = .random(in: 4...9)
        sliding.append(k)
        Sfx.play(.rub); haptic()
    }

    override func step(_ dt: Double) {
        for i in sliding.indices {
            let s = exp(-drag * dt)
            sliding[i].p.x += sliding[i].v.dx * (1 - s) / drag
            sliding[i].p.y += sliding[i].v.dy * (1 - s) / drag
            sliding[i].v.dx *= s; sliding[i].v.dy *= s
            sliding[i].spin *= s
            sliding[i].angle += sliding[i].spin * dt
        }
        for k in sliding where hypot(k.v.dx, k.v.dy) < 30 {
            if let s = seats.indices.first(where: { !dealt[$0] && hypot(seats[$0].x - k.p.x, seats[$0].y - k.p.y) < near }) {
                dealt[s] = true; lying.append(k)
                Sfx.play(.clack); haptic(.levelChange)
            } else { missed.append(k); Sfx.play(.tick) }
        }
        sliding.removeAll { hypot($0.v.dx, $0.v.dy) < 30 }
        for i in missed.indices { missed[i].fade -= dt * 1.5 }
        missed.removeAll { $0.fade <= 0 }
        if dealt.allSatisfy({ $0 }) { cleared = true }
    }

    func card(_ c: GraphicsContext, _ k: Card) {
        var c = c
        c.opacity = k.fade
        c.translateBy(x: k.p.x, y: k.p.y)
        c.rotate(by: .radians(k.angle))
        c.fill(rect(-25, -33, 52, 70, r: 7), with: .color(.black.opacity(0.2)))
        c.fill(rect(-26, -36, 52, 72, r: 7), with: .color(.white))
        c.fill(rect(-21, -31, 42, 62, r: 4), with: .color(rgb(0x3D62A8)))
        c.stroke(rect(-15, -25, 30, 50, r: 3), with: .color(.white.opacity(0.7)), lineWidth: 2)
    }

    override func draw(_ c: inout GraphicsContext) {
        c.fill(rect(0, 0, 760, 460), with: .color(rgb(0x6B4630)))
        c.fill(rect(22, 22, 716, 470, r: 120), with: .color(rgb(0x2E7D5B)))
        for (i, s) in seats.enumerated() {
            let d = hypot(s.x - deck.x, s.y - deck.y), ux = (s.x - deck.x) / d, uy = (s.y - deck.y) / d
            c.drawLayer { l in                                    // 上から見た人
                l.translateBy(x: s.x + ux * 104, y: s.y + uy * 104)
                l.rotate(by: .radians(atan2(uy, ux) + Double.pi / 2))
                l.fill(Path(ellipseIn: CGRect(x: -50, y: -20, width: 100, height: 42)), with: .color([rgb(0xD9785B), rgb(0x5B8FD9), rgb(0xC9A23F)][i]))
                l.fill(circle(0, 2, 25), with: .color(rgb(0x3A2A24)))
            }
            c.fill(circle(s.x, s.y, near), with: .color(.white.opacity(dealt[i] ? 0.3 : 0.1)))
            c.stroke(circle(s.x, s.y, near), with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 2.5, dash: dealt[i] ? [] : [8, 7]))
        }
        for k in 0..<4 { card(c, Card(p: CGPoint(x: deck.x, y: deck.y - Double(k) * 2.5))) }
        for k in missed + lying + sliding { card(c, k) }
        if let held { card(c, held) }
    }
}
