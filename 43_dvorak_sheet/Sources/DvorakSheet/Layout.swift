// Programmer Dvorak の配列データ。キーの中身・位置・分類はこのファイルだけ見れば分かる。
// 物理キーは Mac の ANSI(US)配列。keyCode は押されたキーを光らせるのに使う。

enum Kind: CaseIterable {
    case bracket, op, punct, digit, letter, mod
    var label: String {
        switch self {
        case .bracket: return "括弧"
        case .op: return "演算子"
        case .punct: return "区切り・その他"
        case .digit: return "数字(Shift)"
        case .letter: return "文字"
        case .mod: return "修飾"
        }
    }
}

func kind(of s: String) -> Kind {
    if s.count != 1 { return .mod }
    let c = Character(s)
    if "()[]{}<>".contains(c) { return .bracket }
    if "=+-*/%&|^!~".contains(c) { return .op }
    if c.isNumber { return .digit }
    if c.isLetter { return .letter }
    return .punct
}

struct Key: Identifiable {
    let id: Int          // Mac の keyCode
    let base: String     // そのまま押した字(修飾キーは名前)
    let shift: String    // Shift で出る字(修飾キーは "")
    var width: Double = 1
    var isMod: Bool { shift.isEmpty }
}

private func row(_ pairs: String, _ codes: [Int]) -> [Key] {
    // "$~ &% [7" のように「素の字・Shift の字」の2文字を空白区切りで書く
    zip(pairs.split(separator: " "), codes).map { p, c in
        Key(id: c, base: String(p.first!), shift: String(p.last!))
    }
}

let keyboard: [[Key]] = [
    row("$~ &% [7 {5 }3 (1 =9 *0 )2 +4 ]6 !8 #`", [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24])
        + [Key(id: 51, base: "delete", shift: "", width: 2)],
    [Key(id: 48, base: "tab", shift: "", width: 1.5)]
        + row(";: ,< .> pP yY fF gG cC rR lL /? @^ \\|", [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42])
            .map { k in k.id == 42 ? Key(id: 42, base: k.base, shift: k.shift, width: 1.5) : k },
    [Key(id: 57, base: "caps", shift: "", width: 1.75)]
        + row("aA oO eE uU iI dD hH tT nN sS -_", [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39])
        + [Key(id: 36, base: "return", shift: "", width: 2.25)],
    [Key(id: 56, base: "shift", shift: "", width: 2.25)]
        + row("'\" qQ jJ kK xX bB mM wW vV zZ", [6, 7, 8, 9, 11, 45, 46, 43, 47, 44])
        + [Key(id: 60, base: "shift", shift: "", width: 2.75)],
    [Key(id: 63, base: "fn", shift: ""), Key(id: 59, base: "control", shift: ""),
     Key(id: 58, base: "option", shift: ""), Key(id: 55, base: "command", shift: "", width: 1.25),
     Key(id: 49, base: "", shift: "", width: 5.5),
     Key(id: 54, base: "command", shift: "", width: 1.25), Key(id: 61, base: "option", shift: ""),
     Key(id: 123, base: "←", shift: ""), Key(id: arrowPair, base: "↑↓", shift: ""), Key(id: 124, base: "→", shift: "")],
]

let arrowPair = -1   // ↑(126) と ↓(125) を縦に半分ずつ置く枠
let shiftCodes: Set<Int> = [56, 60]

// 早見の帯に並べる記号(並びは分類ごと)
let symbolGroups: [(Kind, [String])] = [
    (.bracket, ["(", ")", "[", "]", "{", "}", "<", ">"]),
    (.op, ["=", "+", "-", "*", "/", "%", "&", "|", "^", "!", "~"]),
    (.punct, [";", ":", ",", ".", "'", "\"", "`", "?", "_", "@", "#", "$", "\\"]),
]

// 字 → (keyCode, Shift が要るか)
func locate(_ s: String) -> (code: Int, shifted: Bool)? {
    for r in keyboard { for k in r where !k.isMod {
        if k.base == s { return (k.id, false) }
        if k.shift == s { return (k.id, true) }
    } }
    return nil
}

// 「3 の位置」のように、QWERTY の刻印で場所を言うための表
let qwertyName: [Int: String] = [
    50: "`", 18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0", 27: "-", 24: "=",
    12: "Q", 13: "W", 14: "E", 15: "R", 17: "T", 16: "Y", 32: "U", 34: "I", 31: "O", 35: "P", 33: "[", 30: "]", 42: "\\",
    0: "A", 1: "S", 2: "D", 3: "F", 5: "G", 4: "H", 38: "J", 40: "K", 37: "L", 41: ";", 39: "'",
    6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 45: "N", 46: "M", 43: ",", 47: ".", 44: "/",
]
