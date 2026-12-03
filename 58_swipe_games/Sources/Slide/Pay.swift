import SwiftUI

/// 端まで運ぶと支払われるスライド。途中で離すと戻る
struct PayView: View {
    let width: CGFloat = 340, knob: CGFloat = 64, pad: CGFloat = 5
    let notches = 14.0                    // 端までに「コツ」と来る回数

    @State var x: CGFloat = 0             // つまみの位置
    @State var done = false
    @State private var ignore = false     // 支払い後も指が乗ったままの間は動かさない
    @State private var reset: Task<Void, Never>?

    var end: CGFloat { width - knob - pad * 2 }
    var progress: Double { x / end }

    var body: some View {
        VStack(spacing: 44) {
            VStack(spacing: 6) {
                Text(done ? "支払いました" : "お支払い").foregroundStyle(.secondary)
                Text("¥1,280").font(.system(size: 54, weight: .bold, design: .rounded))
                    .scaleEffect(done ? 1.12 : 1)
            }
            track
        }
        .frame(width: 420, height: 400)
    }

    var track: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(.quaternary)
            Text("スライドして支払う").font(.headline).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.leading, knob)
                .opacity(1 - progress * 1.8)
            Capsule().fill(done ? Color.green : Color.indigo)
                .frame(width: x + knob + pad * 2)
            Image(systemName: done ? "checkmark" : "chevron.right.2")
                .font(.title2.bold())
                .foregroundStyle(done ? Color.green : Color.indigo)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: knob, height: knob)
                .background(.white, in: Circle())
                .contentShape(Circle())
                .offset(x: x + pad)
                .gesture(drag)
        }
        .frame(width: width, height: knob + pad * 2)
        .scaleEffect(done ? 1.04 : 1)
    }

    var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { g in
                if done { ignore = true }
                if ignore { return }
                let before = Int(progress * notches)
                x = min(max(g.translation.width, 0), end)
                if x >= end { pay() } else if Int(progress * notches) != before { tap(.alignment) }
            }
            .onEnded { _ in
                ignore = false
                if !done {
                    withAnimation(.spring(duration: 0.4, bounce: 0.35)) { x = 0 }
                } else if reset == nil {
                    reset = Task {
                        try? await Task.sleep(for: .seconds(1.3))
                        withAnimation(.spring(duration: 0.5)) { done = false; x = 0 }
                        reset = nil
                    }
                }
            }
    }

    func pay() {
        tap(.levelChange)
        let s = NSSound(named: "Glass"); s?.stop(); s?.play()
        withAnimation(.spring(duration: 0.35, bounce: 0.6)) { done = true }
    }

    /// トラックパッドを指の下で震わせる
    func tap(_ p: NSHapticFeedbackManager.FeedbackPattern) {
        NSHapticFeedbackManager.defaultPerformer.perform(p, performanceTime: .now)
    }
}
