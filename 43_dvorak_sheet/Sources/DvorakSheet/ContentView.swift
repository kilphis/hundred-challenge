import SwiftUI

struct RootView: View {
    @AppStorage(themeKey) private var themeRaw = Theme.night.rawValue
    @AppStorage(Part.header.storageKey) private var header = true
    @AppStorage(Part.themes.storageKey) private var themes = true
    @AppStorage(Part.now.storageKey) private var now = true
    @AppStorage(Part.symbols.storageKey) private var symbols = true
    @AppStorage(pinnedKey) private var pinned = false
    @StateObject private var state = KeyState()
    @State private var natural = CGSize(width: 1100, height: 700)   // 縮尺1のときの中身の大きさ

    var body: some View {
        let theme = Theme(rawValue: themeRaw) ?? .night
        // 中身は縮尺1で組み、窓の大きさに合わせて縦横同じ比率で拡大・縮小する
        let show: Set<Part?> = [header ? .header : nil, themes ? .themes : nil, now ? .now : nil, symbols ? .symbols : nil]
        GeometryReader { geo in
            if show.compactMap({ $0 }).isEmpty {
                // キーボードだけ: 板も外し、キーを窓いっぱいに伸ばす
                Board(theme: theme, state: state, size: .fill(geo.size.width, geo.size.height))
                    .frame(width: geo.size.width, height: geo.size.height)
            } else {
            let k = min(geo.size.width / natural.width, geo.size.height / natural.height)
            Sheet(theme: theme, state: state,
                  show: show,
                  pick: { themeRaw = $0.rawValue }, backdrop: false)
                .fixedSize()
                .onGeometryChange(for: CGSize.self) { $0.size } action: { natural = $0 }
                .scaleEffect(k)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .frame(minWidth: 360, minHeight: 160)
        .background(Backdrop(theme: theme))
        .onAppear {
            state.start()
            DispatchQueue.main.async { applyPin(pinned); hideWindowButtons() }   // 窓ができてから
        }
        .onChange(of: pinned) { _, v in applyPin(v) }
    }
}

// 左上の 閉じる・しまう・全画面 の3つの丸を隠す。閉じるのは ⌘W / ⌘Q。
// タイトルバーが無いので、窓は背景のどこをつかんでも動かせるようにする
@MainActor func hideWindowButtons() {
    for w in NSApp.windows where w.isVisible {
        for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            w.standardWindowButton(b)?.isHidden = true
        }
        w.isMovableByWindowBackground = true
    }
}

// 最前面に固定: 窓の段を floating にすると、他のアプリを前にしても上に残る
@MainActor func applyPin(_ on: Bool) {
    for w in NSApp.windows where w.isVisible || w.isMiniaturized { w.level = on ? .floating : .normal }
}

struct Sheet: View {
    let theme: Theme
    @ObservedObject var state: KeyState
    var show: Set<Part?> = Set(Part.allCases)
    var pick: (Theme) -> Void = { _ in }
    var backdrop = true   // 画像書き出しでは自分で背景を持つ。窓では RootView が窓いっぱいに敷く

    private func on(_ p: Part) -> Bool { show.contains(p) }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if on(.header) || on(.themes) { header }
            board
            if on(.now) || on(.symbols) {
                HStack(spacing: 20) {
                    if on(.now) { NowPanel(theme: theme, state: state) }
                    if on(.symbols) { SymbolStrip(theme: theme, state: state) }
                }
            }
        }
        .padding(36)
        .background { if backdrop { Backdrop(theme: theme) } }
        .preferredColorScheme(theme.dark ? .dark : .light)
    }

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            if on(.header) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("PROGRAMMER")
                        .font(.system(size: 12, weight: .regular, design: .serif)).tracking(9)
                        .foregroundStyle(theme.accentText)
                    Text("Dvorak")
                        .font(.system(size: 46, weight: .bold, design: .serif)).tracking(-1)
                        .foregroundStyle(theme.ink)
                }
                Text(state.shift ? "⇧ Shift の段" : "素の段 — ⇧ を押すと上の字に")
                    .font(.system(size: 12, weight: .medium, design: .rounded)).tracking(1.5)
                    .foregroundStyle(state.shift ? theme.accentText : theme.sub)
                    .padding(.leading, 18)
            }
            Spacer()
            if on(.themes) { themePicker }
        }
    }

    private var themePicker: some View {
        HStack(spacing: 4) {
            ForEach(Theme.allCases) { t in
                Button { pick(t) } label: {
                    HStack(spacing: 6) {
                        Circle().fill(t.hue(0, s: 0.7, b: t.dark ? 1 : 0.8)).frame(width: 8, height: 8)
                        Text(t.label).font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .foregroundStyle(t == theme ? theme.ink : theme.sub)
                    .background(Capsule().fill(t == theme ? theme.capFill.opacity(2) : .clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glass(theme, radius: 20)
        .padding(.trailing, 24)   // 右上の ⋯ と重ならないように
    }

    private var board: some View {
        Board(theme: theme, state: state).padding(22).glass(theme, radius: 28)
    }
}

struct Board: View {
    let theme: Theme
    @ObservedObject var state: KeyState
    var size = KeySize()
    var body: some View {
        VStack(alignment: .leading, spacing: size.gap) {
            ForEach(Array(keyboard.enumerated()), id: \.offset) { _, row in
                HStack(spacing: size.gap) {
                    ForEach(row) { k in KeyCap(key: k, theme: theme, state: state, size: size) }
                }
            }
        }
    }
}
