import Foundation
import ImageIO
import UniformTypeIdentifiers
import ReceiptCore

let args = Array(CommandLine.arguments.dropFirst())
guard let cmd = args.first else {
    print("使い方: receipt-cli ocr <画像> [--legacy]   画像を OCR して行と座標を JSON で出す")
    exit(2)
}
let legacy = args.contains("--legacy")
var outImage: String?
if let i = args.firstIndex(of: "--out-image"), i + 1 < args.count { outImage = args[i + 1] }
let paths = args.dropFirst().enumerated().filter { !$0.element.hasPrefix("--") && $0.element != outImage }.map(\.element)
let enc = JSONEncoder()
enc.outputFormatting = [.prettyPrinted, .sortedKeys]

switch cmd {
case "ocr":
    for p in paths {
        let r = try await ReceiptOCR.read(url: URL(fileURLWithPath: p), legacy: legacy)
        FileHandle.standardOutput.write(try enc.encode(r))
        print()
    }
case "parse":
    for p in paths {
        let url = URL(fileURLWithPath: p)
        let r = try await ReceiptOCR.read(url: url, legacy: legacy)
        let receipt = ReceiptParser.parse(r)
        if args.contains("--json") {
            // {"aspect":..., "receipt":{...}} を1つ出す(Web 版が使う)
            struct Out: Encodable { var aspect: Double; var receipt: Receipt }
            FileHandle.standardOutput.write(try enc.encode(Out(aspect: r.aspect, receipt: receipt)))
            print()
            if let outImage { try writeJPEG(try ReceiptOCR.loadUpright(url: url, maxSide: 1600), to: outImage) }
        } else {
            printReceipt(receipt, name: url.lastPathComponent)
        }
    }
case "parse-json":
    for p in paths {
        let r = try JSONDecoder().decode(OCRResult.self, from: Data(contentsOf: URL(fileURLWithPath: p)))
        printReceipt(ReceiptParser.parse(r), name: URL(fileURLWithPath: p).lastPathComponent)
    }
default:
    print("知らないコマンド: \(cmd)")
    exit(2)
}

func printReceipt(_ r: Receipt, name: String) {
    print("== \(name)")
    print("  店: \(r.store ?? "?")  日付: \(r.date ?? "?")")
    for i in r.items { print("  - \(i.name)  \(i.price)\(i.discount != 0 ? "  (値引 \(i.discount))" : "")  期限 \(i.expiry ?? "未設定")(\(i.storage?.label ?? "-"))") }
    print("  品目計 \(r.itemsSum) + 外税 \(r.taxExternal) / 合計 \(r.total.map(String.init) ?? "?")  検算: \(r.isConsistent.map { $0 ? "OK" : "NG" } ?? "合計なし")")
}

func writeJPEG(_ img: CGImage, to path: String) throws {
    guard let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { exit(1) }
    CGImageDestinationAddImage(d, img, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
    guard CGImageDestinationFinalize(d) else { exit(1) }
}
