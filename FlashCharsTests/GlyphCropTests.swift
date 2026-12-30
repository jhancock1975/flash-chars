import Testing
import Foundation
import ImageIO
@testable import FlashChars

/// Parts with no Unicode character are cut out of the character they belong to.
struct GlyphCropTests {
    static let db = CharacterDatabase.load()

    /// Walks a breakdown the way the view does, collecting each unencoded node's crop.
    static func crops(_ char: String) -> [(ComponentNode, GlyphCrop?)] {
        var out: [(ComponentNode, GlyphCrop?)] = []
        func walk(_ n: ComponentNode, _ crop: GlyphCrop?) {
            let kids = n.children ?? []
            for (i, k) in kids.enumerated() {
                let c = GlyphCrop.child(of: n, crop: crop, index: i, count: kids.count)
                if !GlyphCropper.canDraw(k) { out.append((k, c)) }
                walk(k, c)
            }
        }
        walk(Decomposer.breakdown(char, in: db), nil)
        return out
    }

    @Test func topOf監IsTheTopOf監() throws {
        let parts = Self.crops("監")
        let top = try #require(parts.first { $0.0.shape?.name.hasPrefix("臥的變形 ") == true })
        #expect(top.1 == GlyphCrop(glyph: "監", steps: [.init(horizontal: false, index: 0, count: 2)]))
        let crop = try #require(top.1)
        let (bitmap, r) = try #require(GlyphCropper.region(crop))
        let whole = try #require(bitmap.inkBounds(in: (0, 0, bitmap.side, bitmap.side)))
        // The top keeps the full width but stops well short of the bottom.
        #expect(r.2 - r.0 > (whole.2 - whole.0) * 8 / 10)
        #expect(r.3 < whole.1 + (whole.3 - whole.1) * 7 / 10)
    }

    /// 𢀳, 𦣞 and 1,800 other parts are in Unicode but not in Apple's fonts, which draw [?].
    @Test func charactersTheFontLacksAreNotDrawnAsText() throws {
        #expect(GlyphCropper.canDraw("皀"))
        #expect(GlyphCropper.canDraw("㇔"))
        #expect(GlyphCropper.canDraw("⬚"))
        #expect(!GlyphCropper.canDraw("𢀳"))
        #expect(GlyphCropper.image(GlyphCrop(glyph: "𢀳")) == nil)
        #expect(GlyphCropper.readable("𢀳 around a dot") == "⬚ around a dot")
        // 姬 = 女 beside 𦣞, so 𦣞 is cut out of 姬.
        let part = try #require(Self.crops("姬").first { $0.0.glyph == "𦣞" })
        #expect(part.1 == GlyphCrop(glyph: "姬", steps: [.init(horizontal: true, index: 1, count: 2)]))
    }

    @Test func interlockingPartsAreNotCut() throws {
        // 愛's top wraps around 夂, so no straight line separates them: the app draws
        // the top from its pieces instead of slicing through 心.
        let top = try #require(Self.crops("愛").first { $0.0.shape?.name.hasPrefix("愛字頭 ") == true })
        let crop = try #require(top.1)
        #expect(GlyphCropper.region(crop) == nil)
        #expect(top.0.children?.isEmpty == false)
    }

    @Test func dumpForReview() throws {
        guard let dir = ProcessInfo.processInfo.environment["GLYPH_CROP_DIR"] else { return }
        for ch in ["監", "愛", "鬱", "麼", "姬", "同", "夏", "幽", "艮"] {
            for (n, (node, crop)) in Self.crops(ch).enumerated() {
                guard let crop, let img = GlyphCropper.image(crop) else { continue }
                let url = URL(fileURLWithPath: dir).appendingPathComponent("\(ch)-\(n)-\(node.shape?.name.split(separator: " ").first ?? "x").png")
                let d = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
                CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d)
            }
        }
    }

    @Test func coverageAcrossCommonCharacters() {
        // Every character with a reading: how many unencoded parts still have no picture.
        var cut = 0, pieces = 0, none = 0
        // Every tenth character with a reading keeps this quick; the full run was 66 s.
        let chars = Self.db.info.keys.sorted().filter { !(Self.db.info[$0]?.zhuyin.isEmpty ?? true) }
        for char in stride(from: 0, to: chars.count, by: 10).map({ chars[$0] }) {
            for (node, crop) in Self.crops(char) {
                if let crop, GlyphCropper.region(crop) != nil { cut += 1 }
                else if node.children?.isEmpty == false { pieces += 1 }
                else { none += 1; print("GLYPHCROP none \(char) \(node.glyph ?? "id") \(node.id)") }
            }
        }
        print("GLYPHCROP coverage cut=\(cut) pieces=\(pieces) none=\(none)")
        // Nothing is left as an empty box.
        #expect(none == 0)
        #expect(cut + pieces > 1000)
    }
}
