import SwiftUI

/// りんご: 線に沿って、指を離さずに皮をむく。外れると切れて最初から
final class Apple: Game {
    let cx = 380.0, cy = 250.0, r = 172.0
    let path: [CGPoint]
    var at = 0, knife = CGPoint.zero, cutting = false, clock = 0.0
    var fall = 1.0, fallen = 0, fallFrom = CGPoint.zero      // 切れて落ちる皮

    init() {
        var p: [CGPoint] = []
        for i in 0...600 {
            let u = Double(i) / 600, y = 250 - 150 + 300 * u
            let w = sqrt(max(0, 172 * 172 - pow(y - 250, 2))) * 0.86
            p.append(CGPoint(x: 380 - w * cos(.pi * 5 * u), y: y))
        }
        path = p
        super.init("りんご", "皮を切らさず、上から下まで一気にむく")
        knife = p[0]
    }

    func far(_ p: CGPoint, _ i: Int) -> Double { hypot(p.x - path[i].x, p.y - path[i].y) }

    override func touch(_ p: CGPoint, began: Bool) {
        if began {
            cutting = far(p, 0) < 60
            knife = p
            return
        }
        if !cutting { return }
        let from = knife, d = hypot(p.x - from.x, p.y - from.y), before = at
        for k in 1...max(1, Int(d / 8)) {
            let t = Double(k) / Double(max(1, Int(d / 8)))
            let q = CGPoint(x: from.x + (p.x - from.x) * t, y: from.y + (p.y - from.y) * t)
            while at < 600 && far(q, at + 1) < 26 { at += 1 }
            if at < 600 && far(q, at) > 54 { knife = p; snap(); return }
        }
        knife = p
        if at / 12 != before / 12 { Sfx.play(.rub, 0.5); haptic() }
        if at >= 600 { cleared = true; cutting = false; haptic(.levelChange) }
    }

    override func release() { if cutting && !cleared { snap() } }

    func snap() {
        cutting = false
        if at > 15 { fall = 0; fallen = at; fallFrom = knife; Sfx.play(.thunk); haptic(.levelChange) }
        at = 0
    }

    override func step(_ dt: Double) { clock += dt; fall += dt * 1.6 }

    func ribbon(_ c: GraphicsContext, _ p: CGPoint, _ n: Int, _ alpha: Double) {
        var s = Path()
        s.move(to: p)
        for k in 0..<max(1, n / 12) {
            let a = Double(k)
            s.addLine(to: CGPoint(x: p.x + sin(a * 0.45 + clock * 2) * 17 * min(1, a / 6), y: p.y + a * 5))
        }
        c.stroke(s, with: .color(rgb(0xF7E7B5).opacity(alpha)), style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
        c.stroke(s, with: .color(rgb(0xD23B33).opacity(alpha)), style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))
    }

    override func draw(_ c: inout GraphicsContext) {
        c.fill(rect(0, 0, 760, 460), with: .color(rgb(0xDCE9DD)))
        let body = circle(cx, cy, r)
        c.fill(Path(ellipseIn: CGRect(x: cx - 150, y: 405, width: 300, height: 34)), with: .color(.black.opacity(0.12)))
        c.fill(rect(cx - 5, 44, 10, 50, r: 5), with: .color(rgb(0x6B4A2E)))
        c.fill(Path(ellipseIn: CGRect(x: cx + 6, y: 46, width: 64, height: 26)), with: .color(rgb(0x5BA35B)))
        c.fill(body, with: .radialGradient(Gradient(colors: [rgb(0xEE5B4D), rgb(0xB92A2A)]), center: CGPoint(x: 320, y: 180), startRadius: 10, endRadius: 270))

        var done = Path(), rest = Path()
        done.addLines(Array(path[0...at]))
        rest.addLines(Array(path[at...]))
        if cleared { c.fill(body, with: .color(rgb(0xF9EDC0))) } else {
            c.drawLayer { l in
                l.clip(to: body)
                if at > 0 { l.stroke(done, with: .color(rgb(0xF9EDC0)), style: StrokeStyle(lineWidth: 62, lineCap: .round, lineJoin: .round)) }
            }
            c.stroke(rest, with: .color(.white.opacity(0.65)), style: StrokeStyle(lineWidth: 3, dash: [8, 8]))
            if !cutting { c.fill(circle(path[0].x, path[0].y, 13 + 3 * sin(clock * 5)), with: .color(.white)) }
        }
        if fall < 1 { ribbon(c, CGPoint(x: fallFrom.x, y: fallFrom.y + 420 * fall * fall), fallen, 1 - fall) }
        if cutting { ribbon(c, knife, at, 1) }
        if fall < 1.6 && !cutting && fallen > 0 { c.draw(Text("切れた！").font(.title.bold()).foregroundStyle(rgb(0xB92A2A)), at: CGPoint(x: 640, y: 80)) }

        c.translateBy(x: knife.x, y: knife.y)
        c.rotate(by: .degrees(28))
        c.fill(rect(-6, -11, 96, 18, r: 8), with: .color(rgb(0xD5DCE2)))
        c.fill(rect(88, -12, 80, 21, r: 8), with: .color(rgb(0x4B3A31)))
    }
}
