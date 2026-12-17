import Foundation

/// 日本のレシートの言い回しに関する規則を集めた場所。調整するときはここだけ見る。
enum Rules {
    /// 全角を半角にし、OCR がよく間違える「¥」を揃える。
    static func normalize(_ s: String) -> String {
        var t = s.precomposedStringWithCompatibilityMapping
        t = t.replacingOccurrences(of: "·", with: "¥").replacingOccurrences(of: "•", with: "¥")
        return t
    }

    /// 濁点・半濁点を取る。OCR は「ヒ」と「ビ」を取り違えやすいので、店名の照合にだけ使う。
    static func stripVoicing(_ s: String) -> String {
        String(String.UnicodeScalarView(s.decomposedStringWithCanonicalMapping.unicodeScalars.filter { $0.value != 0x3099 && $0.value != 0x309A }))
            .precomposedStringWithCanonicalMapping
    }

    /// 空白を全部除いた比較用の文字列。
    static func squash(_ s: String) -> String {
        normalize(s).filter { !$0.isWhitespace }
    }

    // 金額だけのセル:  ¥188  -69  ¥-28  198※  124軽  ¥22)  ¥396-
    static let amountRegex = try! NSRegularExpression(
        pattern: #"^[*※軽◆]?([-▲△]?)[¥+]?([-▲△]?)(\d{1,3}(?:,\d{3})+|\d+)[-]?[*※軽]?\)?$"#)

    /// 金額セルなら (金額, マイナスか) を返す。
    static func amount(_ text: String) -> (value: Int, negative: Bool)? {
        let t = squash(text)
        let r = NSRange(t.startIndex..., in: t)
        guard let m = amountRegex.firstMatch(in: t, range: r), m.range.location != NSNotFound else { return nil }
        func g(_ i: Int) -> String { Range(m.range(at: i), in: t).map { String(t[$0]) } ?? "" }
        guard let v = Int(g(3).replacingOccurrences(of: ",", with: "")) else { return nil }
        return (v, !g(1).isEmpty || !g(2).isEmpty)
    }

    // 行の種類 -----------------------------------------------------------------

    enum Kind { case item, discount, subtotal, total, taxExternal, taxInfo, noAmount, other }

    static func kind(of squashed: String) -> Kind {
        let t = squashed
        if t.range(of: #"https?:|www\.|ありがとう|です。?$|ます。?$|ました|ください|いたします|願います|致します|[*※★]印|\[\*\]|マーク|再発行"#,
                   options: .regularExpression) != nil { return .noAmount }
        // 「249 50%引 1個」のような、数字と記号だけの補足行
        let rest = t.replacingOccurrences(of: #"[0-9%個点引x×@¥,.\-/]"#, with: "", options: .regularExpression)
        if rest.isEmpty { return .noAmount }

        if t.range(of: #"^[(]?(税合計|内消費税|内税|内税額)"#, options: .regularExpression) != nil { return .taxInfo }
        if t.range(of: #"^[(]"#, options: .regularExpression) != nil, t.contains("税") { return .taxInfo }
        if t.range(of: #"^(お買上げ?合計|お買い上げ?合計|総合計|合計)"#, options: .regularExpression) != nil { return .total }
        if t.contains("小計") || t.contains("小") && t.hasSuffix("計") { return .subtotal }
        if t.contains("対象") || t.contains("タイショウ") || t.contains("对象") { return .other }
        if t.contains("外税") || t.contains("消費税") || t.contains("梢費税") || t.contains("税等") { return .taxExternal }
        if t.contains("割引") || t.contains("値引") || t.contains("引") && t.contains("%") { return .discount }
        if t.range(of: #"お預|お釣|釣|現金|クレジット|ポイント|レジ|責|領収|POS|レシート|登録|TEL|電話|No\.|NO\."#, options: .regularExpression) != nil { return .other }
        if t.range(of: #"[ぁ-んァ-ヶ一-龠A-Za-z]{2,}"#, options: .regularExpression) != nil { return .item }
        return .other
    }

    /// 品名の先頭・末尾の記号を落とす。
    static func cleanName(_ s: String) -> String {
        var t = normalize(s)
        t = t.replacingOccurrences(of: #"^[\s◆◇●○■□▲△*※]*(内\*)?[\s*※]*"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"[\s*※軽]+$"#, with: "", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }

    // 店名 ---------------------------------------------------------------------

    static let chains: [(pattern: String, name: String)] = [
        ("ヒライ", "ヒライ"), ("LAWSON|ローソン", "ローソン"), ("セブン[-ー]?イレブン|7-?ELEVEN", "セブン-イレブン"),
        ("ファミリーマート|ファミマ|FamilyMart", "ファミリーマート"), ("トライアル|TRIAL", "トライアル"),
        ("コスモス", "コスモス"), ("イオン|AEON", "イオン"), ("ミニストップ", "ミニストップ"),
        ("マルショク", "マルショク"), ("ダイレックス", "ダイレックス"), ("ドン・?キホーテ", "ドン・キホーテ"),
    ]
}
