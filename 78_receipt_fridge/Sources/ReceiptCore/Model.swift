import Foundation

/// 正規化座標 (0...1)。y は画像の上が 0（下向き）。
public struct Pt: Codable, Sendable, Equatable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

/// 傾いた四角形。順番は 左上・右上・右下・左下。
public typealias Quad = [Pt]

/// OCR が返した1行（文字と、その位置）。
public struct OCRLine: Codable, Sendable {
    public var text: String
    public var quad: Quad
    public init(text: String, quad: Quad) { self.text = text; self.quad = quad }
}

public struct OCRResult: Codable, Sendable {
    /// 画像の 幅 / 高さ。正規化座標を実寸の比に戻すのに使う。
    public var aspect: Double
    public var lines: [OCRLine]
    public init(aspect: Double, lines: [OCRLine]) { self.aspect = aspect; self.lines = lines }
}

/// 食品を置く場所。
public enum Storage: String, Codable, Sendable, CaseIterable {
    case fridge, freezer, room
    public var label: String {
        switch self { case .fridge: "冷蔵室"; case .freezer: "冷凍室"; case .room: "常温の棚" }
    }
}

public struct ReceiptItem: Codable, Sendable, Identifiable, Equatable {
    public var id = UUID()
    public var name: String
    /// 値引き後の金額。
    public var price: Int
    /// 値引き額（0 以下）。
    public var discount: Int
    /// 写真の上で、この品目の元になった行。
    public var boxes: [Quad]
    /// 賞味期限 "2026-11-27"。レシートには載らないので、品名の目安表から推定するか、手で入れる。
    public var expiry: String?
    /// 目安表から推定したときの日数(手で直しても残る。表に無ければ nil)
    public var shelfDays: Int?
    public var storage: Storage?
    /// 食べた(冷蔵庫から出した)
    public var eaten: Bool?

    public init(name: String, price: Int, discount: Int = 0, boxes: [Quad] = []) {
        self.name = name; self.price = price; self.discount = discount; self.boxes = boxes
    }
}

public struct Receipt: Codable, Sendable, Equatable {
    public var store: String?
    /// "2026-11-27"
    public var date: String?
    public var items: [ReceiptItem]
    /// 外税の消費税額（内税なら 0）。
    public var taxExternal: Int
    public var total: Int?

    public init(store: String? = nil, date: String? = nil, items: [ReceiptItem] = [],
                taxExternal: Int = 0, total: Int? = nil) {
        self.store = store; self.date = date; self.items = items
        self.taxExternal = taxExternal; self.total = total
    }

    public var itemsSum: Int { items.reduce(0) { $0 + $1.price } }

    /// 検算: 品目の合計 + 外税 = 合計 になるか。合計が読めていなければ nil。
    public var isConsistent: Bool? {
        guard let total else { return nil }
        return itemsSum + taxExternal == total
    }
}
