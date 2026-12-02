import SwiftUI

// キー1つ。Shift を押すと、上の字が真ん中へ、素の字が右下へ入れ替わる。
struct KeyCap: View {
    let key: Key
    let theme: Theme
    @ObservedObject var state: KeyState

    var size = KeySize()
    private var k: CGFloat { size.k }
    private var width: CGFloat { size.uw * key.width + size.gap * (key.width - 1) }
    private var down: Bool { state.down.contains(key.id) || (key.id == 56 || key.id == 60) && state.shift }
    private var focused: Bool {
        guard let f = state.focus, let loc = locate(f) else { return false }
        return loc.code == key.id || (loc.shifted && shiftCodes.contains(key.id))
    }
    private var tint: Color { theme.color(kind(of: state.shift ? key.shift : key.base)) }

    var body: some View {
        ZStack {
            cap
            if key.id == arrowPair { arrows } else if key.isMod { modLabel } else { glyphs }
        }
        .frame(width: width, height: size.uh)
        .scaleEffect(down ? 0.93 : 1)
    }

    private var lit: Bool { down || focused }

    private var cap: some View {
        let shape = RoundedRectangle(cornerRadius: Metric.radius * k, style: .continuous)
        let glowColor = key.isMod ? theme.hue(0) : tint
        return shape
            .fill(theme.capFill)
            .overlay(shape.fill(glowColor.opacity(lit ? 0.32 : 0)))
            // 上半分の照り返し(ガラスの厚み)
            .overlay(shape.fill(LinearGradient(colors: [.white.opacity(theme.dark ? 0.10 : 0.5), .clear],
                                               startPoint: .top, endPoint: .center)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [lit ? glowColor : theme.capEdgeTop, theme.capEdgeBottom],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: lit ? 1.6 : 1))
            .overlay(lastRing)
    }

    // 最後に押したキーには細い輪を残す
    @ViewBuilder private var lastRing: some View {
        if state.last == key.id && !down {
            RoundedRectangle(cornerRadius: (Metric.radius - 3) * k, style: .continuous)
                .strokeBorder(theme.color(kind(of: state.lastShift ? key.shift : key.base)).opacity(0.6), lineWidth: 1)
                .padding(4)
        }
    }

    private func font(_ s: String) -> Font {
        kind(of: s) == .letter
            ? .system(size: Metric.baseFont * k, weight: .medium, design: .rounded)
            : .system(size: Metric.baseFont * k, weight: .semibold, design: .monospaced)
    }

    private var glyphs: some View {
        let sh = state.shift
        let corner = CGSize(width: size.uw * 0.26, height: size.uh * 0.24)
        let small = Metric.smallScale
        return ZStack {
            // Shift の字: ふだんは左上に小さく
            // (文字キーは大文字になるだけなので、ふだんは出さない)
            Text(key.shift).font(font(key.shift))
                .foregroundStyle(theme.color(kind(of: key.shift)).opacity(sh ? 1 : (isLetter ? 0 : 0.75)))
                .scaleEffect(sh ? 1 : small)
                .offset(sh ? .zero : CGSize(width: -corner.width, height: -corner.height))
            // 素の字: Shift 中は右下に小さく
            Text(key.base).font(font(key.base))
                .foregroundStyle(theme.color(kind(of: key.base)).opacity(sh ? (isLetter ? 0 : 0.55) : 1))
                .scaleEffect(sh ? small : 1)
                .offset(sh ? corner : .zero)
        }
    }
    private var isLetter: Bool { kind(of: key.base) == .letter }

    private var modLabel: some View {
        let lit = (shiftCodes.contains(key.id) && state.shift) || down || focused
        return Text(key.base)
            .font(.system(size: 10.5 * k, weight: .medium, design: .rounded))
            .tracking(0.6)
            .lineLimit(1).minimumScaleFactor(0.7)   // control・command が1キー幅に収まるように
            .foregroundStyle(lit ? theme.ink : theme.sub)
            .frame(maxWidth: .infinity, maxHeight: .infinity,
                   alignment: key.id == 60 || key.id == 36 || key.id == 51 ? .bottomTrailing : .bottomLeading)
            .padding(.horizontal, 7 * k).padding(.vertical, 9 * k)
    }

    private var arrows: some View {
        VStack(spacing: 2) {
            Text("↑").foregroundStyle(state.down.contains(126) ? theme.ink : theme.sub)
            Text("↓").foregroundStyle(state.down.contains(125) ? theme.ink : theme.sub)
        }
        .font(.system(size: 12 * k, weight: .medium))
    }
}
