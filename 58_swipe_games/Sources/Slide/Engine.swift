import Foundation

/// 1つの言語のプログラムと、1行ずつやりとりする
/// 送る: 指の位置(0〜1) 状態(0=離した 1=つかんでいる 2=最初に戻す) 経過秒 / 返る: つまみの位置(0〜1)
final class Engine: @unchecked Sendable {
    private let process = Process(), input = Pipe(), output = Pipe()
    private var reader: UnsafeMutablePointer<FILE>?
    private var x = 0.0
    private let local: Bool

    init(_ cmd: [String]) {
        local = cmd.isEmpty
        if local { return }
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = cmd
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return }
        reader = fdopen(output.fileHandleForReading.fileDescriptor, "r")
    }

    func ask(_ finger: Double, _ state: Int, _ dt: Double) -> Double? {
        if local {
            x = state == 1 ? finger : state == 2 ? 0 : x - x * min(1, 12 * dt)
            return x
        }
        guard let reader else { return nil }
        let line = String(format: "%.5f %d %.5f\n", finger, state, dt)
        do { try input.fileHandleForWriting.write(contentsOf: Data(line.utf8)) } catch { return nil }
        var buf = [CChar](repeating: 0, count: 512)
        while fgets(&buf, 512, reader) != nil {       // 数字でない行(起動時のあいさつ等)は読み飛ばす
            if let v = Double(String(cString: buf).trimmingCharacters(in: .whitespacesAndNewlines)) { return v }
        }
        return nil
    }
}

/// 全言語に同じ指の動きを送り、運べば届くか・途中で離すとどうなるかを表にする
func checkAll() {
    for l in langs {
        let e = Engine(l.cmd), dt = 1 / 60.0
        guard e.ask(0, 2, 0) != nil else { print("✗ \(l.name): 起動しない"); continue }
        let t0 = Date()
        var far = 0.0, half = 0.0
        for i in 0..<240 { far = max(far, e.ask(min(1, Double(i) / 40), i < 180 ? 1 : 0, dt) ?? -1) }
        let ms = Date().timeIntervalSince(t0) / 240 * 1000
        _ = e.ask(0, 2, 0)
        for i in 0..<400 { half = e.ask(min(0.4, Double(i) / 100), i < 60 ? 1 : 0, dt) ?? -1 }
        print("\(far >= 0.999 ? "✓" : "✗") \(l.name): 最大 \(String(format: "%.3f", far))  4割で離す→ \(String(format: "%.3f", half))  応答 \(String(format: "%.2f", ms))ms")
    }
}
