import SwiftUI

/// 積む: 鉄の箱をそっと落として5つ積む。横に流れて落ちると滑り、重心が外れると崩れる
final class Stack: Game {
    struct Box { var p: CGPoint, v = CGVector.zero, turn = 0.0, spin = 0.0 }
    let w = 96.0, h = 44.0, goal = 5, standX = 520.0, standW = 120.0, ground = 424.0
    let skid = 0.1                          // 横の勢いで滑る量
    var crane = Crane(rope: 100), tower: [Double] = [], falling: Box?, debris: [Box] = []

    init() { super.init("積む", "揺れを止めて、箱をまっすぐ5つ積む") }

    var top: Double { ground - Double(tower.count) * h }
    var held: CGPoint { CGPoint(x: crane.tip.x, y: crane.tip.y + 14) }

    override func touch(_ p: CGPoint, began: Bool) { crane.pull(p.x) }

    override func release() {
        if falling != nil || cleared { return }
        falling = Box(p: held, v: crane.tipV)
        Sfx.play(.tick); haptic()
    }

    override func step(_ dt: Double) {
        crane.step(dt)
        debris = debris.map { var d = $0; fall(&d.p, &d.v, dt); d.turn += d.spin * dt; return d }
        debris.removeAll { $0.p.y > 540 }
        guard var f = falling else { return }
        let before = f.p.y + h / 2
        fall(&f.p, &f.v, dt)
        falling = f
        let under = tower.last ?? standX, reach = (w + (tower.isEmpty ? standW : w)) / 2 - 4
        if before <= top + 1 && f.p.y + h / 2 >= top && abs(f.p.x - under) < reach {
            tower.append(f.p.x + f.v.dx * skid)
            falling = nil
            Sfx.play(.clack); haptic(.levelChange)
            settle()
        } else if f.p.y > 520 { falling = nil; Sfx.play(.tick) }
    }

    /// 上に乗っている箱の重心が、下の箱からはみ出たら崩れる
    func settle() {
        for i in tower.indices {
            let up = tower[i...], center = up.reduce(0, +) / Double(up.count)
            let under = i == 0 ? standX : tower[i - 1], half = (i == 0 ? standW : w) / 2
            if abs(center - under) > half {
                let side = center > under ? 1.0 : -1
                for (k, x) in up.enumerated() {
                    debris.append(Box(p: CGPoint(x: x, y: ground - (Double(i + k) + 0.5) * h), v: CGVector(dx: side * (120 + 50 * Double(k)), dy: -60), spin: side * 3))
                }
                tower.removeSubrange(i...)
                Sfx.play(.thunk)
                return
            }
        }
        if tower.count == goal { cleared = true }
    }

    func box(_ c: GraphicsContext, _ p: CGPoint, _ turn: Double = 0) {
        var c = c
        c.translateBy(x: p.x, y: p.y)
        c.rotate(by: .radians(turn))
        c.fill(rect(-w / 2, -h / 2, w, h, r: 5), with: .color(rgb(0x5F7182)))
        c.fill(rect(-w / 2 + 5, -h / 2 + 5, w - 10, h - 10, r: 3), with: .color(rgb(0x8296A8)))
        for x in [-w / 2 + 12, w / 2 - 12] { for y in [-10.0, 10] { c.fill(circle(x, y, 2.5), with: .color(rgb(0x4A5763))) } }
    }

    override func draw(_ c: inout GraphicsContext) {
        room(c, done: tower.count, of: goal)
        c.fill(rect(standX - standW / 2, ground, standW, 18, r: 3), with: .color(rgb(0xC98A4B)))
        for (i, x) in tower.enumerated() { box(c, CGPoint(x: x, y: ground - (Double(i) + 0.5) * h)) }
        for d in debris { box(c, d.p, d.turn) }
        if let falling { box(c, falling.p) } else if !cleared { box(c, held, -crane.angle) }
        crane.draw(c, on: falling == nil)
    }
}
