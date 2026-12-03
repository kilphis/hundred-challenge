import SwiftUI

/// 受け渡し: 左の磁石から球を飛ばし、右の磁石に受け止めさせて、カップへ落とす
final class Relay: Game {
    enum Ball { case onA, toB, onB, toCup, scored }
    let cups = [Cup(x: 690, w: 100), Cup(x: 470, w: 90)]
    let grip = 95.0                         // 右の磁石が引き寄せる距離
    var a = Crane(lo: 110, hi: 300, rope: 70, calm: 0.8, target: 180, x: 180), b = Crane(lo: 440, rope: 200, target: 570, x: 570)
    var ball = Ball.onA, round = 0, pos = CGPoint.zero, vel = CGVector.zero, wait = 0.0, bounced = false

    init() { super.init("受け渡し", "右の磁石へ球を飛ばす。受け止めたら、カップへ運ぶ"); pos = a.tip }

    override func touch(_ p: CGPoint, began: Bool) {
        if ball == .onB { b.pull(p.x) } else if ball == .onA { a.pull(p.x) }
    }

    override func release() {
        if ball == .onA { ball = .toB } else if ball == .onB { ball = .toCup } else { return }
        bounced = false
        Sfx.play(.tick); haptic()
    }

    override func step(_ dt: Double) {
        a.step(dt); b.step(dt)
        switch ball {
        case .onA: pos = a.tip; vel = a.tipV
        case .onB: pos = b.tip; vel = b.tipV
        case .toB, .toCup:
            let before = pos.y
            fall(&pos, &vel, dt)
            let dx = b.tip.x - pos.x, dy = b.tip.y - pos.y, d = hypot(dx, dy)
            if ball == .toB && d < grip {   // 近くまで来たら吸い寄せる
                let k = min(1, 14 * dt)
                vel.dx += (dx / d * 700 - vel.dx) * k
                vel.dy += (dy / d * 700 - vel.dy) * k
                if d < 30 { ball = .onB; b.spin += 1.5; Sfx.play(.clack); haptic(.levelChange); return }
            }
            let hit = bounced ? .none : cups[round].hit(before, pos)
            if hit == .inside && ball == .toCup {
                ball = .scored; wait = 0.6
                Sfx.play(.thunk); haptic(.levelChange)
            } else if hit != .none {
                bounced = true
                vel = CGVector(dx: pos.x < cups[round].x ? -190 : 190, dy: -260)
                Sfx.play(.clack)
            }
            if pos.y > 520 { ball = .onA; Sfx.play(.tick) }
        case .scored:
            pos.x += (cups[round].x - pos.x) * min(1, 14 * dt)
            pos.y = min(pos.y + 700 * dt, 424)
            wait -= dt
            if wait > 0 || cleared { return }
            if round + 1 == cups.count { cleared = true; return }
            round += 1
            ball = .onA
            b.target = 570
        }
    }

    override func draw(_ c: inout GraphicsContext) {
        room(c, done: cleared ? cups.count : round, of: cups.count)
        if ball == .onA || ball == .toB { c.fill(circle(b.tip.x, b.tip.y, grip), with: .color(rgb(0xD8433B).opacity(0.1))) }
        cups[round].draw(c, ball: pos)
        a.draw(c, on: ball == .onA)
        b.draw(c, on: ball == .toB || ball == .onB || ball == .onA)
    }
}
