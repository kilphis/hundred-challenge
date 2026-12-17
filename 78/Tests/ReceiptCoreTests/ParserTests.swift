import Foundation
import Testing
@testable import ReceiptCore

/// ledger の実レシート7枚(正解は台帳と画像から人が確定)。
/// fixtures/*.json は同じ写真を Vision(RecognizeDocumentsRequest)で読んだ結果。
struct Expected {
    var file: String
    var store: String?      // 読めない店は nil(= 未検出のまま「要確認」になる)
    var date: String
    var total: Int
    var tax: Int
    var prices: [Int]       // 値引き後の品目金額
}

let samples: [Expected] = [
    .init(file: "20261107_IMG_0551", store: "ヒライ", date: "2026-11-07", total: 95, tax: 7, prices: [88]),
    .init(file: "20261108_IMG_0550", store: "ヒライ", date: "2026-11-08", total: 205, tax: 15, prices: [80, 110]),
    .init(file: "20261113_IMG_0549", store: "ローソン", date: "2026-11-13", total: 308, tax: 0, prices: [124, 184]),
    .init(file: "20261124_IMG_0548", store: "セブン-イレブン", date: "2026-11-24", total: 220, tax: 16, prices: [204]),
    .init(file: "20261127_IMG_0546", store: nil /* トライアル: ロゴが縦書きで読めない */, date: "2026-11-27", total: 396, tax: 29, prices: [188, 69, 110]),
    .init(file: "20261128_IMG_0547", store: nil /* コスモス: 「ブラモス」と読まれる */, date: "2026-11-28", total: 591, tax: 0, prices: [105, 298, 99, 89]),
    .init(file: "20261217_IMG_0580", store: "イオン", date: "2026-12-17", total: 276, tax: 20, prices: [158, 98]),
]

func load(_ name: String) throws -> OCRResult {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "fixtures"))
    return try JSONDecoder().decode(OCRResult.self, from: Data(contentsOf: url))
}

@Test(arguments: samples)
func parsesRealReceipt(_ e: Expected) throws {
    let r = ReceiptParser.parse(try load(e.file))
    #expect(r.date == e.date)
    #expect(r.total == e.total)
    #expect(r.taxExternal == e.tax)
    #expect(r.items.map(\.price) == e.prices)
    #expect(r.isConsistent == true)
    #expect(r.store == e.store)
}

@Test func amountCells() {
    #expect(Rules.amount("¥188")?.value == 188)
    #expect(Rules.amount("·1,031")?.value == 1031)
    #expect(Rules.amount("-69")?.negative == true)
    #expect(Rules.amount("¥-28")?.negative == true)
    #expect(Rules.amount("198※")?.value == 198)
    #expect(Rules.amount("※204")?.value == 204)
    #expect(Rules.amount("2個") == nil)
    #expect(Rules.amount("20%") == nil)
}

extension Expected: CustomTestStringConvertible {
    var testDescription: String { file }
}
