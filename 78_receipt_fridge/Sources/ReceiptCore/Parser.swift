import Foundation

public enum ReceiptParser {
    public static func parse(_ ocr: OCRResult) -> Receipt {
        let cells = Layout.cells(ocr)
        var receipt = Receipt()
        receipt.date = findDate(cells)

        // 金額セル(右側の列にある数字だけのセル)と、それ以外(ラベル)に分ける。
        // 列の位置は「¥付きの金額」の中央値。隅に別のレシートが写っていても引きずられない。
        guard !cells.isEmpty else { return receipt }
        let cand = cells.compactMap { c in Rules.amount(c.text).map { (cell: c, a: $0) } }
        let yen = cand.filter { Rules.squash($0.cell.text).contains("¥") }.map(\.cell.cx).sorted()
        let all = cand.map(\.cell.cx).sorted()
        let colX = (yen.isEmpty ? all : yen).isEmpty ? Double.infinity : (yen.isEmpty ? all : yen)[(yen.isEmpty ? all : yen).count / 2]
        var amounts: [(cell: Cell, value: Int, negative: Bool)] = []
        var labels: [Cell] = []
        for c in cells {
            if c.cx > colX - 0.10, let a = Rules.amount(c.text) { amounts.append((c, a.value, a.negative)) }
            else { labels.append(c) }
        }
        let rows = Layout.rows(labels)
        let texts = rows.map { Rules.squash($0.map(\.text).joined(separator: " ")) }
        receipt.store = findStore(texts)

        // 品目は日付の行より後ろ。日付が読めなければ「領収・レジ」などの見出しの後ろ。
        let dateRe = #"\d{4}[年/\-]\d{1,2}[月/\-]\d{1,2}"#
        let headRe = #"領収|レシート|レジ|POS|登録番号|TEL|電話"#
        let firstFooter = texts.firstIndex {
            let k = Rules.kind(of: $0)
            return k == .subtotal || k == .total || k == .taxExternal
        } ?? texts.count
        let start = texts.firstIndex { $0.range(of: dateRe, options: .regularExpression) != nil }
            ?? (0..<firstFooter).last { texts[$0].range(of: headRe, options: .regularExpression) != nil } ?? -1
        let first = start + 1
        guard first < rows.count else { return receipt }

        let kinds = (first..<rows.count).map { Rules.kind(of: texts[$0]) }
        let ys = (first..<rows.count).map { rows[$0].map(\.cy).reduce(0, +) / Double(rows[$0].count) }
        let gaps = zip(ys.dropFirst(), ys).map { $0 - $1 }.sorted()
        let pitch = gaps.isEmpty ? 0.02 : max(0.008, gaps[gaps.count / 2])

        // 品名の行と金額セルを、順序を保ったまま近いもの同士で組にする。
        let usable = amounts.filter { $0.cell.cy > ys[0] - 0.3 * pitch }.sorted { $0.cell.cy < $1.cell.cy }
        let pairing = align(rowY: ys, kinds: kinds, amountY: usable.map { $0.cell.cy }, pitch: pitch)

        if ProcessInfo.processInfo.environment["RCPT_DEBUG"] != nil {
            for (k, kind) in kinds.enumerated() {
                let j = pairing[k]
                let a = j.map { "\(usable[$0].negative ? "-" : "")\(usable[$0].value)" } ?? "-"
                print(String(format: "  [%@] y=%.3f %@  => %@", "\(kind)", ys[k], texts[first + k], a))
            }
            print("  start=\(start) firstFooter=\(firstFooter) pitch=\(pitch) amounts=\(usable.map { "\($0.value)@\(String(format: "%.3f", $0.cell.cy))" })")
        }
        var items: [ReceiptItem] = []
        var tax = 0
        var seenTotal = false
        var closed = false   // 品目を並べ終えた(最初の品目のあとに、小計・合計・税の行が来た)
        for (k, kind) in kinds.enumerated() {
            let row = rows[first + k]
            guard let j = pairing[k] else { continue }
            if !items.isEmpty, [.subtotal, .total, .taxExternal].contains(kind) { closed = true }
            let value = usable[j].value, neg = usable[j].negative
            let boxes = row.map(\.quad) + [usable[j].cell.quad]
            switch kind {
            case .item where !closed:
                let name = Rules.cleanName(row.map(\.text).joined(separator: " "))
                items.append(ReceiptItem(name: name, price: neg ? -value : value, boxes: boxes))
            case .discount where !closed:
                guard !items.isEmpty else { break }
                items[items.count - 1].price -= value
                items[items.count - 1].discount -= value
                items[items.count - 1].boxes += boxes
            case .total where !seenTotal:
                receipt.total = value; seenTotal = true
            case .taxExternal where !seenTotal:
                tax += value
            default: break
            }
        }
        receipt.items = items
        receipt.taxExternal = tax
        receipt.estimateExpiries()
        return receipt
    }

    /// 行 i と金額 j を、上から順に1対1で組にする(DP)。組にしない行・金額には罰を付ける。
    /// 返り値: 行ごとの金額の番号 (組にならなければ nil)。
    static func align(rowY: [Double], kinds: [Rules.Kind], amountY: [Double], pitch: Double) -> [Int?] {
        let n = rowY.count, m = amountY.count
        let skipAmount = 1.3
        func skipRow(_ i: Int) -> Double { kinds[i] == .noAmount ? 0 : (kinds[i] == .other ? 0.5 : 1.3) }
        func pair(_ i: Int, _ j: Int) -> Double? {
            if kinds[i] == .noAmount { return nil }
            let d = abs(rowY[i] - amountY[j]) / pitch
            return d <= 2.2 ? d : nil
        }
        var dp = Array(repeating: Array(repeating: 0.0, count: m + 1), count: n + 1)
        for i in 0...n { for j in 0...m {
            if i == 0 && j == 0 { continue }
            var best = Double.infinity
            if i > 0 { best = min(best, dp[i - 1][j] + skipRow(i - 1)) }
            if j > 0 { best = min(best, dp[i][j - 1] + skipAmount) }
            if i > 0, j > 0, let c = pair(i - 1, j - 1) { best = min(best, dp[i - 1][j - 1] + c) }
            dp[i][j] = best
        } }
        var out = Array<Int?>(repeating: nil, count: n)
        var i = n, j = m
        while i > 0 || j > 0 {
            if i > 0, j > 0, let c = pair(i - 1, j - 1), abs(dp[i][j] - (dp[i - 1][j - 1] + c)) < 1e-9 {
                out[i - 1] = j - 1; i -= 1; j -= 1
            } else if i > 0, abs(dp[i][j] - (dp[i - 1][j] + skipRow(i - 1))) < 1e-9 { i -= 1 }
            else { j -= 1 }
        }
        return out
    }

    static func findDate(_ cells: [Cell]) -> String? {
        let re = try! NSRegularExpression(pattern: #"(20\d{2})[年/.\-](\d{1,2})[月/.\-](\d{1,2})"#)
        for c in cells {
            let t = Rules.squash(c.text)
            if let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
               let y = Range(m.range(at: 1), in: t), let mo = Range(m.range(at: 2), in: t), let d = Range(m.range(at: 3), in: t),
               let mi = Int(t[mo]), let di = Int(t[d]), (1...12).contains(mi), (1...31).contains(di) {
                return String(format: "%@-%02d-%02d", String(t[y]), mi, di)
            }
        }
        return nil
    }

    static func findStore(_ rowTexts: [String]) -> String? {
        let all = Rules.stripVoicing(rowTexts.joined(separator: "\n"))
        for (pattern, name) in Rules.chains
        where all.range(of: Rules.stripVoicing(pattern), options: [.regularExpression, .caseInsensitive]) != nil {
            return name
        }
        // チェーン名が読めなければ「○○店」の行を店名の手がかりにする。
        return rowTexts.prefix(12).first { $0.range(of: #"^[^\d]{2,10}店$"#, options: .regularExpression) != nil }
    }
}
