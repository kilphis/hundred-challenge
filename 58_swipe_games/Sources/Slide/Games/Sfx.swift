import AVFoundation

/// 効果音。ファイルは使わず、起動時に波形を計算して作る
final class Sfx {
    enum Sound: CaseIterable { case tick, rub, clack, thunk, good }
    static var muted = false
    private static let shared = Sfx()
    static func play(_ s: Sound, _ volume: Float = 1) { if !muted { shared.play(s, volume) } }

    private let engine = AVAudioEngine()
    private let nodes = (0..<10).map { _ in AVAudioPlayerNode() }
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var next = 0

    private init() {
        for n in nodes { engine.attach(n); engine.connect(n, to: engine.mainMixerNode, format: format) }
        for s in Sound.allCases { buffers[s] = make(s) }
    }

    private func play(_ s: Sound, _ volume: Float) {
        if !engine.isRunning {
            guard (try? engine.start()) != nil else { return }
            nodes.forEach { $0.play() }
        }
        let n = nodes[next]
        next = (next + 1) % nodes.count
        n.volume = volume
        n.scheduleBuffer(buffers[s]!, at: nil, options: .interrupts)
    }

    private func make(_ s: Sound) -> AVAudioPCMBuffer {
        // 高さHz, 雑音の割合, 長さ秒, 大きさ
        let (hz, noise, sec, gain): (Double, Double, Double, Double) = switch s {
            case .tick: (2400, 0.5, 0.02, 0.35)
            case .rub: (0, 1, 0.11, 0.5)
            case .clack: (850, 0.3, 0.06, 0.6)
            case .thunk: (150, 0.1, 0.16, 0.8)
            case .good: (880, 0, 0.5, 0.3)
        }
        let n = Int(sec * 44100), b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))!
        b.frameLength = AVAudioFrameCount(n)
        var soft = 0.0
        for i in 0..<n {
            let t = Double(i) / 44100, p = t / sec
            soft += (Double.random(in: -1...1) - soft) * (s == .rub ? 0.25 : 0.8)
            let f = s == .good && t > 0.1 ? hz * 1.5 : hz          // クリア音は2音で上がる
            let env = s == .rub ? sin(.pi * p) : exp(-5 * p) * min(1, t * 2000) * (1 - p)
            b.floatChannelData![0][i] = Float((sin(2 * .pi * f * t) * (1 - noise) + soft * noise) * env * gain)
        }
        return b
    }
}
