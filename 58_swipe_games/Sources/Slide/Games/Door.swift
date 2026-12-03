import SwiftUI

/// 引き戸: 右へ閉める。強く当てるとはね返って、すき間があく
final class Door: Game {
    let open = 40.0, shut = 380.0, soft = 480.0               // soft より速く当たるとはね返る(px/秒)
    var x = 40.0, v = 0.0, last = 0.0, held = false, shake = 0.0

    init() { super.init("引き戸", "はね返らないように、ぴったり閉める") }

    override func touch(_ p: CGPoint, began: Bool) {
        if began { held = true; last = p.x }
        if !held { return }
        let before = x
        x = max(open, x + p.x - last)
        v = velocity.dx
        last = p.x
        if Int(x / 30) != Int(before / 30) { Sfx.play(.rub, 0.25); haptic() }
        hit()
    }

    override func release() { if held { v = velocity.dx }; held = false }

    func hit() {
        if x < shut || cleared { return }
        x = shut
        if v > soft {                                         // 手からも離れる
            shake = min(1, v / 1600)
            v = -v * 0.4
            held = false
            Sfx.play(.thunk); haptic(.levelChange)
        } else {
            v = 0; cleared = true
            Sfx.play(.clack); haptic(.levelChange)
        }
    }

    override func step(_ dt: Double) {
        shake *= exp(-9 * dt)
        if held || cleared { return }
        v *= exp(-1.8 * dt)
        x += v * dt
        if x < open { x = open; v = 0 }
        hit()
    }

    func shoji(_ c: GraphicsContext, _ x: Double) {
        c.fill(rect(x, 40, 340, 380), with: .color(rgb(0x8A5A35)))
        c.fill(rect(x + 14, 54, 312, 290), with: .color(rgb(0xFBF6E8)))
        for k in 1..<4 { c.fill(rect(x + 12 + Double(k) * 78, 54, 5, 290), with: .color(rgb(0x8A5A35))) }
        for k in 1..<5 { c.fill(rect(x + 14, 52 + Double(k) * 58, 312, 5), with: .color(rgb(0x8A5A35))) }
    }

    override func draw(_ c: inout GraphicsContext) {
        c.translateBy(x: 7 * shake * sin(shake * 40), y: 0)
        c.fill(rect(-10, 0, 780, 460), with: .color(rgb(0xD8C7A0)))
        c.fill(rect(40, 40, 680, 380), with: .linearGradient(Gradient(colors: [rgb(0x16264A), rgb(0x4A5F8A)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 420)))
        c.fill(circle(610, 120, 34), with: .color(rgb(0xFFF2C4)))
        c.fill(Path(ellipseIn: CGRect(x: 420, y: 330, width: 420, height: 200)).intersection(rect(40, 40, 680, 380)), with: .color(rgb(0x1E3B38)))
        shoji(c, 40)
        var front = c
        front.addFilter(.shadow(color: .black.opacity(0.35), radius: 7, x: 3))
        front.drawLayer { shoji($0, x) }
        c.fill(rect(x + 296, 226, 22, 46, r: 11), with: .color(rgb(0x3E2716)))
        c.stroke(rect(30, 30, 700, 400), with: .color(rgb(0x5C3A20)), lineWidth: 20)
    }
}
