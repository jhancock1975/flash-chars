import Foundation
import Testing
#if os(iOS)
import PencilKit
import UIKit
#else
import AppKit
#endif
@testable import FlashChars

struct GlyphMatcherTests {
    static let matcher = GlyphMatcher(radicals: RadicalStore.all)

    #if os(iOS)
    static var fontFamilies: [String] { UIFont.familyNames.sorted() }
    #else
    static var fontFamilies: [String] { NSFontManager.shared.availableFontFamilies.sorted() }
    #endif

    @Test func printsTheFontsAvailable() {
        let wanted = ["pingfang", "hiragino", "songti", "kai", "heiti"]
        for f in Self.fontFamilies where wanted.contains(where: { f.lowercased().contains($0) }) {
            print("FONT-FAMILY \(f)")
        }
    }

    @Test func templatesCoverEveryRadical() {
        #expect(Set(Self.matcher.templates.map(\.number)).count == 214)
        #expect(Self.matcher.templates.count >= 214 + 20)
    }

    @Test func emptyImageHasNoRanking() {
        let blank = GlyphMatcher.render("　", fontName: "PingFangTC-Regular")
        #expect(Self.matcher.rank(blank).isEmpty)
    }

    @Test func aGlyphInTheTemplateFontIsItsOwnNearestMatch() {
        // 月 is both radical 74 and a variant of 肉, so two glyphs tie and one is lost.
        var wrong: [String] = []
        for r in RadicalStore.all {
            let ranked = Self.matcher.rank(GlyphMatcher.render(r.char, fontName: "PingFangTC-Regular"))
            if ranked.first?.number != r.number { wrong.append(r.char) }
        }
        #expect(wrong.count <= 1, "\(wrong)")
    }

    @Test func thinShapesKeepTheirAspect() {
        let ranked = Self.matcher.rank(GlyphMatcher.render("一", fontName: "HiraginoSans-W4"))
        #expect(ranked.prefix(3).contains { $0.number == 1 })
    }

    /// Handwriting stand-in: a different font from the templates, rotated up to 8
    /// degrees, scaled unevenly, with the stroke width varied. Numbers are printed;
    /// the floors are deliberately modest.
    @Test(arguments: ["HiraMinProN-W3", "HiraginoSans-W4"]) func simulatedHandwriting(font: String) {
        var rng = SplitMix(seed: 7)
        let radicals = RadicalStore.all
        var top1 = 0, top3 = 0, falseAccepts = 0, trials = 0
        var missed: [String] = []
        var seconds = 0.0
        for r in radicals {
            let image = Self.jittered(r.char, fontName: font, rng: &rng)
            let t0 = Date()
            let ranked = Self.matcher.rank(image)
            seconds += Date().timeIntervalSince(t0)
            let order = ranked.map(\.number)
            if order.first == r.number { top1 += 1 }
            if order.prefix(3).contains(r.number) { top3 += 1 } else {
                missed.append("\(r.char)->\(RadicalStore.radical(number: order[0])?.char ?? "?")")
            }
            // A drawing of r offered as a random wrong radical.
            for _ in 0..<5 {
                var other = radicals[Int(rng.next() % UInt64(radicals.count))]
                while other.number == r.number { other = radicals[Int(rng.next() % UInt64(radicals.count))] }
                trials += 1
                if order.prefix(3).contains(other.number) { falseAccepts += 1 }
            }
        }
        let n = Double(radicals.count)
        print("MATCHER \(font): top1 \(Int((Double(top1) / n * 100).rounded()))% (\(top1)/214), "
              + "top3 \(Int((Double(top3) / n * 100).rounded()))% (\(top3)/214), "
              + "false-accept \(String(format: "%.1f", Double(falseAccepts) / Double(trials) * 100))% (\(falseAccepts)/\(trials)), "
              + "rank \(String(format: "%.1f", seconds / n * 1000)) ms each")
        print("MATCHER-MISSED \(font): \(missed.joined(separator: " "))")
        #expect(Double(top3) / n > 0.6)
        #expect(Double(falseAccepts) / Double(trials) < 0.05)
    }

    static func jittered(_ glyph: String, fontName: String, rng: inout SplitMix) -> CGImage {
        let side: CGFloat = 300
        let angle = (rng.unit() * 2 - 1) * 8 * .pi / 180
        let sx = 0.88 + rng.unit() * 0.24, sy = 0.88 + rng.unit() * 0.24
        let dx = (rng.unit() - 0.5) * 40, dy = (rng.unit() - 0.5) * 40
        let width = -(rng.unit() * 3)                // negative: fill and stroke; percent of font size
        let image = PlatformRender.image(size: CGSize(width: side, height: side)) { c in
            c.setFillColor(CGColor(gray: 1, alpha: 1))
            c.fill(CGRect(x: 0, y: 0, width: side, height: side))
            c.translateBy(x: side / 2 + dx, y: side / 2 + dy)
            c.rotate(by: angle)
            c.scaleBy(x: sx, y: sy)
            let font = PlatformFont(name: fontName, size: 180)!
            let s = NSAttributedString(string: glyph, attributes: [
                .font: font, .foregroundColor: PlatformColor.black,
                .strokeColor: PlatformColor.black, .strokeWidth: width,
            ])
            let box = s.size()
            s.draw(at: CGPoint(x: -box.width / 2, y: -box.height / 2))
        }
        return image.cgImage!
    }
}

/// A small seeded generator so the measured rates are repeatable.
struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

/// Finger drawings go through InkImage like the Pictures canvas does. The same
/// four-stroke 木 drawn at iPhone size (180pt) and iPad size (270pt) must rank the same.
@MainActor
struct DrawnInkTests {
    #if os(macOS)
    static func drawing(_ strokes: [(CGPoint, CGPoint)], side: CGFloat) -> InkDrawing {
        var d = InkDrawing()
        d.strokes = strokes.map { a, b in
            (0...12).map { i -> CGPoint in
                let t = CGFloat(i) / 12
                return CGPoint(x: (a.x + (b.x - a.x) * t) * side, y: (a.y + (b.y - a.y) * t) * side)
            }
        }
        return d
    }
    #else
    static func drawing(_ strokes: [(CGPoint, CGPoint)], side: CGFloat) -> PKDrawing {
        let ink = PKInk(.pen, color: .black)
        return PKDrawing(strokes: strokes.map { a, b in
            let points = (0...12).map { i -> PKStrokePoint in
                let t = CGFloat(i) / 12
                return PKStrokePoint(location: CGPoint(x: (a.x + (b.x - a.x) * t) * side, y: (a.y + (b.y - a.y) * t) * side),
                                     timeOffset: Double(i) * 0.01, size: CGSize(width: 14, height: 14),
                                     opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
            }
            return PKStroke(ink: ink, path: PKStrokePath(controlPoints: points, creationDate: .now))
        })
    }
    #endif

    static let tree: [(CGPoint, CGPoint)] = [
        (CGPoint(x: 0.15, y: 0.35), CGPoint(x: 0.85, y: 0.35)),
        (CGPoint(x: 0.5, y: 0.1), CGPoint(x: 0.5, y: 0.92)),
        (CGPoint(x: 0.48, y: 0.38), CGPoint(x: 0.15, y: 0.78)),
        (CGPoint(x: 0.52, y: 0.38), CGPoint(x: 0.85, y: 0.78)),
    ]

    @Test(arguments: [120.0, 180.0, 270.0, 400.0]) func treeIsInTheTopThreeAtAnySize(side: Double) throws {
        let ui = try #require(InkImage.render(Self.drawing(Self.tree, side: side)))
        if let dir = ProcessInfo.processInfo.environment["INK_DUMP"] {
            try ui.pngData()?.write(to: URL(fileURLWithPath: "\(dir)/ink-\(Int(side)).png"))
        }
        let image = try #require(ui.cgImage)
        let order = GlyphMatcherTests.matcher.rank(image).map(\.number)
        let place = order.firstIndex(of: 75).map { $0 + 1 } ?? -1
        print("DRAWN-INK side \(side): 木 ranked \(place), top \(order.prefix(3).compactMap { RadicalStore.radical(number: $0)?.char })")
        #expect((1...3).contains(place))
    }
}
