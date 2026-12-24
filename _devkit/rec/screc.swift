// screc — コマンドを起動し、新しく出てきたウィンドウだけを録画する(ScreenCaptureKit。アプリの音も入る)
//   screc --out 出力.mov [--timeout 300] [--fps 60] [--no-audio] -- コマンド 引数...
// 同時に動かせるのは1本だけ(2本動くと両方の一覧取得が返らなくなり、固まる)。
// 止まる条件: ウィンドウが閉じる / Ctrl-C。止まったら起動したコマンド(プロセスグループごと)を終わらせる。
// ビルド: swiftc -O -swift-version 5 -parse-as-library -o screc screc.swift  (rec.sh が自動でやる)
import AVFoundation
import Darwin
import Foundation
import ScreenCaptureKit

func eprint(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

struct Opts {
    var out = ""
    var timeout = 300.0
    var fps = 60
    var audio = true
    var cmd: [String] = []
}

func parse() -> Opts {
    var o = Opts()
    var a = Array(CommandLine.arguments.dropFirst())
    while !a.isEmpty {
        let x = a.removeFirst()
        switch x {
        case "--out": o.out = a.removeFirst()
        case "--timeout": o.timeout = Double(a.removeFirst()) ?? 300
        case "--fps": o.fps = Int(a.removeFirst()) ?? 60
        case "--no-audio": o.audio = false
        case "--": o.cmd = a; a = []
        default: eprint("screc: 知らない引数 \(x)"); exit(2)
        }
    }
    if o.out.isEmpty || o.cmd.isEmpty {
        eprint("使い方: screc --out 出力.mov [--timeout 秒] [--fps 60] [--no-audio] -- コマンド...")
        exit(2)
    }
    return o
}

final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var v = false
    func set() { lock.lock(); v = true; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return v }
}

/// 1本に限る。2本が同時に ScreenCaptureKit を呼ぶと、両方とも一覧取得が返ってこなくなる(2026-12-24 に確認)。
/// ロックはプロセスが死ねば(kill -9 でも)外れる。O_CLOEXEC で起動するアプリには引き継がせない
func takeLock() {
    let path = NSTemporaryDirectory() + "screc.lock"
    let fd = open(path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
    if fd < 0 { return }  // ロックが作れない環境では、そのまま進む
    if flock(fd, LOCK_EX | LOCK_NB) != 0 {
        let pid = (try? String(contentsOfFile: path, encoding: .utf8)) ?? "?"
        eprint("rec: すでに別の録画が動いています(pid \(pid))。そのタブで Ctrl-C を押すか、kill \(pid) で終わらせてから、もう一度どうぞ")
        exit(1)
    }
    ftruncate(fd, 0)
    let me = "\(getpid())"
    _ = me.withCString { write(fd, $0, strlen($0)) }
}

nonisolated(unsafe) var childPid: pid_t = 0
nonisolated(unsafe) var signalSources: [DispatchSourceSignal] = []  // main の中の変数だと解放されて Ctrl-C が効かない
nonisolated(unsafe) var windowFound = false

/// 一覧取得が固まると、待ちループが進まず Ctrl-C も時間切れも効かない。別のキューから起動したアプリごと終わらせる
func forceExit(after sec: Double, onlyIfNoWindow: Bool = false) {
    DispatchQueue.global().asyncAfter(deadline: .now() + sec) {
        if onlyIfNoWindow && windowFound { return }
        if childPid > 0 { kill(-childPid, SIGTERM); usleep(500_000); kill(-childPid, SIGKILL) }
        eprint("rec: 画面収録の応答がないので強制終了しました(録画は保存されていないことがあります)")
        _exit(1)
    }
}

/// 子を自分のプロセスグループで起動(Ctrl-C は screc だけが受ける。録画を閉じてから子を止めるため)
func spawn(_ cmd: [String]) -> pid_t {
    var attr: posix_spawnattr_t?
    posix_spawnattr_init(&attr)
    posix_spawnattr_setflags(&attr, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_SETSIGDEF))
    posix_spawnattr_setpgroup(&attr, 0)
    var sigs: sigset_t = (1 << (UInt32(SIGINT) - 1)) | (1 << (UInt32(SIGTERM) - 1)) | (1 << (UInt32(SIGHUP) - 1))
    posix_spawnattr_setsigdefault(&attr, &sigs)
    var fa: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&fa)
    posix_spawn_file_actions_addopen(&fa, 0, "/dev/null", O_RDONLY, 0)  // 裏のグループが端末を読むと止まるので
    var pid: pid_t = 0
    let argv: [UnsafeMutablePointer<CChar>?] = cmd.map { strdup($0) } + [nil]
    let rc = posix_spawnp(&pid, cmd[0], &fa, &attr, argv, environ)
    if rc != 0 { eprint("起動できません: \(cmd[0]) (\(String(cString: strerror(rc))))"); exit(1) }
    childPid = pid
    return pid
}

func killGroup(_ pid: pid_t) {
    kill(-pid, SIGTERM)
    for _ in 0..<20 {
        var st: Int32 = 0
        if waitpid(pid, &st, WNOHANG) != 0 { break }
        usleep(100_000)
    }
    kill(-pid, SIGKILL)
}

/// root から下のプロセス全部(ウィンドウの持ち主が起動したものかを見る)
func tree(of root: pid_t) -> Set<pid_t> {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/ps")
    p.arguments = ["-Ao", "pid=,ppid="]
    let pipe = Pipe()
    p.standardOutput = pipe
    try? p.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    var kids: [pid_t: [pid_t]] = [:]
    for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
        let f = line.split(separator: " ").compactMap { pid_t($0) }
        if f.count == 2 { kids[f[1], default: []].append(f[0]) }
    }
    var out: Set<pid_t> = [root]
    var stack = [root]
    while let x = stack.popLast() {
        for c in kids[x] ?? [] where !out.contains(c) { out.insert(c); stack.append(c) }
    }
    return out
}

/// 起動前に無かった、ふつうの層の、ある程度大きいウィンドウ。起動したプロセスのもの → 大きいもの の順
func newWindows(before: Set<CGWindowID>, root: pid_t) async -> [SCWindow] {
    guard let c = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true) else { return [] }
    let me = getpid()
    let mine = tree(of: root)
    let ws = c.windows.filter { w in
        guard let app = w.owningApplication, app.processID != me else { return false }
        return !before.contains(w.windowID) && w.windowLayer == 0 && w.frame.width >= 160 && w.frame.height >= 120
    }
    return ws.sorted { a, b in
        let ma = mine.contains(a.owningApplication!.processID), mb = mine.contains(b.owningApplication!.processID)
        if ma != mb { return ma }
        return a.frame.width * a.frame.height > b.frame.width * b.frame.height
    }
}

final class Rec: NSObject, SCStreamDelegate, SCRecordingOutputDelegate, @unchecked Sendable {
    let stop: Flag
    let done = Flag()
    var error: Error?
    init(stop: Flag) { self.stop = stop }
    func stream(_ stream: SCStream, didStopWithError error: Error) { self.error = error; stop.set() }
    func recordingOutputDidFinishRecording(_ r: SCRecordingOutput) { done.set() }
    func recordingOutput(_ r: SCRecordingOutput, didFailWithError error: Error) { self.error = error; stop.set(); done.set() }
}

func sleepMs(_ ms: UInt64) async { try? await Task.sleep(nanoseconds: ms * 1_000_000) }

@main
struct Main {
    static func main() async {
        let o = parse()
        takeLock()
        _ = CGMainDisplayID()  // CoreGraphics の初期化(無いと SCContentFilter で落ちる)
        let stop = Flag()
        signal(SIGINT, SIG_IGN)
        signal(SIGTERM, SIG_IGN)
        signal(SIGHUP, SIG_IGN)  // タブを閉じたときも、起動したアプリを残さない
        signalSources = [SIGINT, SIGTERM, SIGHUP].map { sig -> DispatchSourceSignal in
            let s = DispatchSource.makeSignalSource(signal: sig, queue: .global())
            s.setEventHandler { stop.set(); forceExit(after: 10) }
            s.resume()
            return s
        }

        // 画面収録の許可を先に確かめる
        let before: Set<CGWindowID>
        do {
            let c = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            before = Set(c.windows.map(\.windowID))
        } catch {
            eprint("画面収録の許可がありません。システム設定 > プライバシーとセキュリティ > 画面とシステムオーディオの録音 で、")
            eprint("いま使っているターミナル(VS Code / Ghostty など)を許可して、ターミナルを開き直してください。(\(error.localizedDescription))")
            exit(1)
        }

        let child = spawn(o.cmd)
        eprint("… ウィンドウが出るのを待っています(\(Int(o.timeout))秒まで。Ctrl-C で中止)")
        var childAlive = true
        let t0 = Date()
        var win: SCWindow?
        forceExit(after: o.timeout + 10, onlyIfNoWindow: true)
        while win == nil {
            if stop.isSet { killGroup(child); eprint("中止しました"); exit(130) }
            if childAlive {
                var st: Int32 = 0
                if waitpid(child, &st, WNOHANG) == child {
                    childAlive = false
                    let code = (st & 0x7f) == 0 ? (st >> 8) & 0xff : 128 + (st & 0x7f)
                    if code != 0 { killGroup(child); eprint("起動したコマンドが終了コード \(code) で終わりました(ウィンドウは出ませんでした)"); exit(1) }
                }
            }
            if Date().timeIntervalSince(t0) > o.timeout {
                killGroup(child)
                eprint("\(Int(o.timeout))秒待ってもウィンドウが出ませんでした。ブラウザで開くアプリなら --url を付けてください")
                exit(1)
            }
            if let first = await newWindows(before: before, root: child).first {
                await sleepMs(800)  // 出た直後に大きさを変えるアプリがあるので、落ち着いてから取り直す
                let again = await newWindows(before: before, root: child)
                win = again.first { $0.owningApplication?.processID == first.owningApplication?.processID } ?? again.first ?? first
            } else {
                await sleepMs(300)
            }
        }
        let w = win!
        windowFound = true

        let filter = SCContentFilter(desktopIndependentWindow: w)
        let scale = CGFloat(filter.pointPixelScale)
        let cfg = SCStreamConfiguration()
        cfg.width = Int(w.frame.width * scale) & ~1
        cfg.height = Int(w.frame.height * scale) & ~1
        cfg.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(o.fps))
        cfg.showsCursor = true
        cfg.queueDepth = 6
        cfg.capturesAudio = o.audio
        cfg.excludesCurrentProcessAudio = true
        cfg.sampleRate = 48000
        cfg.channelCount = 2

        let url = URL(fileURLWithPath: o.out)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: url)
        let rc = SCRecordingOutputConfiguration()
        rc.outputURL = url
        rc.outputFileType = .mov
        rc.videoCodecType = .h264

        let rec = Rec(stop: stop)
        let stream = SCStream(filter: filter, configuration: cfg, delegate: rec)
        let out = SCRecordingOutput(configuration: rc, delegate: rec)
        do {
            try stream.addRecordingOutput(out)
            try await stream.startCapture()
        } catch {
            killGroup(child)
            eprint("録画を始められませんでした: \(error.localizedDescription)")
            exit(1)
        }
        let name = w.owningApplication?.applicationName ?? "?"
        eprint("● 録画中 \(name)「\(w.title ?? "")」 \(cfg.width)x\(cfg.height) \(o.fps)fps\(o.audio ? " 音あり" : "")  止める: ウィンドウを閉じる / Ctrl-C")
        let started = Date()

        var tick = 0
        while !stop.isSet {
            await sleepMs(250)
            tick += 1
            if tick % 4 == 0 {  // 1秒ごとにウィンドウがまだあるか見る
                let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                if let c, !c.windows.contains(where: { $0.windowID == w.windowID }) { break }
            }
        }
        try? await stream.stopCapture()
        for _ in 0..<40 where !rec.done.isSet { await sleepMs(100) }
        killGroup(child)

        let sec = Date().timeIntervalSince(started)
        let size = ((try? FileManager.default.attributesOfItem(atPath: o.out)[.size]) as? NSNumber)?.doubleValue ?? 0
        if let e = rec.error {  // ウィンドウが閉じて止まったときのエラーはふつうの終わり方なので黙る
            let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            if c?.windows.contains(where: { $0.windowID == w.windowID }) ?? true { eprint("録画中にエラー: \(e.localizedDescription)") }
        }
        if size == 0 { eprint("録画ファイルができませんでした"); exit(1) }
        eprint(String(format: "■ 保存 %.1f秒 %.1fMB → %@", sec, size / 1_048_576, o.out))
        print(o.out)
    }
}
