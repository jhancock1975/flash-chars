import CoreGraphics
import Testing
@testable import FlashChars

@Suite struct LabelSmootherTests {
    private func region(_ word: String, _ x: Double, _ y: Double) -> LabelRegion {
        LabelRegion(word: word, zhuyin: [], english: word, area: 0.1, anchor: CGPoint(x: x, y: y), tint: 0)
    }

    @Test func aWordSeenOnceIsNotShownYet() {
        var s = LabelSmoother()
        #expect(s.update([region("門", 0.5, 0.5)]).isEmpty)
        #expect(s.update([region("門", 0.5, 0.5)]).map(\.word) == ["門"])
    }

    @Test func labelsGlideInsteadOfJumping() {
        var s = LabelSmoother()
        _ = s.update([region("門", 0.2, 0.2)])
        let shown = s.update([region("門", 0.6, 0.2)])
        #expect(shown.count == 1)
        let x = shown[0].anchor.x
        #expect(x > 0.2 && x < 0.4, "moved part of the way, got \(x)")
    }

    @Test func aBriefDropoutDoesNotBlink() {
        var s = LabelSmoother()
        _ = s.update([region("牆", 0.5, 0.5)])
        _ = s.update([region("牆", 0.5, 0.5)])
        for _ in 0..<8 { #expect(s.update([]).map(\.word) == ["牆"]) }
        #expect(s.update([]).isEmpty, "gone once held long enough")
    }

    @Test func orderStaysAsFirstSeen() {
        var s = LabelSmoother()
        _ = s.update([region("牆", 0.1, 0.1), region("門", 0.9, 0.9)])
        let a = s.update([region("門", 0.9, 0.9), region("牆", 0.1, 0.1)])
        #expect(a.map(\.word) == ["牆", "門"])
    }

    @Test func resetForgetsEverything() {
        var s = LabelSmoother()
        _ = s.update([region("人", 0.5, 0.5)])
        _ = s.update([region("人", 0.5, 0.5)])
        s.reset()
        #expect(s.update([]).isEmpty)
    }
}
