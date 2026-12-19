import CoreGraphics

/// Steadies the live labels. Each camera frame is labelled from scratch about ten times
/// a second, so on their own the labels jitter, swap places and blink in and out.
/// A word is shown once it has been seen in a couple of frames running, glides toward
/// where it is now seen, stays put in the order it first appeared, and is kept for a
/// short while after it stops being seen.
struct LabelSmoother {
    /// Frames a new word must be seen in a row before it is shown.
    var framesToShow = 2
    /// Frames a shown word is kept after it was last seen (about 0.8 s at ten a second).
    var framesToHold = 8
    /// How far a label moves toward its newly seen spot each frame (0...1).
    var follow = 0.25

    private struct Track {
        var region: LabelRegion
        var anchor: CGPoint
        var seenInARow: Int
        var missing: Int
        var shown: Bool
        let order: Int
    }

    private var tracks: [String: Track] = [:]
    private var nextOrder = 0

    mutating func reset() {
        tracks = [:]
        nextOrder = 0
    }

    /// The regions to draw for this frame.
    mutating func update(_ regions: [LabelRegion]) -> [LabelRegion] {
        var seen = Set<String>()
        for r in regions {
            seen.insert(r.word)
            if var t = tracks[r.word] {
                t.anchor = CGPoint(x: t.anchor.x + (r.anchor.x - t.anchor.x) * follow,
                                   y: t.anchor.y + (r.anchor.y - t.anchor.y) * follow)
                t.region = r
                t.seenInARow += 1
                t.missing = 0
                if t.seenInARow >= framesToShow { t.shown = true }
                tracks[r.word] = t
            } else {
                tracks[r.word] = Track(region: r, anchor: r.anchor, seenInARow: 1, missing: 0,
                                       shown: framesToShow <= 1, order: nextOrder)
                nextOrder += 1
            }
        }
        for (word, var t) in tracks where !seen.contains(word) {
            t.missing += 1
            t.seenInARow = 0
            if !t.shown || t.missing > framesToHold { tracks[word] = nil } else { tracks[word] = t }
        }
        return tracks.values
            .filter(\.shown)
            .sorted { $0.order < $1.order }
            .map { t in
                LabelRegion(word: t.region.word, zhuyin: t.region.zhuyin, english: t.region.english,
                            area: t.region.area, anchor: t.anchor, tint: t.region.tint)
            }
    }
}
