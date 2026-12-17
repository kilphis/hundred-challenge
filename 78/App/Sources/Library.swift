import Foundation
import SwiftUI
import UIKit
import ReceiptCore

/// 取り込んだ1枚のレシート。写真は Documents/receipts/<id>.jpg に置く。
struct StoredReceipt: Codable, Identifiable, Equatable {
    var id = UUID()
    var addedAt = Date()
    var receipt: Receipt
    var confirmed = false
    /// 写真の幅/高さ。枠の位置を画面に合わせるのに使う。
    var aspect: Double
}

@MainActor
@Observable
final class Library {
    var entries: [StoredReceipt] = []
    var busy = false
    var error: String?

    private let dir: URL = {
        let d = URL.documentsDirectory.appending(path: "receipts")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
    private var indexURL: URL { dir.appending(path: "index.json") }

    init() {
        if let data = try? Data(contentsOf: indexURL),
           let list = try? JSONDecoder().decode([StoredReceipt].self, from: data) { entries = list }
    }

    func imageURL(_ id: UUID) -> URL { dir.appending(path: "\(id.uuidString).jpg") }

    func save() {
        if let data = try? JSONEncoder().encode(entries) { try? data.write(to: indexURL, options: .atomic) }
    }

    func delete(_ id: UUID) {
        entries.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: imageURL(id))
        save()
    }

    /// 写真を読んで、確認待ちの1件として追加する。返り値は追加した id。
    @discardableResult
    func add(image: UIImage) async -> UUID? {
        busy = true; defer { busy = false }
        let upright = image.uprighted(maxSide: 3200)
        guard let cg = upright.cgImage else { error = "画像を読めませんでした"; return nil }
        do {
            let ocr = try await ReceiptOCR.read(cgImage: cg)
            let parsed = ReceiptParser.parse(ocr)
            let entry = StoredReceipt(receipt: parsed, aspect: ocr.aspect)
            try upright.jpegData(compressionQuality: 0.8)?.write(to: imageURL(entry.id))
            entries.insert(entry, at: 0)
            save()
            return entry.id
        } catch {
            self.error = "読み取りに失敗しました: \(error.localizedDescription)"
            return nil
        }
    }

    /// 同梱のサンプル(ledger の実レシート)を取り込む。
    func addSamples() async {
        guard let dir = Bundle.main.url(forResource: "samples", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            error = "サンプルが同梱されていません"; return
        }
        for f in files.filter({ $0.pathExtension == "jpg" }).sorted(by: { $0.lastPathComponent > $1.lastPathComponent }) {
            if let img = UIImage(contentsOfFile: f.path) { await add(image: img) }
        }
    }
}

extension UIImage {
    /// 向き情報(EXIF)を画素に焼き込み、長辺を maxSide 以下に縮める。
    func uprighted(maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = 1
        return UIGraphicsImageRenderer(size: target, format: fmt).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}
