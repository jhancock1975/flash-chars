import CoreGraphics

/// Where the picture sits in its container and where the label chips go.
enum LabelLayout {
    /// The rectangle the picture occupies: scaled to cover the container (live preview)
    /// or to sit inside it (stills), centred.
    static func contentRect(image: CGSize, in container: CGSize, fill: Bool) -> CGRect {
        guard image.width > 0, image.height > 0, container.width > 0, container.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }
        let sx = container.width / image.width, sy = container.height / image.height
        let s = fill ? max(sx, sy) : min(sx, sy)
        let w = image.width * s, h = image.height * s
        return CGRect(x: (container.width - w) / 2, y: (container.height - h) / 2, width: w, height: h)
    }

    /// Estimated size of a chip: big Chinese, zhuyin under it, a line of English.
    static func chipSize(_ r: LabelRegion) -> CGSize {
        let zy = r.zhuyin.joined(separator: " ").count
        let w = max(Double(r.word.count) * 24, Double(zy) * 9, Double(r.english.count) * 5.5) + 18
        return CGSize(width: max(w, 56), height: 62)
    }

    /// Chip centres, largest region first. Each chip starts at its region's anchor, is kept
    /// inside `bounds`, and is moved to the nearest free spot if it would cover another chip.
    static func place(_ regions: [LabelRegion], content: CGRect, bounds: CGSize) -> [String: CGPoint] {
        var placed: [CGRect] = []
        var out: [String: CGPoint] = [:]
        for r in regions {
            let size = chipSize(r)
            let want = CGPoint(x: content.minX + r.anchor.x * content.width,
                               y: content.minY + r.anchor.y * content.height)
            var best: CGRect?
            search: for ring in 0...12 {
                let step = 8.0 * Double(ring)
                let offsets: [CGPoint] = ring == 0 ? [.zero] : (0..<16).map { i in
                    let a = Double(i) * .pi / 8
                    return CGPoint(x: cos(a) * step * 1.4, y: sin(a) * step)
                }
                for o in offsets {
                    let c = clamp(CGPoint(x: want.x + o.x, y: want.y + o.y), size: size, bounds: bounds)
                    let rect = CGRect(x: c.x - size.width / 2, y: c.y - size.height / 2,
                                      width: size.width, height: size.height)
                    if !placed.contains(where: { $0.insetBy(dx: -3, dy: -3).intersects(rect) }) {
                        best = rect
                        break search
                    }
                }
            }
            let rect = best ?? CGRect(x: want.x - size.width / 2, y: want.y - size.height / 2,
                                      width: size.width, height: size.height)
            placed.append(rect)
            out[r.id] = CGPoint(x: rect.midX, y: rect.midY)
        }
        return out
    }

    private static func clamp(_ p: CGPoint, size: CGSize, bounds: CGSize) -> CGPoint {
        CGPoint(x: min(max(p.x, size.width / 2 + 4), max(bounds.width - size.width / 2 - 4, size.width / 2 + 4)),
                y: min(max(p.y, size.height / 2 + 4), max(bounds.height - size.height / 2 - 4, size.height / 2 + 4)))
    }
}
