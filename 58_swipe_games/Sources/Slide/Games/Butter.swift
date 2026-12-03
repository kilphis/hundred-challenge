import SwiftUI

/// バター: まん中のかたまりをナイフに取り、パン全体へむらなく広げる
final class Butter: Game {
    struct Cell { let x, y: Double; var h: Double }            // h = バターの厚さ。1 がちょうどいい
    let bread = rect(150, 50, 460, 370, r: 70)
    let reach = 40.0, hold = 80.0                              // ナイフの大きさ、乗せられる量
    var cells: [Cell] = [], load = 0.0, at = CGPoint(x: 660, y: 330), tilt = 0.0, moved = 0.0

    init() {
        super.init("バター", "まん中のバターを、パン全体にむらなく塗る")
        for y in stride(from: 60.0, to: 420, by: 20) {
            for x in stride(from: 160.0, to: 610, by: 20) where bread.contains(CGPoint(x: x, y: y)) { cells.append(Cell(x: x, y: y, h: 0)) }
        }
        let lump = cells.indices.filter { hypot(cells[$0].x - 380, cells[$0].y - 235) < 48 }
        for i in lump { cells[i].h = Double(cells.count) * 1.15 / Double(lump.count) }
    }

    var even: Double { Double(cells.filter { $0.h > 0.4 && $0.h < 2.5 }.count) / Double(cells.count) }

    override func touch(_ p: CGPoint, began: Bool) {
        if began { at = p }
        let d = hypot(p.x - at.x, p.y - at.y), n = max(1, Int(d / 10))
        if d < 2 { return }
        for k in 1...n {
            let t = Double(k) / Double(n)
            spread(at.x + (p.x - at.x) * t, at.y + (p.y - at.y) * t)
        }
        tilt += ((p.x - at.x) * 0.02 - tilt) * 0.3
        at = p
        moved += d
        if moved > 50 { moved = 0; Sfx.play(.rub, 0.35); haptic() }
        if even > 0.95 { cleared = true; haptic(.levelChange) }
    }

    /// 刃の下をならす。余ったぶんはナイフに乗り、足りない所へ塗られる(バターの総量は変わらない)
    func spread(_ x: Double, _ y: Double) {
        let under = cells.indices.filter { hypot(cells[$0].x - x, cells[$0].y - y) < reach }
        if under.isEmpty { return }
        let n = Double(under.count), all = load + under.reduce(0) { $0 + cells[$1].h }
        load = min(hold, all - min(all / (n + 6), 1) * n)
        for i in under { cells[i].h = (all - load) / n }
    }

    override func draw(_ c: inout GraphicsContext) {
        c.fill(rect(0, 0, 760, 460), with: .color(rgb(0xCFE0EA)))
        c.fill(rect(134, 34, 492, 402, r: 84), with: .color(rgb(0xB5763A)))
        c.fill(bread, with: .color(rgb(0xF2D6A2)))
        for k in 0..<70 { c.fill(circle(180 + Double(k * 97 % 400), 80 + Double(k * 61 % 310), 2.5), with: .color(rgb(0xDDB878))) }
        c.drawLayer { l in
            l.clip(to: bread)
            l.addFilter(.blur(radius: 7))
            for k in cells where k.h > 0.04 { l.fill(rect(k.x - 11, k.y - 11, 22, 22), with: .color(rgb(0xFFDD55).opacity(min(0.95, k.h * 0.8)))) }
            for k in cells where k.h > 1.5 { l.fill(rect(k.x - 10, k.y - 14, 20, 20), with: .color(rgb(0xFFF6C4).opacity(min(1, k.h * 0.2)))) }
        }
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .radians(0.5 + tilt))
        c.fill(rect(-18, -46, 36, 130, r: 18), with: .color(rgb(0xDDE3E8)))
        c.fill(rect(-11, 78, 22, 96, r: 9), with: .color(rgb(0x7A4B2C)))
        let b = load / hold
        if b > 0.03 { c.fill(Path(ellipseIn: CGRect(x: -16 * b, y: -20 - 24 * b, width: 32 * b, height: 70 * b)), with: .color(rgb(0xFFE373))) }
    }
}
