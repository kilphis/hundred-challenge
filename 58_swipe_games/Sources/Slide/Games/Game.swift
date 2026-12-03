import SwiftUI

let stage = CGSize(width: 760, height: 460)

/// ミニゲーム1つ。指の動きを受け取り、毎フレーム進めて、絵を描く
class Game {
    let name: String, hint: String
    var cleared = false, time = 0.0
    var onClear: () -> Void = {}
    var finger = CGPoint.zero, velocity = CGVector.zero, down = false     // 指の位置と速さ(px/秒)
    private var prev = CGPoint.zero
    private var touched = false, reported = false, last: Date?

    init(_ name: String, _ hint: String) { self.name = name; self.hint = hint }

    // ゲームごとに中身を書く
    func touch(_ p: CGPoint, began: Bool) {}
    func release() {}
    func step(_ dt: Double) {}
    func draw(_ c: inout GraphicsContext) {}

    func press(_ p: CGPoint, began: Bool) {
        touched = true                      // 時計は最初に触ったときから動く
        if cleared { return }
        finger = p
        if began || !down { prev = p; velocity = .zero }
        down = true
        touch(p, began: began)
    }

    func lift() { release(); down = false }

    func frame(_ now: Date) {
        advance(min(now.timeIntervalSince(last ?? now), 1 / 30))
        last = now
    }

    func advance(_ dt: Double) {
        if touched && !cleared { time += dt }
        if dt > 0 {
            let k = 1 - exp(-dt / 0.03)
            velocity.dx += ((finger.x - prev.x) / dt - velocity.dx) * k
            velocity.dy += ((finger.y - prev.y) / dt - velocity.dy) * k
            prev = finger
        }
        step(dt)
        if cleared && !reported {
            reported = true
            Sfx.play(.good)
            DispatchQueue.main.async { self.onClear() }
        }
    }
}

func haptic(_ p: NSHapticFeedbackManager.FeedbackPattern = .alignment) {
    NSHapticFeedbackManager.defaultPerformer.perform(p, performanceTime: .now)
}

func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, r: Double = 0) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
}
func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}
func rgb(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
}
