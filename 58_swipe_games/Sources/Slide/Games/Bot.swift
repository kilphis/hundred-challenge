import SwiftUI

/// 確認用: 自動で遊ぶ。1フレームぶんの指の動き。rough なら、失敗するはずの雑な動き
func bot(_ g: Game, _ i: Int, rough: Bool = false) {
    switch g {
    case is Wipe:
        let row = i / 40, t = Double(i % 40) / 39
        g.press(CGPoint(x: 10 + 740 * (row % 2 == 0 ? t : 1 - t), y: min(30 + Double(row) * 66, 440)), began: i == 0)
    case is Shelf:
        g.press(CGPoint(x: 35 + Double(i % 60) * 12, y: [80.0, 220, 370][i / 60 % 3]), began: i % 60 == 0)
    case let m as Magnet:                   // 今離したらどこへ落ちるか計算し、カップに入るときに離す
        let dy = Cup.rim - m.pos.y, t = (-m.vel.dy + sqrt(m.vel.dy * m.vel.dy + 2 * gravity * dy)) / gravity
        let land = m.pos.x + m.vel.dx * t
        g.press(CGPoint(x: m is Toss ? (i % 96 < 48 ? 400 : 0) : m is Cart ? 400 : m.cup.x, y: 200), began: false)
        if m.ball == .held && abs(land - m.cupX(m.clock + t)) < m.cup.w / 2 - 20 { g.lift() }
    case let r as Relay:
        if r.ball == .onA {
            g.press(CGPoint(x: r.a.spin > 0 ? 0 : 400, y: 200), began: false)
            let t = (-r.vel.dy + sqrt(r.vel.dy * r.vel.dy + 2 * gravity * max(0, r.b.tip.y - r.pos.y))) / gravity
            if abs(r.pos.x + r.vel.dx * t - r.b.tip.x) < 50 { g.lift() }
        } else if r.ball == .onB {
            g.press(CGPoint(x: r.cups[r.round].x, y: 200), began: false)
            if abs(r.pos.x - r.cups[r.round].x) < 12 && abs(r.vel.dx) < 40 { g.lift() }
        }
    case let k as Stack:
        g.press(CGPoint(x: k.standX, y: 200), began: false)
        if abs(k.held.x - k.standX) < 8 && abs(k.crane.tipV.dx) < 30 { g.lift() }
    case let o as Sorting:
        let pick = o.nuts.first { $0.state == .floor }, full = o.carried.count == o.most || pick == nil
        if o.nuts.contains(where: { $0.state == .falling }) { return }
        let goal = full ? o.box.midX : pick!.p.x, at = o.crane.target
        g.press(CGPoint(x: at + min(max(goal - at, -4), 4), y: 200), began: false)      // こぼさないよう、ゆっくり
        if full && abs(o.crane.tip.x - goal) < 25 && abs(o.crane.tipV.dx) < 60 { g.lift() }
    case let z as Zip:
        g.press(CGPoint(x: z.last + (i == 0 ? 0 : z.stuck ? -8 : 8), y: 235), began: i == 0)
    case is Match:
        let t = i % 60
        if t == 59 { g.lift() } else { g.press(CGPoint(x: min(140 + Double(t) * (rough ? 10 : 36), 620), y: 290), began: t == 0) }
    case let a as Tape:
        g.press(CGPoint(x: a.torn && !rough ? a.front + (i % 2 == 0 ? 10 : -10) : 80 + Double(i) * (rough ? 20 : 6), y: 180), began: i == 0)
    case let a as Apple:
        g.press(rough ? CGPoint(x: a.path[0].x, y: a.path[0].y + Double(i) * 8) : a.path[min(i * 3, 600)], began: i == 0)
    case let k as Cards:
        let t = i % 90, s = k.seats[k.dealt.firstIndex(of: false) ?? 0]
        let d = hypot(s.x - k.deck.x, s.y - k.deck.y), v = (rough ? 2 : 1) * (d - 112) * k.drag
        if t == 0 || k.held != nil {
            g.press(CGPoint(x: k.deck.x + (s.x - k.deck.x) / d * v * Double(t) / 60, y: k.deck.y + (s.y - k.deck.y) / d * v * Double(t) / 60), began: t == 0)
        }
    case is Butter:                         // まん中から外へ、向きを変えながら往復する
        let a = Double(i / 24) * 2.4, w = sin(Double(i % 24) / 24 * .pi)
        g.press(CGPoint(x: 380 + cos(a) * w * 225, y: 235 + sin(a) * w * (rough ? 0 : 185)), began: i == 0)
    case let o as Door:
        if i == 0 || o.held { g.press(CGPoint(x: 200 + Double(i) * (rough ? 22 : 5), y: 240), began: i == 0) }
    default: break
    }
}

/// 丁寧に遊べばクリアでき、雑に遊ぶと失敗するか調べ、途中の絵を1枚に撮る
@MainActor func checkGames(_ out: String) {
    Sfx.muted = true
    let bad = newGames()
    for (k, g) in (newGames() + magnetGames()).enumerated() {
        var i = 0
        while !g.cleared && i < 6000 { bot(g, i); g.advance(1 / 60); i += 1 }
        var note = ""
        if (4..<10).contains(k) {
            for j in 0..<50 { bot(bad[k], j, rough: true); bad[k].advance(1 / 60) }
            note = bad[k].cleared ? "  ✗ 雑でもクリアできてしまう" : "  雑だと失敗"
        }
        print("\(g.cleared ? "✓" : "✗") \(g.name) \(String(format: "%.1f", g.time))秒\(note)")
    }
    let games = magnetGames()
    for (g, n) in zip(games, [30, 100, 60, 90, 330, 200]) { for i in 0..<n { bot(g, i); g.advance(1 / 60) } }
    let shot = Grid {
        ForEach([0, 2, 4], id: \.self) { r in
            GridRow { ForEach(r..<r + 2, id: \.self) { k in Canvas { c, _ in games[k].draw(&c) }.frame(width: 760, height: 460).clipped() } }
        }
    }
    let r = ImageRenderer(content: shot)
    let png = r.nsImage?.tiffRepresentation.flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }
    try? png?.write(to: URL(fileURLWithPath: out))
}
