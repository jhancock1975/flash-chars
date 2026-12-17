import Testing
import UIKit
@testable import FlashChars

struct HandwritingTests {
    @Test func acceptedFormsIncludeKangxiBlockAndVariants() {
        let 水 = RadicalStore.radical(number: 85)!
        #expect(HandwritingRecognizer.accepted(for: 水) == ["水", "\u{2F54}", "氵"])
        #expect(HandwritingRecognizer.kangxiForm(number: 1) == "\u{2F00}")
        #expect(HandwritingRecognizer.kangxiForm(number: 214) == "\u{2FD5}")
        #expect(HandwritingRecognizer.kangxiForm(number: 215) == "")
    }

    @Test func judgingCandidates() {
        let 水 = RadicalStore.radical(number: 85)!
        #expect(HandwritingRecognizer.isCorrect(["永", "水"], for: 水))
        #expect(HandwritingRecognizer.isCorrect(["氵"], for: 水))
        #expect(HandwritingRecognizer.isCorrect(["\u{2F54}"], for: 水))
        #expect(!HandwritingRecognizer.isCorrect(["木", "冰"], for: 水))
        #expect(!HandwritingRecognizer.isCorrect([], for: 水))
        let 邑 = RadicalStore.radical(number: 163)!
        #expect(HandwritingRecognizer.isCorrect(["阝"], for: 邑))
    }

    /// Measures Vision on clean system-font glyphs at canvas size. This is an upper
    /// bound for finger handwriting; the rate is printed, the floor is deliberately modest.
    @Test func recognisesRenderedRadicals() {
        var failures: [String] = []
        for r in RadicalStore.all {
            let image = Self.render(r.char)
            let candidates = HandwritingRecognizer.candidates(in: image)
            if !HandwritingRecognizer.isCorrect(candidates, for: r) {
                failures.append("\(r.number)\(r.char)->\(candidates.first ?? "-")")
            }
        }
        let hits = RadicalStore.all.count - failures.count
        let rate = Double(hits) / Double(RadicalStore.all.count)
        print("VISION-HIT-RATE \(hits)/\(RadicalStore.all.count) = \(Int((rate * 100).rounded()))%")
        print("VISION-FAILURES \(failures.joined(separator: " "))")
        #expect(rate > 0.4)
    }

    static func render(_ text: String, side: CGFloat = 300) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: side * 0.6, weight: .regular),
                .foregroundColor: UIColor.black,
            ]
            let s = NSAttributedString(string: text, attributes: attrs)
            let size = s.size()
            s.draw(at: CGPoint(x: (side - size.width) / 2, y: (side - size.height) / 2))
        }
    }
}
