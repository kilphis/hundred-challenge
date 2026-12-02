import SwiftUI

// 見た目の数値はここに集める。色はすべて色相 h(0〜1)1つから作る。
enum Theme: String, CaseIterable, Identifiable {
    case night, mist
    var id: String { rawValue }
    var label: String {
        switch self {
        case .night: return "夜のガラス"
        case .mist: return "朝の霧"
        }
    }
    var h: Double {             // 基準の色相
        switch self {
        case .night: return 265.0 / 360
        case .mist: return 200.0 / 360
        }
    }
    var dark: Bool { self != .mist }
}
let themeKey = "theme"

extension Theme {
    func hue(_ shift: Double, s: Double = 0.7, b: Double = 0.95, a: Double = 1) -> Color {
        var x = (h + shift / 360).truncatingRemainder(dividingBy: 1)
        if x < 0 { x += 1 }
        return Color(hue: x, saturation: s, brightness: b, opacity: a)
    }
    // 背景のメッシュ 3x3 の色(中央は暗く、四隅に色の溜まり)
    var mesh: [Color] {
        dark ? [hue(-30, s: 0.8, b: 0.35), hue(0, s: 0.7, b: 0.18), hue(40, s: 0.8, b: 0.4),
                hue(10, s: 0.6, b: 0.12), hue(0, s: 0.5, b: 0.07), hue(-20, s: 0.6, b: 0.14),
                hue(60, s: 0.8, b: 0.38), hue(-10, s: 0.7, b: 0.16), hue(-50, s: 0.8, b: 0.42)]
             : [hue(-30, s: 0.35, b: 1), hue(0, s: 0.12, b: 0.98), hue(40, s: 0.3, b: 1),
                hue(10, s: 0.1, b: 0.97), hue(0, s: 0.05, b: 0.99), hue(-20, s: 0.12, b: 0.97),
                hue(60, s: 0.3, b: 1), hue(-10, s: 0.15, b: 0.97), hue(-50, s: 0.35, b: 1)]
    }
    var ink: Color { dark ? .white : Color(white: 0.12) }          // 主な文字
    var sub: Color { dark ? .white.opacity(0.45) : .black.opacity(0.42) }  // 副の文字
    // 分類ごとの色。基準の色相からのずらし幅で決める
    func color(_ k: Kind) -> Color {
        let b = dark ? 1.0 : 0.72
        switch k {
        case .bracket: return hue(0, s: dark ? 0.55 : 0.8, b: b)
        case .op: return hue(-150, s: dark ? 0.5 : 0.8, b: b)
        case .punct: return hue(100, s: dark ? 0.45 : 0.75, b: b)
        case .digit: return hue(160, s: dark ? 0.35 : 0.6, b: b)
        case .letter: return ink.opacity(dark ? 0.85 : 0.8)
        case .mod: return sub
        }
    }
    // キーのガラス: 塗り・縁・上の照り返し
    var capFill: Color { dark ? .white.opacity(0.055) : .white.opacity(0.55) }
    var capEdgeTop: Color { dark ? .white.opacity(0.32) : .white.opacity(0.95) }
    var capEdgeBottom: Color { dark ? .white.opacity(0.04) : .black.opacity(0.08) }
    var plateFill: Color { dark ? .black.opacity(0.28) : .white.opacity(0.35) }
    var accentText: Color { dark ? hue(0, s: 0.45, b: 1) : hue(0, s: 0.75, b: 0.55) }  // 見出しの小さな字
    var vignette: Double { dark ? 0.55 : 0.12 }   // 四隅の暗さ
}

// キーの寸法。ふだんは Metric の値。キーボードだけのときは窓いっぱいに縦横別々に伸ばす
struct KeySize {
    var uw: CGFloat = Metric.unit, uh: CGFloat = Metric.unit   // 1キーの幅・高さ
    var gap: CGFloat = Metric.gap
    var k: CGFloat = 1                                          // 字・角丸・余白の倍率
    // 窓の幅 W・高さ H にキーボード(15キー幅 × 5段)をぴったり収める
    static func fill(_ W: CGFloat, _ H: CGFloat, margin: CGFloat = 6) -> KeySize {
        let base = Metric.unit + Metric.gap
        let k = max(0.3, min((W - 2 * margin) / (15 * base), (H - 2 * margin) / (5 * base)))
        let gap = max(2, Metric.gap * k)
        return KeySize(uw: (W - 2 * margin + gap) / 15 - gap, uh: (H - 2 * margin + gap) / 5 - gap, gap: gap, k: k)
    }
}

// 寸法
enum Metric {
    static let unit: CGFloat = 60        // 1キーの幅
    static let gap: CGFloat = 7
    static let radius: CGFloat = 12
    static let baseFont: CGFloat = 26    // キーの主の字
    static let smallScale: CGFloat = 0.5 // 副の字の縮尺
    // 開きっぱなしで使うので、ぼかし影・光・背景の揺れ・登場アニメは使わない(2026-11-27 重いと報告)。
    // 押したキーは塗りと縁の色だけで示す
}
