import Foundation

/// 期限までの残り日数による段階。
public enum Freshness: String, Codable, Sendable {
    case expired   // 期限切れ
    case today     // 今日まで
    case soon      // 1〜2日
    case week      // 3〜6日
    case fine      // 7日以上
    case unknown   // 期限が未設定

    public init(daysLeft: Int?) {
        switch daysLeft {
        case nil: self = .unknown
        case let d? where d < 0: self = .expired
        case 0?: self = .today
        case let d? where d <= 2: self = .soon
        case let d? where d <= 6: self = .week
        default: self = .fine
        }
    }
}

public struct FridgeItem: Identifiable, Sendable {
    public var id: UUID            // ReceiptItem の id
    public var name: String
    public var price: Int
    public var store: String?
    public var bought: String
    public var expiry: String?
    public var daysLeft: Int?
    public var storage: Storage
    public var freshness: Freshness
}

public enum Fridge {
    /// 指定した日(シミュレートする「今日」)に冷蔵庫の中にあるもの。
    /// 購入日がその日より後のもの、食べたものは入らない。期限が近い順(未設定は最後)。
    public static func contents(_ receipts: [Receipt], on day: String) -> [FridgeItem] {
        var out: [FridgeItem] = []
        for r in receipts {
            guard let bought = r.date, let ago = Day.between(bought, day), ago >= 0 else { continue }
            for it in r.items where it.eaten != true && !it.name.isEmpty {
                let left = it.expiry.flatMap { Day.between(day, $0) }
                out.append(FridgeItem(id: it.id, name: it.name, price: it.price, store: r.store, bought: bought,
                                      expiry: it.expiry, daysLeft: left, storage: it.storage ?? .fridge,
                                      freshness: Freshness(daysLeft: left)))
            }
        }
        return out.sorted { ($0.daysLeft ?? Int.max) < ($1.daysLeft ?? Int.max) }
    }

    /// 期限切れのまま残っているものの金額(捨てることになる額)。
    public static func wasteYen(_ items: [FridgeItem]) -> Int {
        items.filter { $0.freshness == .expired }.reduce(0) { $0 + $1.price }
    }
}
