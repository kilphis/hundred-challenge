import SwiftUI

@main
struct DvorakSheetApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    init() {
        if let i = CommandLine.arguments.firstIndex(of: "--shot"), i + 1 < CommandLine.arguments.count {
            MainActor.assumeIsolated { shot(CommandLine.arguments[i + 1]) }; exit(0)
        }
        NSApplication.shared.setActivationPolicy(.regular)
    }
    var body: some Scene {
        WindowGroup("Programmer Dvorak") { RootView() }
            .windowResizability(.contentMinSize)
            .defaultSize(width: 1100, height: 700)
            .windowStyle(.hiddenTitleBar)
            .commands { CommandMenu("表示") { PartToggles() } }
    }
}

// swift run で起動すると他のアプリの後ろに窓が出るので、起動完了時に最前面へ出す
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

// 窓を開かずに画像へ書き出す。上: 夜のガラス(素の段、{ を押した状態) / 下: 朝の霧(Shift 中、^ にマウス、キーボードといまの字だけ)
@MainActor func shot(_ path: String) {
    let a = KeyState(); a.down = [20]; a.last = 20
    let b = KeyState(); b.shift = true; b.down = [56]; b.focus = "^"
    let grid = VStack(spacing: 0) {
        Sheet(theme: .night, state: a)
        Sheet(theme: .mist, state: b, show: [.now])
    }
    let r = ImageRenderer(content: grid)
    r.scale = 1
    guard let cg = r.cgImage else { print("描画に失敗"); return }
    let rep = NSBitmapImageRep(cgImage: cg)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    print("書き出し:", path, cg.width, "x", cg.height)
    // キーボードだけで窓を縦長ぎみにしたときの見え方(760x420、縮尺2倍で文字のにじみも見る)
    let small = ImageRenderer(content: Board(theme: .night, state: a, size: .fill(760, 420))
        .frame(width: 760, height: 420).background(Backdrop(theme: .night)))
    small.scale = 2
    if let cg2 = small.cgImage {
        let p2 = path.replacingOccurrences(of: ".png", with: "_small.png")
        try? NSBitmapImageRep(cgImage: cg2).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: p2))
        print("書き出し:", p2)
    }
}
