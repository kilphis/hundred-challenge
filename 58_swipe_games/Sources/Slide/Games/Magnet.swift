import SwiftUI

/// 磁石: 吊られて揺れる磁石で鉄球を運び、カップの上で離す
class Magnet: Game {
    enum Ball { case held, falling, scored }
    var crane = Crane(), cup = Cup(x: 560, w: 120), ball = Ball.held
    var widths: [Double] { [120, 92, 70] }  // カップの幅。回数ぶん並べる
    var round = 0, clock = 0.0, pos = CGPoint.zero, vel = CGVector.zero, wait = 0.0, bounced = false

    override init(_ name: String = "磁石", _ hint: String = "鉄球を運んで、カップの上で離す") {
        super.init(name, hint)
        pos = crane.tip
    }

    /// t 秒の時点のカップの位置
    func cupX(_ t: Double) -> Double { cup.x }
    /// 次の回のカップの置き場所
    func nextCup() -> Double {
        var x = 0.0
        repeat { x = .random(in: 90...670) } while abs(x - crane.x) < 220
        return x
    }

    override func touch(_ p: CGPoint, began: Bool) { crane.pull(p.x) }

    override func release() {
        if ball != .held || cleared { return }
        ball = .falling
        bounced = false
        Sfx.play(.tick); haptic()
    }

    override func step(_ dt: Double) {
        clock += dt
        crane.step(dt)
        cup.x = cupX(clock)
        switch ball {
        case .held:
            pos = crane.tip; vel = crane.tipV
        case .falling:
            let before = pos.y
            fall(&pos, &vel, dt)
            switch bounced ? .none : cup.hit(before, pos) {
            case .inside:
                ball = .scored; wait = 0.6
                Sfx.play(.thunk); haptic(.levelChange)
            case .edge:                     // ふちに当たって外へはじかれる
                bounced = true
                vel = CGVector(dx: pos.x < cup.x ? -190 : 190, dy: -260)
                Sfx.play(.clack)
            case .none: break
            }
            if pos.y > 520 { ball = .held; Sfx.play(.tick) }
        case .scored:
            pos.x += (cup.x - pos.x) * min(1, 14 * dt)
            pos.y = min(pos.y + 700 * dt, 424)
            wait -= dt
            if wait > 0 || cleared { return }
            if round + 1 == widths.count { cleared = true; return }
            round += 1
            ball = .held
            cup = Cup(x: nextCup(), w: widths[round])
        }
    }

    override func draw(_ c: inout GraphicsContext) {
        room(c, done: cleared ? widths.count : round, of: widths.count)
        cup.draw(c, ball: pos)
        crane.draw(c, on: ball == .held)
    }
}

/// 振り投げ: レールは左半分だけ。揺らした勢いで、遠くのカップへ投げ込む
final class Toss: Magnet {
    let spots = [530.0, 610, 690]
    override var widths: [Double] { [130, 120, 110] }
    init() {
        super.init("振り投げ", "磁石を左右に振って、勢いで遠くのカップへ投げる")
        crane = Crane(lo: 150, hi: 330, target: 220, x: 220)
        crane.calm = 0.5                    // 揺れが長く続く
        cup = Cup(x: spots[0], w: widths[0])
    }
    override func nextCup() -> Double { spots[round] }
}

/// 動くカップ: 左右に走るカップへ、動きを読んで落とす
final class Cart: Magnet {
    let speeds = [0.9, 1.3, 1.7]            // 回ごとの速さ
    override var widths: [Double] { [120, 110, 100] }
    init() { super.init("動くカップ", "カップの動きを読んで、先まわりして離す") }
    override func cupX(_ t: Double) -> Double { 400 + 250 * sin(t * speeds[round]) }
    override func draw(_ c: inout GraphicsContext) {
        super.draw(&c)
        for s in [-26.0, 26] { c.fill(circle(cup.x + s, 440, 10), with: .color(rgb(0x4A5763))) }
    }
}
