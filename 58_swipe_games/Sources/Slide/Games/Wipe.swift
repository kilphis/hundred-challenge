import SwiftUI

/// 拭き掃除: 窓についた泥はねを拭く。だいたい拭けたら、残りは自然に消える
final class Wipe: Game {
    struct Dirt { let shape: Path; var dots: [CGPoint]; let all: Int; var fade = 1.0 }
    let reach = 42.0, enough = 0.7          // 布の大きさ、どこまで拭けば消えるか
    var dirts: [Dirt] = []
    var path = Path(), at = CGPoint(x: 380, y: 380), tilt = 0.0, moved = 0.0

    init() {
        for (x, y) in [(130.0, 120.0), (380, 90), (630, 130), (160, 330), (400, 290), (620, 340)] {
            let cx = x + .random(in: -35...35), cy = y + .random(in: -25...25)
            var shape = circle(cx, cy, .random(in: 40...58))
            for _ in 0..<9 {                // まわりに飛び散った泥
                let a = Double.random(in: 0...6.28), d = Double.random(in: 35...72)
                shape = shape.union(circle(cx + cos(a) * d, cy + sin(a) * d, .random(in: 6...22)))
            }
            var dots: [CGPoint] = []
            for i in -10...10 { for j in -10...10 {
                let p = CGPoint(x: cx + Double(i) * 10, y: cy + Double(j) * 10)
                if shape.contains(p) { dots.append(p) }
            } }
            dirts.append(Dirt(shape: shape, dots: dots, all: dots.count))
        }
        super.init("拭き掃除", "窓の泥はねを拭き取る")
    }

    override func touch(_ p: CGPoint, began: Bool) {
        if began { path.move(to: p); at = p }
        let d = hypot(p.x - at.x, p.y - at.y), n = max(1, Int(d / 12))
        if d < 3 && !began { return }
        var fresh = false
        for k in 1...n {                    // 速く動かしても、間をとばさず拭く
            let x = at.x + (p.x - at.x) * Double(k) / Double(n), y = at.y + (p.y - at.y) * Double(k) / Double(n)
            for i in dirts.indices {
                let before = dirts[i].dots.count
                dirts[i].dots.removeAll { hypot($0.x - x, $0.y - y) < reach }
                if dirts[i].dots.count < before { fresh = true }
                if !dirts[i].dots.isEmpty && Double(dirts[i].dots.count) < Double(dirts[i].all) * (1 - enough) { dirts[i].dots = [] }
                if before > 0 && dirts[i].dots.isEmpty { Sfx.play(.clack); haptic(.levelChange) }
            }
        }
        path.addLine(to: p)
        tilt += ((p.x - at.x) * 0.02 - tilt) * 0.3
        at = p
        moved += d
        if moved > 45 {                     // 汚れが取れているときだけ手応えがある
            moved = 0
            Sfx.play(.rub, fresh ? 0.9 : 0.15)
            if fresh { haptic() }
        }
        if dirts.allSatisfy({ $0.dots.isEmpty }) { cleared = true }
    }

    override func step(_ dt: Double) {
        for i in dirts.indices where dirts[i].dots.isEmpty { dirts[i].fade = max(0, dirts[i].fade - dt * 5) }
    }

    override func draw(_ c: inout GraphicsContext) {
        let all = rect(0, 0, 760, 460)
        c.fill(all, with: .linearGradient(Gradient(colors: [rgb(0x4AA8E8), rgb(0xCFEFFF)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 340)))
        c.fill(circle(600, 100, 38), with: .color(rgb(0xFFE27A)))
        for (x, y) in [(170.0, 110.0), (400, 160)] {
            for k in 0..<3 { c.fill(circle(x + Double(k) * 32, y - (k == 1 ? 12 : 0), 26), with: .color(.white.opacity(0.9))) }
        }
        c.fill(Path(ellipseIn: CGRect(x: -150, y: 290, width: 640, height: 400)), with: .color(rgb(0x5DB075)))
        c.fill(Path(ellipseIn: CGRect(x: 300, y: 330, width: 700, height: 400)), with: .color(rgb(0x3F9460)))

        c.drawLayer { l in
            for d in dirts where d.fade > 0 { l.fill(d.shape, with: .color(rgb(0x75593B).opacity(0.92 * d.fade))) }
            l.blendMode = .destinationOut
            l.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: reach * 2, lineCap: .round, lineJoin: .round))
        }
        c.stroke(all, with: .color(.white), lineWidth: 20)

        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .radians(tilt))
        c.fill(rect(-48, -34, 96, 72, r: 14), with: .color(.black.opacity(0.15)))
        c.fill(rect(-48, -38, 96, 72, r: 14), with: .color(rgb(0xFFC94D)))
        for x in [-22.0, 0, 22] { c.fill(rect(x - 2, -28, 4, 52, r: 2), with: .color(rgb(0xE8A92C))) }
    }
}
