import SwiftUI
import PhotosUI
import ReceiptCore

struct ContentView: View {
    @Environment(Library.self) private var lib
    @State private var selection: UUID?
    @State private var showCamera = false
    @State private var picked: PhotosPickerItem?

    var body: some View {
        @Bindable var lib = lib
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(lib.entries) { e in
                    ReceiptRow(entry: e).tag(e.id)
                }
                .onDelete { idx in idx.map { lib.entries[$0].id }.forEach(lib.delete) }
            }
            .overlay { if lib.entries.isEmpty { emptyState } }
            .navigationTitle("レシート")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    PhotosPicker(selection: $picked, matching: .images) { Label("写真から", systemImage: "photo") }
                    Button { showCamera = true } label: { Label("撮影", systemImage: "camera") }
                        .disabled(!DocumentCamera.isAvailable)
                }
            }
        } detail: {
            if let id = selection, let i = lib.entries.firstIndex(where: { $0.id == id }) {
                ConfirmView(entry: $lib.entries[i])
            } else {
                ContentUnavailableView("レシートを選んでください", systemImage: "receipt")
            }
        }
        .overlay { if lib.busy { ProgressView("読み取り中…").padding(24).background(.regularMaterial, in: .rect(cornerRadius: 12)) } }
        .fullScreenCover(isPresented: $showCamera) {
            DocumentCamera(onScan: { images in
                showCamera = false
                Task { for img in images { selection = await lib.add(image: img) ?? selection } }
            }, onCancel: { showCamera = false })
            .ignoresSafeArea()
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                    selection = await lib.add(image: img) ?? selection
                }
                picked = nil
            }
        }
        .onChange(of: lib.entries) { _, _ in lib.save() }
        .alert("エラー", isPresented: Binding(get: { lib.error != nil }, set: { if !$0 { lib.error = nil } })) {
            Button("OK") { lib.error = nil }
        } message: { Text(lib.error ?? "") }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("まだレシートがありません", systemImage: "receipt")
        } description: {
            Text("右上のカメラで撮るか、写真から選びます。")
        } actions: {
            Button("同梱のサンプル7枚で試す") { Task { await lib.addSamples() } }
                .buttonStyle(.borderedProminent)
        }
    }
}

struct ReceiptRow: View {
    let entry: StoredReceipt
    var body: some View {
        let r = entry.receipt
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(r.store ?? "店名を確認").font(.headline).foregroundStyle(r.store == nil ? .orange : .primary)
                Spacer()
                Text(r.total.map { "¥\($0.formatted())" } ?? "合計?").monospacedDigit()
            }
            HStack(spacing: 8) {
                Text(r.date ?? "日付なし").font(.caption).foregroundStyle(.secondary)
                Text("\(r.items.count)点").font(.caption).foregroundStyle(.secondary)
                Spacer()
                StatusBadge(entry: entry)
            }
        }
        .padding(.vertical, 2)
    }
}

struct StatusBadge: View {
    let entry: StoredReceipt
    var body: some View {
        if entry.confirmed {
            Label("確認済み", systemImage: "checkmark.seal.fill").foregroundStyle(.teal)
                .font(.caption.bold())
        } else if entry.receipt.isConsistent == true {
            Label("検算OK・未確認", systemImage: "checkmark.circle").foregroundStyle(.green)
                .font(.caption)
        } else {
            Label("要確認", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                .font(.caption.bold())
        }
    }
}
