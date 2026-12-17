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

// MARK: 目安表と冷蔵庫

@Test(arguments: [
    ("牛乳", 7, Storage.fridge), ("ベルギーチョコプリン", 3, .fridge), ("チーズあんまんじゅう", 4, .room),
    ("ホットコーヒーL", 0, .room), ("焼売", 3, .fridge), ("コーンスナック", 90, .room),
    ("豚バラ肉", 4, .fridge), ("冷凍餃子", 3, .fridge),
])
func shelfLifeTable(_ c: (String, Int, Storage)) throws {
    let e = try #require(ShelfLife.estimate(name: c.0))
    #expect(e.days == c.1)
    #expect(e.storage == c.2)
}

@Test func shelfLifeUnknown() {
    #expect(ShelfLife.estimate(name: "ほげふが") == nil)
    #expect(ShelfLife.estimate(name: "") == nil)
}

@Test func dayArithmetic() {
    #expect(Day.add(3, to: "2026-11-29") == "2026-12-02")
    #expect(Day.add(0, to: "2026-12-17") == "2026-12-17")
    #expect(Day.between("2026-12-17", "2026-12-20") == 3)
    #expect(Day.between("2026-12-20", "2026-12-17") == -3)
}

@Test func expiryEstimatedAtParse() throws {
    let r = ReceiptParser.parse(try load("20261217_IMG_0580"))
    #expect(r.items[0].expiry == "2026-12-20")   // プリン 3日
    #expect(r.items[1].storage == .room)        // 缶コーヒーは常温
}

@Test func fridgeContentsAndFreshness() {
    var r = Receipt(store: "店", date: "2026-12-10", items: [
        ReceiptItem(name: "牛乳", price: 200),
        ReceiptItem(name: "プリン", price: 150),
        ReceiptItem(name: "ほげ", price: 100),
    ])
    r.estimateExpiries()   // 牛乳 12/17, プリン 12/13, ほげ 未設定
    var later = Receipt(store: "店", date: "2026-12-20", items: [ReceiptItem(name: "卵", price: 250)])
    later.estimateExpiries()

    // 12/12: プリンは残り1日(soon)、牛乳は5日(week)、ほげは未設定。12/20 の卵はまだ買っていない。
    let d12 = Fridge.contents([r, later], on: "2026-12-12")
    #expect(d12.map(\.name) == ["プリン", "牛乳", "ほげ"])
    #expect(d12.map(\.freshness) == [.soon, .week, .unknown])

    // 12/14: プリンは期限切れ(捨てる額 150)、牛乳は残り3日。
    let d14 = Fridge.contents([r, later], on: "2026-12-14")
    #expect(d14[0].freshness == .expired && d14[0].daysLeft == -1)
    #expect(Fridge.wasteYen(d14) == 150)

    // 食べたものは冷蔵庫から消え、捨てる額にも入らない。
    r.items[1].eaten = true
    #expect(Fridge.contents([r], on: "2026-12-14").map(\.name) == ["牛乳", "ほげ"])
    #expect(Fridge.wasteYen(Fridge.contents([r], on: "2026-12-14")) == 0)

    // 12/20 に卵を買うと、その日から冷蔵庫に入る(卵 14日 → 残り14日 = fine)。
    #expect(Fridge.contents([r, later], on: "2026-12-20").contains { $0.name == "卵" && $0.freshness == .fine })
}
