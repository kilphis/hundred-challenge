import SwiftUI

/// 本棚: 散らばった本を右端へ寄せて並べる
final class Shelf: Game {
    struct Book { var x: Double; let w, h: Double; let color: Color }
    let right = 730.0, floors = [148.0, 293, 438]
    var rows: [[Book]], last = CGPoint.zero, touching = 0

    init() {
        let colors = [0xD9534F, 0xF0A04B, 0x4F8FC0, 0x5BA37A, 0x8C6BB1, 0xE8D8B0, 0x34506B].map(rgb)
        rows = (0..<3).map { _ in
            var x = 70.0
            return (0..<8).map { _ in
                x += Double.random(in: 14...42)
                let b = Book(x: x, w: Double.random(in: 24...44), h: Double.random(in: 84...116), color: colors.randomElement()!)
                x += b.w
                return b
            }
        }
        super.init("本棚", "本を右へ寄せて、すき間をなくす")
    }

    func row(_ y: Double) -> Int { y < 153 ? 0 : y < 298 ? 1 : 2 }
    func gap(_ r: Int, _ i: Int) -> Double {
        (i + 1 < rows[r].count ? rows[r][i + 1].x : right) - rows[r][i].x - rows[r][i].w
    }

    override func touch(_ p: CGPoint, began: Bool) {
        let r = row(p.y), from = last.x, same = row(last.y) == r
        last = p
        if began || !same || p.x <= from { return }
        guard let i = rows[r].firstIndex(where: { $0.x + $0.w > from && $0.x < p.x }) else { return }
        rows[r][i].x = rows[r][i].x <= from ? rows[r][i].x + p.x - from : p.x     // つかんだ本ごと動く / 指が当たって押す
        for k in i..<rows[r].count - 1 { rows[r][k + 1].x = max(rows[r][k + 1].x, rows[r][k].x + rows[r][k].w) }
        var wall = right
        for k in rows[r].indices.reversed() { rows[r][k].x = min(rows[r][k].x, wall - rows[r][k].w); wall = rows[r][k].x }

        let n = (0..<3).reduce(0) { s, r in s + rows[r].indices.filter { gap(r, $0) < 0.5 }.count }
        if n > touching { Sfx.play(.clack, 0.8); haptic() }       // 本どうしが当たった
        touching = n
        if n == 24 { haptic(.levelChange); cleared = true }
    }

    override func draw(_ c: inout GraphicsContext) {
        c.fill(rect(0, 0, 760, 460), with: .color(rgb(0x7A5233)))
        for r in 0..<3 {
            let f = floors[r]
            c.fill(rect(30, f - 130, 700, 130), with: .color(rgb(0x4E3320)))
            for (i, b) in rows[r].enumerated() {
                var k = c                                         // 右にすき間があると、その分もたれる
                k.translateBy(x: b.x + b.w, y: f)
                k.rotate(by: .radians(min(gap(r, i) / b.h, 0.2)))
                k.fill(rect(-b.w + 0.5, -b.h, b.w - 1, b.h, r: 3), with: .color(b.color))
                k.fill(rect(-b.w + 0.5, -b.h + 14, b.w - 1, 5), with: .color(.white.opacity(0.45)))
                k.fill(rect(-b.w + 0.5, -20, b.w - 1, 5), with: .color(.white.opacity(0.45)))
            }
        }
    }
}
