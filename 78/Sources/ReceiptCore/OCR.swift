import Foundation
import CoreGraphics
import ImageIO
import Vision

public enum ReceiptOCR {
    /// 写真ファイルを、EXIF の向きを直し、長辺 maxSide px までに縮めて読み込む。
    public static func loadUpright(url: URL, maxSide: Int = 3200) throws -> CGImage {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { throw OCRError.unreadable }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
        ]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { throw OCRError.unreadable }
        return img
    }

    /// 写真ファイルを読む。
    public static func read(url: URL, legacy: Bool = false) async throws -> OCRResult {
        try await read(cgImage: loadUpright(url: url), legacy: legacy)
    }

    /// 向きが「上」に直った画像を読む。
    public static func read(cgImage: CGImage, legacy: Bool = false) async throws -> OCRResult {
        let aspect = Double(cgImage.width) / Double(cgImage.height)
        let lines: [OCRLine]
        if !legacy, #available(iOS 26.0, macOS 26.0, *) {
            lines = try await recognizeDocument(cgImage)
        } else {
            lines = try recognizeLegacy(cgImage)
        }
        return OCRResult(aspect: aspect, lines: lines)
    }

    /// iOS 26 / macOS 26 の文書認識。行ごとの傾いた枠が取れる。
    @available(iOS 26.0, macOS 26.0, *)
    private static func recognizeDocument(_ img: CGImage) async throws -> [OCRLine] {
        var req = RecognizeDocumentsRequest()
        req.textRecognitionOptions.recognitionLanguages = [Locale.Language(identifier: "ja-JP"), Locale.Language(identifier: "en-US")]
        let obs = try await req.perform(on: img)
        var out: [OCRLine] = []
        for o in obs {
            for l in o.document.text.lines {
                let p = l.boundingRegion.normalizedPoints
                guard p.count == 4 else { continue }
                // Vision は y が上向き。左上・右上・右下・左下の順に、y を下向きへ直す。
                let quad = p.map { Pt(x: Double($0.x), y: 1 - Double($0.y)) }
                out.append(OCRLine(text: l.transcript, quad: quad))
            }
        }
        return out
    }

    /// 古い OS 用 (VNRecognizeTextRequest)。
    private static func recognizeLegacy(_ img: CGImage) throws -> [OCRLine] {
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.recognitionLanguages = ["ja-JP", "en-US"]
        req.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: img).perform([req])
        return (req.results ?? []).compactMap { o in
            guard let t = o.topCandidates(1).first else { return nil }
            let q = [o.topLeft, o.topRight, o.bottomRight, o.bottomLeft].map { Pt(x: Double($0.x), y: 1 - Double($0.y)) }
            return OCRLine(text: t.string, quad: q)
        }
    }

    public enum OCRError: Error { case unreadable }
}
