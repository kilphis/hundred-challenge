import SwiftUI

// キーボード以外の部品の表示・非表示。メニューバーの「表示」と、窓の右上の ⋯ から切り替える。
// 値は UserDefaults に残るので、次に開いても同じ。
enum Part: String, CaseIterable, Identifiable {
    case header, themes, now, symbols
    var id: String { rawValue }
    var label: String {
        switch self {
        case .header: return "見出し"
        case .themes: return "テーマ切替"
        case .now: return "いまの字"
        case .symbols: return "記号の早見"
        }
    }
    var shortcut: KeyEquivalent {
        switch self {
        case .header: return "1"
        case .themes: return "2"
        case .now: return "3"
        case .symbols: return "4"
        }
    }
    var storageKey: String { "show." + rawValue }
}
let pinnedKey = "pinned"

// 4つの切替ぶんの Toggle(メニューバーと ⋯ で同じものを使う)
struct PartToggles: View {
    @AppStorage(Part.header.storageKey) private var header = true
    @AppStorage(Part.themes.storageKey) private var themes = true
    @AppStorage(Part.now.storageKey) private var now = true
    @AppStorage(Part.symbols.storageKey) private var symbols = true
    @AppStorage(themeKey) private var themeRaw = Theme.night.rawValue
    @AppStorage(pinnedKey) private var pinned = false

    var body: some View {
        Toggle("最前面に固定", isOn: $pinned).keyboardShortcut("p")
        Divider()
        Toggle(Part.header.label, isOn: $header).keyboardShortcut(Part.header.shortcut)
        Toggle(Part.themes.label, isOn: $themes).keyboardShortcut(Part.themes.shortcut)
        Toggle(Part.now.label, isOn: $now).keyboardShortcut(Part.now.shortcut)
        Toggle(Part.symbols.label, isOn: $symbols).keyboardShortcut(Part.symbols.shortcut)
        Divider()
        Button(allShown ? "キーボードだけにする" : "すべて表示") {
            let v = !allShown
            header = v; themes = v; now = v; symbols = v
        }
        .keyboardShortcut("0")
        Divider()
        Picker("テーマ", selection: $themeRaw) {
            ForEach(Theme.allCases) { Text($0.label).tag($0.rawValue) }
        }
        Button("テーマを切り替える") {
            let all = Theme.allCases, i = all.firstIndex { $0.rawValue == themeRaw } ?? 0
            themeRaw = all[(i + 1) % all.count].rawValue
        }
        .keyboardShortcut("t")
    }
    private var allShown: Bool { header && themes && now && symbols }
}
