import Foundation

/// 回転・傾きを直したあとの OCR 1行。座標の単位は「画像の高さ = 1」。
/// 読む向きが +x、行が進む向きが +y になるように回してある。
struct Cell {
    var text: String
    var cx: Double
    var cy: Double
    var w: Double
    var h: Double
    var quad: Quad
    var left: Double { cx - w / 2 }
    var right: Double { cx + w / 2 }
}

enum Layout {
    /// レシートが横向き・斜めに写っていても、読む向きを +x に揃えた Cell にする。
    static func cells(_ ocr: OCRResult) -> [Cell] {
        let a = ocr.aspect
        func px(_ p: Pt) -> (Double, Double) { (p.x * a, p.y) }

        // 1) 各行の「読む向き」(左上→右上) の角度。長い行ほど当てになる。
        var votes: [(angle: Double, weight: Double)] = []
        for l in ocr.lines where l.quad.count == 4 {
            let (x0, y0) = px(l.quad[0]), (x1, y1) = px(l.quad[1])
            let len = hypot(x1 - x0, y1 - y0)
            if len > 0.03 { votes.append((atan2(y1 - y0, x1 - x0), len)) }
        }
        let theta = dominantAngle(votes)
        let (c, s) = (cos(theta), sin(theta))

        // 2) 全体を -theta 回す。
        return ocr.lines.compactMap { l in
            guard l.quad.count == 4 else { return nil }
            let pts = l.quad.map { p -> (Double, Double) in
                let (x, y) = px(p)
                return (x * c + y * s, -x * s + y * c)
            }
            let cx = pts.map(\.0).reduce(0, +) / 4
            let cy = pts.map(\.1).reduce(0, +) / 4
            let w = hypot(pts[1].0 - pts[0].0, pts[1].1 - pts[0].1)
            let h = hypot(pts[3].0 - pts[0].0, pts[3].1 - pts[0].1)
            return Cell(text: l.text, cx: cx, cy: cy, w: w, h: h, quad: l.quad)
        }
    }

    /// 90° 単位の向き(最頻)+ 残りの傾き(中央値)。
    private static func dominantAngle(_ v: [(angle: Double, weight: Double)]) -> Double {
        guard !v.isEmpty else { return 0 }
        let q = Double.pi / 2
        var bucket: [Int: Double] = [:]
        for x in v { bucket[Int((x.angle / q).rounded()), default: 0] += x.weight }
        let k = bucket.max { $0.value < $1.value }!.key
        let resid = v.filter { Int(($0.angle / q).rounded()) == k }
            .map { (angle: $0.angle - Double(k) * q, weight: $0.weight) }
            .sorted { $0.angle < $1.angle }
        let half = resid.reduce(0) { $0 + $1.weight } / 2
        var acc = 0.0
        for r in resid { acc += r.weight; if acc >= half { return Double(k) * q + r.angle } }
        return Double(k) * q
    }

    /// 同じ高さの Cell を1行にまとめる(左から右へ)。
    static func rows(_ cells: [Cell]) -> [[Cell]] {
        var rows: [[Cell]] = []
        var rowY: [Double] = []
        var rowH: [Double] = []
        for c in cells.sorted(by: { $0.cy < $1.cy }) {
            if let i = rows.indices.last, abs(c.cy - rowY[i]) < 0.5 * min(c.h, rowH[i]) {
                rows[i].append(c)
                rowY[i] = rows[i].map(\.cy).reduce(0, +) / Double(rows[i].count)
                rowH[i] = min(rowH[i], c.h)
            } else {
                rows.append([c]); rowY.append(c.cy); rowH.append(c.h)
            }
        }
        return rows.map { $0.sorted { $0.cx < $1.cx } }
    }
}
