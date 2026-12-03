import SwiftUI

/// より分け: 押している間だけ磁石がつく。鉄だけ吸い上げて箱へ運ぶ。振り回すとこぼれる
final class Sorting: Game {
    enum State { case floor, flying, held, falling, boxed }
    struct Nut { var p: CGPoint, v = CGVector.zero, state = State.floor, turn = Double.random(in: 0...3) }
    let box = CGRect(x: 590, y: 352, width: 140, height: 88)
    let most = 4, tooFast = 800.0           // 一度に持てる数、これより速く振るとこぼれる(px/秒)
    let slots = [(0.0, 4.0), (-19, 10), (19, 10), (0, 25)]
    var crane = Crane(rope: 200), nuts: [Nut], spill = 0.0
    let glass = (0..<9).map { i in (x: 75 + Double(i) * 52 + .random(in: -14...14), r: Double.random(in: 13...19), hue: Double.random(in: 0.3...0.75)) }

    init() {
        nuts = (0..<8).map { i in Nut(p: CGPoint(x: 70 + Double(i) * 58 + .random(in: -18...18), y: 428)) }
        super.init("より分け", "押して鉄を吸い上げ、箱の上で離す。振り回すとこぼれる")
    }

    var carried: [Int] { nuts.indices.filter { nuts[$0].state == .held } }

    override func touch(_ p: CGPoint, began: Bool) { crane.pull(p.x) }

    override func release() {
        if !carried.isEmpty { Sfx.play(.tick); haptic() }
        for i in nuts.indices where nuts[i].state == .held || nuts[i].state == .flying { drop(i) }
    }

    func drop(_ i: Int) {
        if nuts[i].state == .held { nuts[i].v = crane.tipV }
        nuts[i].state = .falling
    }

    override func step(_ dt: Double) {
        crane.step(dt)
        let tip = crane.tip
        if down && !cleared {
            for i in nuts.indices where nuts[i].state == .floor && abs(nuts[i].p.x - tip.x) < 50 {
                if nuts.filter({ $0.state == .held || $0.state == .flying }).count < most { nuts[i].state = .flying }
            }
        }
        spill -= dt
        if spill < 0, hypot(crane.tipV.dx, crane.tipV.dy) > tooFast, let i = carried.last { drop(i); spill = 0.12; Sfx.play(.tick) }

        for i in nuts.indices {
            switch nuts[i].state {
            case .flying:
                let dx = tip.x - nuts[i].p.x, dy = tip.y - nuts[i].p.y, d = max(1, hypot(dx, dy)), move = min(d, 900 * dt)
                nuts[i].p.x += dx / d * move; nuts[i].p.y += dy / d * move
                if d < 24 { nuts[i].state = .held; Sfx.play(.clack, 0.7); haptic() }
            case .falling:
                let before = nuts[i].p.y
                var p = nuts[i].p, v = nuts[i].v
                fall(&p, &v, dt)
                nuts[i].p = p; nuts[i].v = v
                if before < box.minY && p.y >= box.minY && p.x > box.minX + 4 && p.x < box.maxX - 4 {
                    let n = Double(nuts.filter { $0.state == .boxed }.count)
                    nuts[i].state = .boxed
                    nuts[i].p = CGPoint(x: box.minX + 25 + n.truncatingRemainder(dividingBy: 4) * 30, y: n < 4 ? 426 : 400)
                    Sfx.play(.thunk); haptic(.levelChange)
                } else if p.y > 428 {       // 床に落ちたら、箱の外に転がる
                    nuts[i].p = CGPoint(x: min(max(p.x, 40), box.minX - 30), y: 428)
                    nuts[i].v = .zero; nuts[i].state = .floor
                    Sfx.play(.tick)
                }
            default: break
            }
        }
        for (k, i) in carried.enumerated() { nuts[i].p = CGPoint(x: tip.x + slots[k].0, y: tip.y + slots[k].1) }
        if nuts.allSatisfy({ $0.state == .boxed }) { cleared = true }
    }

    override func draw(_ c: inout GraphicsContext) {
        room(c, done: nuts.filter { $0.state == .boxed }.count, of: nuts.count)
        for g in glass {
            c.fill(circle(g.x, 440 - g.r, g.r), with: .color(Color(hue: g.hue, saturation: 0.45, brightness: 0.9).opacity(0.6)))
            c.fill(circle(g.x - g.r * 0.35, 440 - g.r * 1.4, g.r * 0.25), with: .color(.white.opacity(0.9)))
        }
        crane.draw(c, on: down)
        for n in nuts {                     // 六角ナット
            var s = Path()
            s.addLines((0..<6).map { (k: Int) -> CGPoint in
                let a: Double = Double(k) * 1.0472 + n.turn
                return CGPoint(x: n.p.x + 13 * cos(a), y: n.p.y + 13 * sin(a))
            })
            s.closeSubpath()
            c.fill(s, with: .color(rgb(0x54626F)))
            c.fill(circle(n.p.x, n.p.y, 5), with: .color(rgb(0xE9EEF2)))
        }
        c.fill(Path(box), with: .color(rgb(0xC98A4B).opacity(0.55)))
        c.stroke(Path(box), with: .color(rgb(0x8F5C2A)), lineWidth: 4)
        c.draw(Text("鉄").font(.title2.bold()).foregroundStyle(.white), at: CGPoint(x: box.midX, y: box.midY - 20))
    }
}
