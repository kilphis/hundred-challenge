import SwiftUI

func newGames() -> [Game] { 
    [Wipe(), Shelf(), Magnet(), Zip(), Match(), Tape(), Apple(), Cards(), Butter(), Door()]
 }

func magnetGames() -> [Game] { [Magnet(), Toss(), Cart(), Relay(), Stack(), Sorting()] }

/// 全部を順に遊び、合計時間を出す。上の名前を押すと、そのゲームへ飛べる
struct GameView: View {
    let make: () -> [Game]
    @State private var games: [Game]
    @State private var now = 0
    @State private var check = false        // クリア直後の ✓
    @State private var result = false
    @State private var pressing = false
    @AppStorage private var best: Double

    init(_ key: String, _ make: @escaping () -> [Game]) {
        self.make = make
        _games = State(initialValue: make())
        _best = AppStorage(wrappedValue: 0, key)
    }

    var total: Double { games.reduce(0) { $0 + $1.time } }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach([0, games.count / 2], id: \.self) { row in
                        GridRow {
                            ForEach(row..<row + games.count / 2, id: \.self) { i in
                                Button { go(i) } label: {
                                    Label(games[i].name, systemImage: games[i].cleared ? "checkmark.circle.fill" : "circle")
                                        .frame(width: 92, alignment: .leading)
                                }
                                .buttonStyle(.bordered)
                                .tint(i == now && !result ? .accentColor : nil)
                            }
                        }
                    }
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                    Text("\(total, specifier: "%.1f") 秒").font(.title3.bold()).monospacedDigit()
                }
            }
            ZStack {
                if result { resultView } else { board }
                if check {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 130))
                        .foregroundStyle(.white, .green)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
            .frame(width: stage.width, height: stage.height)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            Text(result ? " " : games[now].hint).font(.title3)
        }
        .padding(22)
        .onAppear { games.forEach(listen) }
    }

    var board: some View {
        let g = games[now]
        return TimelineView(.animation) { t in
            Canvas { c, _ in
                g.frame(t.date)
                g.draw(&c)
            }
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { g.press($0.location, began: !pressing); pressing = true }
            .onEnded { _ in pressing = false; g.lift() })
        .id(now)
    }

    var resultView: some View {
        VStack(spacing: 12) {
            Text("\(total, specifier: "%.1f") 秒").font(.system(size: 64, weight: .bold, design: .rounded))
            Text("ベスト \(best, specifier: "%.1f") 秒").foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.fixed(170), spacing: 40), GridItem(.fixed(170))], spacing: 10) {
                ForEach(games, id: \.name) { g in
                    HStack { Text(g.name); Spacer(); Text("\(g.time, specifier: "%.1f")").monospacedDigit() }
                }
            }
            Button("もう一度") { games = make(); games.forEach(listen); now = 0; result = false }
                .buttonStyle(.borderedProminent).controlSize(.large).padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.quaternary)
    }

    func go(_ i: Int) {
        if games[i].cleared { let g = make()[i]; listen(g); games[i] = g }     // クリア済みは最初から
        pressing = false; result = false; now = i
    }

    func listen(_ g: Game) {
        g.onClear = {
            withAnimation(.spring(duration: 0.35, bounce: 0.5)) { check = true }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation { check = false }
                pressing = false
                if let i = games.firstIndex(where: { !$0.cleared }) { now = i; return }
                best = best == 0 ? total : min(best, total)
                result = true
            }
        }
    }
}
