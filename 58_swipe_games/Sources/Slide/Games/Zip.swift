import SwiftUI

/// チャック: 引いて開ける。布をかんだら、少し戻すと外れる
final class Zip: Game {
    let x0 = 80.0, x1 = 680.0, cy = 235.0, tooth = 10.0
    var s = 92.0, last = 0.0, stuck = false
    var snags = [Double.random(in: 240...360), Double.random(in: 450...590)]

    init() { super.init("チャック", "右へ引いて開ける") }

    override func touch(_ p: CGPoint, began: Bool) {
        if began { last = p.x }
        let dx = p.x - last, before = s
        last = p.x
        if stuck && dx > 0 { return }
        s = min(max(s + dx, x0 + 12), x1)
        if let snag = snags.first {
            if stuck && s < snag - 30 {                           // 戻したら外れる
                stuck = false; snags.removeFirst()
                Sfx.play(.clack); haptic()
            } else if !stuck && s >= snag {
                s = snag; stuck = true
                Sfx.play(.thunk); haptic(.levelChange)
            }
        }
        if Int(s / tooth) != Int(before / tooth) { Sfx.play(.tick); haptic() }
        if s >= x1 { haptic(.levelChange); cleared = true }
    }

    /// 開いた口の、中心からの幅
    func open(_ x: Double) -> Double {
        let t = (x - x0) / (s - x0)
        return t <= 0 || t >= 1 ? 0 : min((s - x0) * 0.3, 135) * pow(4 * t * (1 - t), 0.65)
    }

    override func draw(_ c: inout GraphicsContext) {
        c.fill(rect(0, 0, 760, 460), with: .color(rgb(0xF3E9DA)))
        c.fill(rect(36, 46, 688, 384, r: 36), with: .color(rgb(0x35557F)))
        c.stroke(rect(50, 60, 660, 356, r: 26), with: .color(rgb(0xE5B567)), style: StrokeStyle(lineWidth: 2.5, dash: [9, 6]))

        var mouth = Path()
        let xs = Array(stride(from: x0, through: s, by: 4)) + [s]
        mouth.addLines(xs.map { CGPoint(x: $0, y: cy - open($0)) } + xs.reversed().map { CGPoint(x: $0, y: cy + open($0)) })
        mouth.closeSubpath()
        c.fill(mouth, with: .color(rgb(0x1B2A40)))
        c.drawLayer { l in
            l.clip(to: mouth)
            for (i, e) in ["🍬", "🍪", "🍫", "🍩", "🍭", "🍬", "🍪"].enumerated() {
                l.draw(Text(e).font(.system(size: 66)), at: CGPoint(x: 150 + Double(i) * 78, y: cy + (i % 2 == 0 ? 26 : -24)))
            }
        }
        for (k, x) in stride(from: x0, through: x1, by: tooth).enumerated() {
            let o = open(x), up = k % 2 == 0                      // 閉じた所は上下の歯が交互にかみ合う
            if up || o > 0 { c.fill(rect(x - 3, cy - o - 11, 6, 15, r: 2), with: .color(rgb(0xF0D28A))) }
            if !up || o > 0 { c.fill(rect(x - 3, cy + o - 4, 6, 15, r: 2), with: .color(rgb(0xD9B562))) }
        }
        c.fill(rect(s - 20, cy - 21, 40, 42, r: 11), with: .color(rgb(0xC9CED4)))
        c.fill(rect(s - 4, cy - 10, 70, 20, r: 10), with: .color(rgb(0x8F98A2)))
        c.fill(circle(s + 54, cy, 5), with: .color(rgb(0x35557F)))
        if stuck {
            c.draw(Text("かんだ！ 少し戻す").font(.title2.bold()).foregroundStyle(.white), at: CGPoint(x: min(max(s, 150), 610), y: cy - 170 + 20))
        }
    }
}
