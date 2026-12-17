import Foundation

/// 品名 → 賞味(消費)期限の目安日数の表。レシートに期限は載らないので、購入日 + 日数で推定する。
/// 上にあるものが先に当たる。特別なもの(「ホットコーヒー」)を一般的なもの(「コーヒー」)より上に置く。
/// 数字は一般的な目安で、開封前・買った当日の保存を想定。正確な期限ではないので、画面で直せる。
public enum ShelfLife {
    public struct Entry: Sendable { public let pattern: String; public let days: Int; public let storage: Storage }

    static let table: [Entry] = [
        // その場で飲む・当日中
        .init(pattern: "ホット|アイス?コーヒー.*[SMLR]$|7カフェ|カフェ", days: 0, storage: .room),
        .init(pattern: "弁当|おにぎり|おむすび|サンド|寿司|ロール|惣菜|唐揚|コロッケ|フライ", days: 1, storage: .fridge),
        // 和菓子(「チーズあん」が「チーズ」に当たらないよう、チーズより上に置く)
        .init(pattern: "まんじゅう|マンジュウ|饅頭|大福|どら焼|団子|もち", days: 4, storage: .room),
        // 冷蔵の生もの・デザート
        .init(pattern: "生バウム|生クリーム|シュー|ケーキ|プリン|ゼリー|ティラミス|パフェ", days: 3, storage: .fridge),
        .init(pattern: "茶碗蒸し|焼売|シュウマイ|餃子|ギョウザ|つけ麺|ラーメン|うどん|そば|パスタ|麺", days: 3, storage: .fridge),
        .init(pattern: "刺身|魚|さば|鯖|さけ|鮭|サーモン|エビ|海老|イカ|タコ|マグロ|まぐろ", days: 2, storage: .fridge),
        .init(pattern: "牛乳|ミルク|豆乳", days: 7, storage: .fridge),
        .init(pattern: "肉|豚|牛|鶏|ひき|ベーコン|ハム|ソーセージ|ウインナー", days: 4, storage: .fridge),
        .init(pattern: "豆腐|油揚|厚揚|もやし", days: 4, storage: .fridge),
        .init(pattern: "ヨーグルト|ヨーグ", days: 10, storage: .fridge),
        .init(pattern: "納豆", days: 10, storage: .fridge),
        .init(pattern: "卵|たまご|玉子", days: 14, storage: .fridge),
        .init(pattern: "チーズ", days: 30, storage: .fridge),
        .init(pattern: "漬物|キムチ|佃煮", days: 14, storage: .fridge),
        .init(pattern: "レタス|キャベツ|トマト|きゅうり|ほうれん|小松菜|ねぎ|サラダ|野菜", days: 5, storage: .fridge),
        .init(pattern: "にんじん|人参|大根|なす|ピーマン|ブロッコリー", days: 10, storage: .fridge),
        .init(pattern: "バナナ|いちご|ぶどう|みかん|りんご|果物|フルーツ", days: 5, storage: .fridge),
        // 冷凍
        .init(pattern: "冷凍|アイスクリーム|アイス|氷", days: 90, storage: .freezer),
        // 常温
        .init(pattern: "食パン|パン|ベーグル|蒸しパン|バウム|カレーパン", days: 3, storage: .room),
        .init(pattern: "たまねぎ|玉ねぎ|じゃがいも|さつまいも|かぼちゃ", days: 30, storage: .room),
        .init(pattern: "スナック|ポテト|せんべい|クッキー|ビスケット|グミ|キャンディ|飴", days: 90, storage: .room),
        .init(pattern: "チョコ", days: 180, storage: .room),
        .init(pattern: "カップ麺|カップ|インスタント|レトルト|缶詰|缶|ジョージア|お茶|ミネラル|天然水|ジュース|コーラ|コーヒー|紅茶|ペット", days: 180, storage: .room),
        .init(pattern: "米|パスタ|そうめん|乾麺|調味|醤油|味噌|砂糖|塩|油", days: 365, storage: .room),
    ]

    /// 品名から目安を探す。表に無ければ nil。
    public static func estimate(name: String) -> (days: Int, storage: Storage)? {
        let n = Rules.normalize(name).filter { !$0.isWhitespace }
        guard !n.isEmpty else { return nil }
        for e in table where n.range(of: e.pattern, options: .regularExpression) != nil {
            return (e.days, e.storage)
        }
        return nil
    }
}

extension Receipt {
    /// 期限が未設定の品目に、購入日 + 目安日数で期限を入れる。手で入れた期限は上書きしない。
    /// - Parameter overwrite: true なら推定済みの期限も入れ直す(手で直したかは区別できないので注意)。
    public mutating func estimateExpiries(overwrite: Bool = false) {
        guard let bought = date else { return }
        for i in items.indices {
            guard overwrite || items[i].expiry == nil, let e = ShelfLife.estimate(name: items[i].name) else { continue }
            items[i].shelfDays = e.days
            items[i].storage = items[i].storage ?? e.storage
            items[i].expiry = Day.add(e.days, to: bought)
        }
    }
}

/// "yyyy-MM-dd" の日付を、時刻やタイムゾーンに左右されずに扱う。
public enum Day {
    private static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    public static func date(_ s: String) -> Date? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }
    public static func string(_ d: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    public static func add(_ days: Int, to s: String) -> String? {
        date(s).flatMap { cal.date(byAdding: .day, value: days, to: $0) }.map(string)
    }
    /// b - a (日数)
    public static func between(_ a: String, _ b: String) -> Int? {
        guard let x = date(a), let y = date(b) else { return nil }
        return cal.dateComponents([.day], from: x, to: y).day
    }
}
