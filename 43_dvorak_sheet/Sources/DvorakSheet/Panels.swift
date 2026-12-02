import SwiftUI

// 「いまの字」: 押したキー、または早見の帯でマウスを乗せた字を大きく見せる
struct NowPanel: View {
    let theme: Theme
    @ObservedObject var state: KeyState

    private var shown: (glyph: String, code: Int, shifted: Bool)? {
        if let f = state.focus, let l = locate(f) { return (f, l.code, l.shifted) }
        guard let c = state.last, let k = keyboard.joined().first(where: { $0.id == c }), !k.isMod else { return nil }
        return (state.lastShift ? k.shift : k.base, c, state.lastShift)
    }

    var body: some View {
        HStack(spacing: 22) {
            let g = shown
            let c = theme.color(kind(of: g?.glyph ?? "a"))
            Text(g?.glyph ?? "⌨︎")
                .font(.system(size: 64, weight: .semibold, design: .monospaced))
                .foregroundStyle(g == nil ? theme.sub : c)
                .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 8) {
                Text(g == nil ? "キーを押すか、記号にマウスを" : kind(of: g!.glyph).label.uppercased())
                    .font(.system(size: 11, weight: .semibold)).tracking(3)
                    .foregroundStyle(theme.sub)
                if let g {
                    HStack(spacing: 6) {
                        if g.shifted { chip("⇧ Shift"); Text("+").foregroundStyle(theme.sub) }
                        chip("QWERTY の \(qwertyName[g.code] ?? "?")")
                    }
                } else {
                    Text("その字がどこにあるかを出します").font(.system(size: 13)).foregroundStyle(theme.sub)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(22)
        .frame(width: 380, height: 140)
        .glass(theme)
    }

    private func chip(_ s: String) -> some View {
        Text(s).font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(theme.ink)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(theme.capFill))
            .overlay(Capsule().strokeBorder(theme.capEdgeTop.opacity(0.5), lineWidth: 1))
    }
}

// 記号の早見: 分類ごとに並べ、マウスを乗せるとキーボードの場所が光る
struct SymbolStrip: View {
    let theme: Theme
    @ObservedObject var state: KeyState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(symbolGroups, id: \.0.label) { kind, syms in
                HStack(spacing: 6) {
                    Circle().fill(theme.color(kind)).frame(width: 7, height: 7)
                    Text(kind.label).font(.system(size: 11, weight: .semibold)).tracking(2)
                        .foregroundStyle(theme.sub).frame(width: 96, alignment: .leading)
                    ForEach(syms, id: \.self) { s in cell(s, theme.color(kind)) }
                }
            }
        }
        .padding(.horizontal, 22).padding(.vertical, 16)
        .frame(height: 140)
        .glass(theme)
    }

    private func cell(_ s: String, _ c: Color) -> some View {
        let on = state.focus == s
        return Text(s)
            .font(.system(size: 15, weight: .semibold, design: .monospaced))
            .foregroundStyle(c)
            .frame(width: 30, height: 30)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? c.opacity(0.25) : theme.capFill))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(on ? c : theme.capEdgeTop.opacity(0.4), lineWidth: 1))
            .scaleEffect(on ? 1.12 : 1)
            .onHover { inside in
                withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                    if inside { state.focus = s } else if state.focus == s { state.focus = nil }
                }
            }
    }
}
