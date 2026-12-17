import SwiftUI
import ReceiptCore

/// 読み取り結果を、元の写真と見比べて確認・直す画面。
struct ConfirmView: View {
    @Environment(Library.self) private var lib
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Binding var entry: StoredReceipt
    @FocusState private var focus: UUID?

    var body: some View {
        Group {
            if sizeClass == .regular {
                HStack(spacing: 0) {
                    photo.frame(maxWidth: .infinity).background(Color(.secondarySystemBackground))
                    Divider()
                    form.frame(maxWidth: 480)
                }
            } else {
                VStack(spacing: 0) { photo.frame(maxHeight: 280); form }
            }
        }
        .navigationTitle(entry.receipt.store ?? "レシート")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: 写真(枠つき)

    private var photo: some View {
        PhotoWithBoxes(
            url: lib.imageURL(entry.id),
            aspect: entry.aspect,
            items: entry.receipt.items,
            highlighted: focus
        )
        .padding(12)
    }

    // MARK: 入力欄

    private var form: some View {
        Form {
            Section("店と日付") {
                TextField("店名(読み取れませんでした)", text: Binding(
                    get: { entry.receipt.store ?? "" },
                    set: { entry.receipt.store = $0.isEmpty ? nil : $0 }))
                DatePicker("日付", selection: dateBinding, displayedComponents: .date)
                if entry.receipt.date == nil { Text("日付が読み取れませんでした。合っているか確かめてください。").font(.caption).foregroundStyle(.orange) }
            }

            Section("品目(タップすると写真の位置が光ります)") {
                ForEach($entry.receipt.items) { $item in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            TextField("品名", text: $item.name).focused($focus, equals: item.id)
                            TextField("金額", value: $item.price, format: .number)
                                .keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing)
                                .frame(width: 90).monospacedDigit()
                        }
                        if item.discount != 0 {
                            Text("値引 \(item.discount)円を引いた金額").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { entry.receipt.items.remove(atOffsets: $0) }
                Button { entry.receipt.items.append(ReceiptItem(name: "", price: 0)) } label: { Label("品目を足す", systemImage: "plus") }
            }

            Section("検算") {
                LabeledContent("品目の合計", value: yen(entry.receipt.itemsSum))
                LabeledContent("外税") {
                    TextField("0", value: $entry.receipt.taxExternal, format: .number)
                        .keyboardType(.numberPad).multilineTextAlignment(.trailing).monospacedDigit()
                }
                LabeledContent("レシートの合計") {
                    TextField("読み取れませんでした", value: $entry.receipt.total, format: .number)
                        .keyboardType(.numberPad).multilineTextAlignment(.trailing).monospacedDigit()
                }
                checkRow
            }

            Section {
                Button {
                    entry.confirmed.toggle()
                } label: {
                    Label(entry.confirmed ? "確認済み(タップで戻す)" : "確認済みにする",
                          systemImage: entry.confirmed ? "checkmark.seal.fill" : "checkmark.seal")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(entry.confirmed ? .gray : .teal)
            }
        }
    }

    @ViewBuilder private var checkRow: some View {
        let r = entry.receipt
        if let ok = r.isConsistent {
            if ok {
                Label("品目 + 外税 = 合計 で一致しています", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                let diff = (r.total ?? 0) - (r.itemsSum + r.taxExternal)
                Label("合計と \(yen(abs(diff))) ずれています(\(diff > 0 ? "品目の取りこぼし" : "品目の多すぎ")かも)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        } else {
            Label("合計が読めていないので検算できません", systemImage: "questionmark.circle").foregroundStyle(.secondary)
        }
    }

    private func yen(_ n: Int) -> String { "¥\(n.formatted())" }

    private var dateBinding: Binding<Date> {
        Binding {
            entry.receipt.date.flatMap { Self.fmt.date(from: $0) } ?? Date()
        } set: {
            entry.receipt.date = Self.fmt.string(from: $0)
        }
    }

    private static let fmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}

/// 写真の上に、読み取った品目の位置を枠で描く。
struct PhotoWithBoxes: View {
    let url: URL
    let aspect: Double
    let items: [ReceiptItem]
    let highlighted: UUID?

    var body: some View {
        if let ui = UIImage(contentsOfFile: url.path) {
            Image(uiImage: ui)
                .resizable().scaledToFit()
                .overlay {
                    GeometryReader { geo in
                        ZStack {
                            ForEach(items) { item in
                                let on = item.id == highlighted
                                ForEach(Array(item.boxes.enumerated()), id: \.offset) { _, quad in
                                    path(quad, in: geo.size)
                                        .fill(on ? Color.orange.opacity(0.35) : Color.teal.opacity(0.08))
                                        .overlay(path(quad, in: geo.size).stroke(on ? Color.orange : Color.teal.opacity(0.5), lineWidth: on ? 2.5 : 1))
                                }
                            }
                        }
                        .animation(.easeOut(duration: 0.15), value: highlighted)
                    }
                }
        } else {
            ContentUnavailableView("写真が見つかりません", systemImage: "photo")
        }
    }

    private func path(_ quad: Quad, in size: CGSize) -> Path {
        Path { p in
            guard quad.count == 4 else { return }
            p.move(to: pt(quad[0], size))
            for q in quad.dropFirst() { p.addLine(to: pt(q, size)) }
            p.closeSubpath()
        }
    }
    private func pt(_ q: Pt, _ s: CGSize) -> CGPoint { CGPoint(x: q.x * s.width, y: q.y * s.height) }
}
