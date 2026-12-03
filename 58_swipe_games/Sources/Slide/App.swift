import SwiftUI

@main
struct SlideApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    init() {
        signal(SIGPIPE, SIG_IGN)
        if CommandLine.arguments.contains("--check") { checkAll(); exit(0) }
        // --games out.png: ミニゲームを自動で遊んで確かめ、途中の絵を撮る
        if let i = CommandLine.arguments.firstIndex(of: "--games"), i + 1 < CommandLine.arguments.count {
            MainActor.assumeIsolated { checkGames(CommandLine.arguments[i + 1]) }
            exit(0)
        }
        // --shot out.png: ウィンドウを開かずに、言語の一覧を撮る
        if let i = CommandLine.arguments.firstIndex(of: "--shot"), i + 1 < CommandLine.arguments.count {
            MainActor.assumeIsolated {
                let r = ImageRenderer(content: LangsView(slots: sample()).background(.white))
                let png = r.nsImage?.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
                try? png?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
            }
            exit(0)
        }
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("スライド") {
            TabView {
                Tab("ミニゲーム", systemImage: "hand.draw") { GameView("best10", newGames) }
                Tab("磁石", systemImage: "circle.dotted.and.circle") { GameView("bestMagnet", magnetGames) }
                Tab("いろんな言語", systemImage: "square.grid.3x2") { LangsView() }
                Tab("支払う", systemImage: "yensign") { PayView() }
                Tab("標準の部品", systemImage: "slider.horizontal.3") { ContentView() }
            }
            .onAppear { NSApp.activate(ignoringOtherApps: true) }
        }
        .windowResizability(.contentSize)
    }
}

/// 撮影用。少しずつ運んだ状態
@MainActor func sample() -> [Slot] {
    langs.indices.map { i in
        let s = Slot(i)
        s.ready = true; s.x = Double(i) / 14; s.done = i == 14
        return s
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

struct ContentView: View {
    @State private var isOn = false
    @State private var volume = 0.5
    @State private var dragging = false
    @State private var stars = 3.0

    var body: some View {
        Form {
            // オンとオフの2択。押しても、つまみを引きずっても切り替わる
            Section("Toggle") {
                Toggle(isOn ? "オン" : "オフ", isOn: $isOn)
                    .toggleStyle(.switch)
                    .controlSize(.large)
            }
            // なめらかに動く。値は引きずっている間ずっと変わり続ける
            Section("Slider") {
                Slider(value: $volume, in: 0...1) { dragging = $0 }
                LabeledContent(dragging ? "つかんでいる" : "離している") {
                    Text(volume, format: .number.precision(.fractionLength(3))).monospacedDigit()
                }
            }
            // step を付けると、目盛りに吸いつく
            Section("Slider(step: 1)") {
                Slider(value: $stars, in: 0...5, step: 1)
                LabeledContent("値") { Text("\(Int(stars))").monospacedDigit() }
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 400)
    }
}
