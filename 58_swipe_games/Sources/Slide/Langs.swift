import SwiftUI

/// スライド1本の状態。動きは engine(各言語)に聞く
@MainActor @Observable final class Slot {
    let lang: Lang, color: Color
    var x = 0.0
    var done = false
    var ready = false
    var failed = false

    /// 画面に出さない覚え書き
    private struct Memo {
        var finger = 0.0, down = false, grab: Double?
        var busy = false, ignore = false, resetting = false, still = 999, last = Date()
    }
    @ObservationIgnored private var m = Memo()
    @ObservationIgnored private var engine: Engine?
    @ObservationIgnored private let queue = DispatchQueue(label: "slide")

    init(_ i: Int) {
        lang = langs[i]
        color = Color(hue: Double(i) / Double(langs.count), saturation: 0.62, brightness: 0.82)
    }

    func start() {
        guard engine == nil else { return }
        let cmd = lang.cmd
        queue.async {
            let e = Engine(cmd), ok = e.ask(0, 2, 0) != nil
            DispatchQueue.main.async { self.engine = e; self.ready = ok; self.failed = !ok }
        }
    }

    func drag(_ moved: Double) {
        if done { m.ignore = true }
        if m.ignore || !ready { return }
        if m.grab == nil { m.grab = x }
        m.finger = min(max(m.grab! + moved, 0), 1)
        m.down = true; m.still = 0
    }

    func release() {
        m.ignore = false; m.down = false; m.grab = nil; m.still = 0
        if done { resetSoon() }
    }

    /// 毎フレーム。止まっている間は何も聞かない
    func tick() {
        guard let engine, ready, !m.busy, !done, m.down || m.still < 40 else { return }
        let now = Date(), dt = min(now.timeIntervalSince(m.last), 1 / 30)
        let f = m.finger, s = m.down ? 1 : 0
        m.last = now; m.busy = true
        queue.async {
            let r = engine.ask(f, s, dt)
            DispatchQueue.main.async { self.m.busy = false; self.move(r) }
        }
    }

    private func move(_ r: Double?) {
        guard let r else { failed = true; ready = false; return }
        if done { return }
        let new = min(max(r, 0), 1)
        if m.down && Int(new * 14) != Int(x * 14) { haptic(.alignment) }
        m.still = abs(new - x) < 1e-4 ? m.still + 1 : 0
        x = new
        if x >= 0.999 {
            haptic(.levelChange)
            let s = NSSound(named: "Glass"); s?.stop(); s?.play()
            withAnimation(.spring(duration: 0.35, bounce: 0.6)) { done = true; x = 1 }
            if !m.down { resetSoon() }
        }
    }

    private func resetSoon() {
        if m.resetting { return }
        m.resetting = true
        Task {
            try? await Task.sleep(for: .seconds(1.3))
            if let engine { queue.async { _ = engine.ask(0, 2, 0) } }
            withAnimation(.spring(duration: 0.5)) { done = false; x = 0 }
            m.still = 999; m.resetting = false
        }
    }

    private func haptic(_ p: NSHapticFeedbackManager.FeedbackPattern) {
        NSHapticFeedbackManager.defaultPerformer.perform(p, performanceTime: .now)
    }
}

struct LangsView: View {
    @State var slots = langs.indices.map { Slot($0) }
    let frames = Timer.publish(every: 1 / 120, on: .main, in: .common).autoconnect()

    var body: some View {
        Grid(horizontalSpacing: 28, verticalSpacing: 20) {
            ForEach(0..<(slots.count + 2) / 3, id: \.self) { row in
                GridRow {
                    ForEach(slots[(row * 3)..<min(row * 3 + 3, slots.count)], id: \.lang.name) { SlideCard(slot: $0) }
                }
            }
        }
        .padding(28)
        .onAppear { slots.forEach { $0.start() } }
        .onReceive(frames) { _ in slots.forEach { $0.tick() } }
    }
}

struct SlideCard: View {
    let slot: Slot
    let width: CGFloat = 290, knob: CGFloat = 46, pad: CGFloat = 4
    var end: CGFloat { width - knob - pad * 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(slot.lang.name).font(.headline)
                Text(slot.failed ? "動きません" : slot.lang.feel).font(.callout).foregroundStyle(.secondary)
            }
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(slot.done ? Color.green : slot.color)
                    .frame(width: end * slot.x + knob + pad * 2)
                Image(systemName: slot.done ? "checkmark" : "chevron.right.2")
                    .font(.headline.bold())
                    .foregroundStyle(slot.done ? Color.green : slot.color)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: knob, height: knob)
                    .background(.white, in: Circle())
                    .contentShape(Circle())
                    .offset(x: end * slot.x + pad)
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                        .onChanged { slot.drag($0.translation.width / end) }
                        .onEnded { _ in slot.release() })
            }
            .frame(width: width, height: knob + pad * 2)
            .scaleEffect(slot.done ? 1.04 : 1)
            .opacity(slot.ready ? 1 : 0.4)
        }
    }
}
