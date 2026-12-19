import CoreGraphics
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Matches a hand-drawn shape against the 214 radicals (and the forms a learner
/// may write for them) by shape alone. Every drawing is cropped to its ink,
/// scaled to fit a 48x48 box with its aspect kept, and compared by chamfer
/// distance, which cares about where the strokes are and little about how thick
/// they are or how far they are offset.
final class GlyphMatcher: Sendable {
    static let side = 48
    /// Longest side of the glyph inside the box, leaving a margin.
    private static let fit = 42
    /// Distances past this many cells count the same, so one stray stroke cannot dominate.
    private static let cap: Float = 8

    struct Template: Sendable {
        let number: Int
        let glyph: String
        let ink: [Int]               // indices of ink cells
        let distance: [Float]        // distance transform of the ink
    }

    struct Ranked: Sendable {
        let number: Int
        let distance: Float
    }

    let templates: [Template]

    /// Templates for every radical and its variants, drawn in `fontName`.
    init(radicals: [Radical], fontName: String = "PingFangTC-Regular") {
        var all: [Template] = []
        for r in radicals {
            for glyph in [r.char] + r.variants {
                guard let cell = Self.cells(from: Self.render(glyph, fontName: fontName)) else { continue }
                all.append(Template(number: r.number, glyph: glyph, ink: cell.ink,
                                    distance: Self.distanceTransform(cell.ink)))
            }
        }
        templates = all
    }

    private static let cache = Task.detached(priority: .utility) { GlyphMatcher(radicals: RadicalStore.all) }

    /// Build the templates in the background so the first check is quick.
    static func prewarm() { _ = cache }

    static func shared() async -> GlyphMatcher { await cache.value }

    /// Radicals, nearest first; each radical scores its best-matching form.
    func rank(_ image: CGImage) -> [Ranked] {
        guard let query = Self.cells(from: image) else { return [] }
        let qd = Self.distanceTransform(query.ink)
        var best: [Int: Float] = [:]
        for t in templates {
            var a: Float = 0                      // query ink to template ink
            for i in query.ink { a += min(t.distance[i], Self.cap) }
            var b: Float = 0                      // template ink to query ink
            for i in t.ink { b += min(qd[i], Self.cap) }
            let d = (a / Float(query.ink.count) + b / Float(t.ink.count)) / 2
            if d < best[t.number, default: .infinity] { best[t.number] = d }
        }
        return best.map { Ranked(number: $0.key, distance: $0.value) }.sorted { $0.distance < $1.distance }
    }

    // MARK: Normalising

    /// Black glyph on white at a size where strokes are well resolved.
    static func render(_ glyph: String, fontName: String) -> CGImage {
        let size = CGSize(width: 160, height: 160)
        #if os(macOS)
        let font = NSFont(name: fontName, size: 120) ?? NSFont.systemFont(ofSize: 120)
        return PlatformRender.image(size: size) { ctx in
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(CGRect(origin: .zero, size: size))
            let s = NSAttributedString(string: glyph, attributes: [.font: font, .foregroundColor: NSColor.black])
            let box = s.size()
            s.draw(at: CGPoint(x: (size.width - box.width) / 2, y: (size.height - box.height) / 2))
        }.cgImage!
        #else
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let font = UIFont(name: fontName, size: 120) ?? UIFont.systemFont(ofSize: 120)
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let s = NSAttributedString(string: glyph, attributes: [.font: font, .foregroundColor: UIColor.black])
            let box = s.size()
            s.draw(at: CGPoint(x: (size.width - box.width) / 2, y: (size.height - box.height) / 2))
        }
        return image.cgImage!
        #endif
    }

    /// Crop to the ink, fit into the box keeping aspect, centre. Nil if there is no ink.
    static func cells(from image: CGImage) -> (ink: [Int], count: Int)? {
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 255, count: w * h)
        let gray = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                  space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w where pixels[y * w + x] < 128 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX else { return nil }
        let crop = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        guard let cropped = image.cropping(to: crop) else { return nil }
        let scale = CGFloat(fit) / max(crop.width, crop.height)
        let tw = max(1, (crop.width * scale).rounded()), th = max(1, (crop.height * scale).rounded())
        let n = side
        var grid = [UInt8](repeating: 255, count: n * n)
        guard let small = CGContext(data: &grid, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                    space: gray, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        small.setFillColor(gray: 1, alpha: 1)
        small.fill(CGRect(x: 0, y: 0, width: n, height: n))
        small.interpolationQuality = .high
        small.draw(cropped, in: CGRect(x: (CGFloat(n) - tw) / 2, y: (CGFloat(n) - th) / 2, width: tw, height: th))
        let ink = grid.indices.filter { grid[$0] < 200 }
        return ink.isEmpty ? nil : (ink, n * n)
    }

    /// Two-pass chamfer distance (in cells) from every cell to the nearest ink cell.
    static func distanceTransform(_ ink: [Int]) -> [Float] {
        let n = side
        let far: Float = 1000
        var d = [Float](repeating: far, count: n * n)
        for i in ink { d[i] = 0 }
        let diag: Float = 1.4142
        for y in 0..<n {
            for x in 0..<n {
                var v = d[y * n + x]
                if x > 0 { v = min(v, d[y * n + x - 1] + 1) }
                if y > 0 {
                    v = min(v, d[(y - 1) * n + x] + 1)
                    if x > 0 { v = min(v, d[(y - 1) * n + x - 1] + diag) }
                    if x < n - 1 { v = min(v, d[(y - 1) * n + x + 1] + diag) }
                }
                d[y * n + x] = v
            }
        }
        for y in stride(from: n - 1, through: 0, by: -1) {
            for x in stride(from: n - 1, through: 0, by: -1) {
                var v = d[y * n + x]
                if x < n - 1 { v = min(v, d[y * n + x + 1] + 1) }
                if y < n - 1 {
                    v = min(v, d[(y + 1) * n + x] + 1)
                    if x < n - 1 { v = min(v, d[(y + 1) * n + x + 1] + diag) }
                    if x > 0 { v = min(v, d[(y + 1) * n + x - 1] + diag) }
                }
                d[y * n + x] = v
            }
        }
        return d
    }
}
