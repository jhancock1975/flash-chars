import CoreGraphics
import CoreText
import Foundation

/// Where a shape with no Unicode character of its own sits inside a character that has one:
/// "the top of 監" is 監 cut top-to-bottom, first part. Only side-by-side and top-to-bottom
/// splits are rectangles, so a path exists only when every step is one of those.
struct GlyphCrop: Hashable, Sendable {
    struct Step: Hashable, Sendable {
        /// True for a side-by-side split (cut across x), false for top-to-bottom (cut across y).
        let horizontal: Bool
        let index: Int
        let count: Int
    }

    let glyph: String
    var steps: [Step] = []

    /// The crop for child `index` of `count` under `parent`, whose own crop (if it cannot be
    /// drawn as text) is `parentCrop`. Nil when the parent's parts are not laid out in a rectangle.
    static func child(of parent: ComponentNode, crop parentCrop: GlyphCrop?, index: Int, count: Int) -> GlyphCrop? {
        let own = GlyphCropper.canDraw(parent) ? parent.glyph.map { GlyphCrop(glyph: $0) } : nil
        guard var base = own ?? parentCrop, count > 1 else { return nil }
        switch parent.layout {
        case "side by side": base.steps.append(Step(horizontal: true, index: index, count: count))
        case "top to bottom": base.steps.append(Step(horizontal: false, index: index, count: count))
        default: return nil
        }
        return base
    }
}

/// Draws a character off screen and cuts out the part a `GlyphCrop` names. Each cut goes
/// through the emptiest line near where the split should fall, so it follows the real gap
/// between the parts instead of slicing through strokes.
enum GlyphCropper {
    static let side = 160

    private final class Box: @unchecked Sendable { let image: CGImage?; init(_ i: CGImage?) { image = i } }
    nonisolated(unsafe) private static let cache = NSCache<NSString, Box>()

    nonisolated(unsafe) private static let drawable = NSCache<NSString, NSNumber>()

    /// False for a character no installed font has: Apple's fonts lack many rare
    /// characters, and draw them as a boxed question mark.
    static func canDraw(_ glyph: String) -> Bool {
        if let hit = drawable.object(forKey: glyph as NSString) { return hit.boolValue }
        let font = CTFontCreateForString(Bitmap.font(size: 40), glyph as CFString,
                                         CFRange(location: 0, length: glyph.utf16.count))
        let ok = CTFontCopyPostScriptName(font) as String != "LastResort"
        drawable.setObject(NSNumber(value: ok), forKey: glyph as NSString)
        return ok
    }

    /// False for a shape Unicode lacks as well as for a character the fonts lack.
    static func canDraw(_ node: ComponentNode) -> Bool { node.glyph.map { canDraw($0) } ?? false }

    /// `text` with a dotted square for each character the fonts lack.
    static func readable(_ text: String) -> String {
        String(text.map { $0.isASCII || canDraw(String($0)) ? $0 : "⬚" })
    }

    static func image(_ crop: GlyphCrop) -> CGImage? {
        let key = "\(crop.glyph)|\(crop.steps.map { "\($0.horizontal ? "h" : "v")\($0.index)/\($0.count)" }.joined(separator: ","))" as NSString
        if let hit = cache.object(forKey: key) { return hit.image }
        let made = render(crop)
        cache.setObject(Box(made), forKey: key)
        return made
    }

    /// The pixel rectangle (x0, y0, x1, y1), y down, of the cropped part, or nil if the
    /// glyph has no ink there. Exposed for tests.
    static func region(_ crop: GlyphCrop) -> (bitmap: Bitmap, rect: (Int, Int, Int, Int))? {
        regionAndCuts(crop).map { ($0.bitmap, $0.rect) }
    }

    /// A cut line: the part lies on the side of `pos` that `after` says (x or y >= pos when true).
    struct Cut { let horizontal: Bool; let pos: Int; let after: Bool }

    static func regionAndCuts(_ crop: GlyphCrop) -> (bitmap: Bitmap, rect: (Int, Int, Int, Int), cuts: [Cut])? {
        guard canDraw(crop.glyph), let bitmap = Bitmap(glyph: crop.glyph, side: side),
              var rect = bitmap.inkBounds(in: (0, 0, side, side)) else { return nil }
        var lines: [Cut] = []
        for step in crop.steps {
            let (lo, hi) = step.horizontal ? (rect.0, rect.2) : (rect.1, rect.3)
            var cuts = [lo]
            for k in 1..<step.count {
                let target = lo + (hi - lo) * k / step.count
                // Look well either side of the even split for a real gap: parts are rarely equal.
                let reach = max(2, (hi - lo) * 3 / (step.count * 10))
                let from = max(cuts.last! + 1, target - reach), to = min(hi - 1, target + reach)
                var best = target, bestInk = Int.max
                if from <= to {
                    for p in from...to {
                        let ink = bitmap.ink(line: p, horizontal: step.horizontal, in: rect)
                        if ink < bestInk || (ink == bestInk && abs(p - target) < abs(best - target)) {
                            best = p; bestInk = ink
                        }
                    }
                }
                // Interlocking parts (愛's top wraps 夂) have no clean line between them;
                // a cut there would slice strokes, so give up and let the caller draw the pieces.
                guard bestInk <= 255 * 2 else { return nil }
                cuts.append(best)
            }
            cuts.append(hi)
            guard step.index < step.count else { return nil }
            let a = cuts[step.index], b = cuts[step.index + 1]
            if step.index > 0 { lines.append(Cut(horizontal: step.horizontal, pos: a, after: true)) }
            if step.index < step.count - 1 { lines.append(Cut(horizontal: step.horizontal, pos: b, after: false)) }
            let piece = step.horizontal ? (a, rect.1, b, rect.3) : (rect.0, a, rect.2, b)
            guard let inked = bitmap.inkBounds(in: piece) else { return nil }
            rect = inked
        }
        return (bitmap, rect, lines)
    }

    private static func render(_ crop: GlyphCrop) -> CGImage? {
        guard let (bitmap, r, cuts) = regionAndCuts(crop) else { return nil }
        let w = r.2 - r.0, h = r.3 - r.1
        var alpha = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w { alpha[y * w + x] = bitmap.alpha[(r.1 + y) * bitmap.side + r.0 + x] } }
        dropSlivers(&alpha, w: w, h: h) { x, y in
            // Local (x, y) is a cut-through stroke if ink carries on across a cut line next to it.
            let gx = r.0 + x, gy = r.1 + y
            return cuts.contains { c in
                let p = c.horizontal ? gx : gy
                let across = c.after ? (p == c.pos ? p - 1 : nil) : (p == c.pos - 1 ? c.pos : nil)
                guard let q = across, q >= 0, q < bitmap.side else { return false }
                return (c.horizontal ? bitmap.alpha[gy * bitmap.side + q] : bitmap.alpha[q * bitmap.side + gx]) > 40
            }
        }
        // Trim again after the slivers go, then pad a little.
        var x0 = w, y0 = h, x1 = -1, y1 = -1
        for y in 0..<h { for x in 0..<w where alpha[y * w + x] > 40 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        guard x1 >= 0 else { return nil }
        let pad = 3, cw = x1 - x0 + 1 + 2 * pad, ch = y1 - y0 + 1 + 2 * pad
        var rgba = [UInt8](repeating: 0, count: cw * ch * 4)
        for y in y0...y1 { for x in x0...x1 { rgba[((y - y0 + pad) * cw + x - x0 + pad) * 4 + 3] = alpha[y * w + x] } }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(width: cw, height: ch, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: cw * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /// A cut through interlocking parts leaves bits of the neighbour's strokes behind. Clear any
    /// separate patch of ink that runs on across a cut line and is small next to the rest,
    /// along with the faint antialiased edge around it.
    static func dropSlivers(_ alpha: inout [UInt8], w: Int, h: Int, crossesCut: (Int, Int) -> Bool) {
        var label = [Int](repeating: -1, count: w * h)
        var patches: [(pixels: [Int], edge: Bool)] = []
        for start in 0..<(w * h) where alpha[start] > 40 && label[start] < 0 {
            var stack = [start], pixels: [Int] = [], edge = false
            label[start] = patches.count
            while let i = stack.popLast() {
                pixels.append(i)
                let x = i % w, y = i / w
                if !edge, crossesCut(x, y) { edge = true }
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    let nx = x + dx, ny = y + dy
                    guard nx >= 0, ny >= 0, nx < w, ny < h else { continue }
                    let j = ny * w + nx
                    if alpha[j] > 40, label[j] < 0 { label[j] = patches.count; stack.append(j) }
                }
            }
            patches.append((pixels, edge))
        }
        let total = patches.reduce(0) { $0 + $1.pixels.count }
        for p in patches where p.edge && p.pixels.count * 100 < total * 25 {
            for i in p.pixels {
                alpha[i] = 0
                let x = i % w, y = i / w
                for dy in -2...2 { for dx in -2...2 {
                    let nx = x + dx, ny = y + dy
                    if nx >= 0, ny >= 0, nx < w, ny < h, alpha[ny * w + nx] <= 40 { alpha[ny * w + nx] = 0 }
                } }
            }
        }
    }

    /// A glyph drawn in black on a clear square, with its alpha readable.
    struct Bitmap {
        let side: Int
        let alpha: [UInt8]
        let image: CGImage?

        init?(glyph: String, side: Int) {
            guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            let font = Self.font(size: CGFloat(side) * 0.82)
            let attrs: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1),
            ]
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: glyph, attributes: attrs))
            let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            guard bounds.width > 0, bounds.height > 0 else { return nil }
            ctx.textPosition = CGPoint(x: (CGFloat(side) - bounds.width) / 2 - bounds.minX,
                                       y: (CGFloat(side) - bounds.height) / 2 - bounds.minY)
            CTLineDraw(line, ctx)
            guard let data = ctx.data else { return nil }
            let bytes = data.bindMemory(to: UInt8.self, capacity: side * side * 4)
            var alpha = [UInt8](repeating: 0, count: side * side)
            // Bitmap memory runs from the top row down, so index y counts down from the top.
            for i in 0..<(side * side) { alpha[i] = bytes[i * 4 + 3] }
            self.side = side
            self.alpha = alpha
            self.image = ctx.makeImage()
        }

        static func font(size: CGFloat) -> CTFont {
            CTFontCreateUIFontForLanguage(.system, size, "zh-Hant" as CFString)
                ?? CTFontCreateWithName("PingFangTC-Regular" as CFString, size, nil)
        }

        func ink(line p: Int, horizontal: Bool, in r: (Int, Int, Int, Int)) -> Int {
            var sum = 0
            if horizontal { for y in r.1..<r.3 { sum += Int(alpha[y * side + p]) } }
            else { for x in r.0..<r.2 { sum += Int(alpha[p * side + x]) } }
            return sum
        }

        /// The smallest rectangle inside `r` holding every inked pixel, ignoring faint antialiasing.
        func inkBounds(in r: (Int, Int, Int, Int)) -> (Int, Int, Int, Int)? {
            var x0 = Int.max, y0 = Int.max, x1 = -1, y1 = -1
            guard r.0 < r.2, r.1 < r.3 else { return nil }
            for y in r.1..<r.3 {
                for x in r.0..<r.2 where alpha[y * side + x] > 40 {
                    x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
                }
            }
            return x1 < 0 ? nil : (x0, y0, x1 + 1, y1 + 1)
        }
    }
}
