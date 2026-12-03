import SwiftUI

let gravity = 1400.0

/// レールから吊られて揺れる磁石。磁石のゲーム全部で使う
struct Crane {
    var lo = 40.0, hi = 720.0               // 動ける範囲
    var rope = 130.0, calm = 2.2            // ひもの長さ、揺れの収まりやすさ
    var target = 140.0, x = 140.0, v = 0.0, angle = 0.0, spin = 0.0

    var arm: Double { rope + 52 }
    var tip: CGPoint { CGPoint(x: x + arm * sin(angle), y: 34 + arm * cos(angle)) }
    var tipV: CGVector { CGVector(dx: v + arm * cos(angle) * spin, dy: -arm * sin(angle) * spin) }

    mutating func pull(_ to: Double) { target = min(max(to, lo), hi) }

    mutating func step(_ dt: Double) {
        let a = min(max((target - x) * 40 - v * 12.6, -5000), 5000)
        v += a * dt
        x += v * dt
        spin += (-gravity * sin(angle) / rope - a * cos(angle) / rope - spin * calm) * dt
        angle = min(max(angle + spin * dt, -1.35), 1.35)
        if abs(angle) >= 1.35 { spin = 0 }
    }

    func draw(_ c: GraphicsContext, on: Bool = true) {
        var c = c
        c.fill(rect(lo - 22, 18, hi - lo + 44, 10, r: 5), with: .color(rgb(0x8A99A6)))
        c.translateBy(x: x, y: 24)
        c.fill(rect(-26, -10, 52, 20, r: 6), with: .color(rgb(0x4A5763)))
        c.translateBy(x: 0, y: 10)
        c.rotate(by: .radians(-angle))
        c.fill(rect(-1.5, 0, 3, rope - 8), with: .color(rgb(0x4A5763)))
        var u = Path()                      // U字の磁石
        u.move(to: CGPoint(x: -20, y: rope + 34))
        u.addLine(to: CGPoint(x: -20, y: rope + 12))
        u.addArc(center: CGPoint(x: 0, y: rope + 12), radius: 20, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        u.addLine(to: CGPoint(x: 20, y: rope + 34))
        c.stroke(u, with: .color(on ? rgb(0xD8433B) : rgb(0x9AA4AD)), lineWidth: 15)
        for s in [-27.5, 12.5] { c.fill(rect(s, rope + 30, 15, 12), with: .color(.white)) }
    }
}

/// 球を受けるカップ
struct Cup {
    enum Hit { case none, inside, edge }
    static let rim = 372.0
    var x: Double, w: Double

    func hit(_ before: Double, _ p: CGPoint) -> Hit {
        if before >= Cup.rim || p.y < Cup.rim { return .none }
        let off = abs(p.x - x)
        return off < w / 2 - 6 ? .inside : off < w / 2 + 16 ? .edge : .none
    }

    /// 奥 → 球 → 手前の順に描く
    func draw(_ c: GraphicsContext, ball: CGPoint) {
        var s = Path()
        s.addLines([CGPoint(x: x - w / 2, y: Cup.rim), CGPoint(x: x + w / 2, y: Cup.rim), CGPoint(x: x + w / 2 - 10, y: 440), CGPoint(x: x - w / 2 + 10, y: 440)])
        s.closeSubpath()
        c.fill(s, with: .color(rgb(0x2F7FB8).opacity(0.35)))
        c.fill(circle(ball.x, ball.y, 16), with: .radialGradient(Gradient(colors: [.white, rgb(0x5E6B76)]),
               center: CGPoint(x: ball.x - 5, y: ball.y - 6), startRadius: 1, endRadius: 22))
        c.fill(s, with: .color(rgb(0x2F7FB8).opacity(0.45)))
        c.fill(rect(x - w / 2 - 4, Cup.rim - 4, w + 8, 8, r: 4), with: .color(rgb(0x2F7FB8)))
    }
}

func fall(_ p: inout CGPoint, _ v: inout CGVector, _ dt: Double) {
    v.dy += gravity * dt
    p.x += v.dx * dt
    p.y += v.dy * dt
}

/// 背景と、あと何回かの丸
func room(_ c: GraphicsContext, done: Int, of n: Int) {
    c.fill(rect(0, 0, 760, 460), with: .color(rgb(0xE9EEF2)))
    c.fill(rect(0, 440, 760, 20), with: .color(rgb(0xB8C4CE)))
    for k in 0..<n { c.fill(circle(728 - Double(n - 1 - k) * 22, 56, 7), with: .color(k < done ? rgb(0x2FA866) : rgb(0xC6D0D8))) }
}
