import Foundation
import Testing
@testable import FlashChars

@MainActor
struct PictureDrillTests {
    let 木 = RadicalStore.radical(number: 75)!
    let 水 = RadicalStore.radical(number: 85)!
    let 火 = RadicalStore.radical(number: 86)!
    let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    func drill(limit: TimeInterval? = nil, pinned: Radical? = nil) -> PictureDrill {
        PictureDrill(radicals: [木, 水, 火], pinned: pinned.map { [$0] } ?? [], timeLimit: limit, now: t0, shuffle: { $0 })
    }

    @Test func deckHasEveryRadicalOnceAndPinnedGoesFirst() {
        let d = PictureDrill(pinned: [水])
        #expect(d.deck.count == 214 && Set(d.deck.map(\.number)).count == 214)
        #expect(d.current == 水)
    }

    @Test func pagingWrapsAndClearsInputAndOutcome() {
        let d = drill()
        d.input = "ㄇㄨ"
        d.submit(correct: true, given: "ㄇㄨˋ", at: t0)
        #expect(d.outcome == .correct)
        d.next(at: t0)
        #expect(d.current == 水 && d.input.isEmpty && d.outcome == nil)
        d.previous(at: t0)
        #expect(d.current == 木 && d.outcome == .correct, "an answered card keeps its answer")
        d.previous(at: t0)
        #expect(d.current == 火 && d.outcome == nil)
        d.next(at: t0)
        #expect(d.current == 木)
    }

    @Test func scoring() {
        let d = drill()
        d.submit(correct: false, given: "x", at: t0)
        #expect(d.outcome == .wrong("x") && d.correctCount == 0 && d.answeredCount == 1)
        d.submit(correct: true, given: "y", at: t0)            // already answered: ignored
        #expect(d.answeredCount == 1)
        d.next(at: t0)
        d.skip()
        #expect(d.outcome == .skipped && d.answeredCount == 2)
    }

    @Test func anAnsweredCardIsNotScoredTwice() {
        let d = drill(limit: 10)
        d.submit(correct: false, given: "x", at: t0)
        d.next(at: t0)
        d.previous(at: t0)
        #expect(d.outcome == .wrong("x"))
        d.submit(correct: true, given: "ㄇㄨˋ", at: t0)
        d.skip()
        #expect(d.outcome == .wrong("x") && d.answeredCount == 1 && d.correctCount == 0)
        #expect(d.deadline == nil, "no clock on an answered card")
        #expect(!d.tick(t0.addingTimeInterval(100)))
    }

    @Test func timerRunsOutAndCountsAsAnswered() {
        let d = drill(limit: 10)
        #expect(!d.tick(t0.addingTimeInterval(9)))
        #expect(d.tick(t0.addingTimeInterval(10)))
        #expect(d.outcome == .timedOut && d.answeredCount == 1 && d.correctCount == 0)
        // An answer arriving after the deadline is a timeout, not a correct answer.
        let late = drill(limit: 10)
        late.submit(correct: true, given: "ㄇㄨˋ", at: t0.addingTimeInterval(11))
        #expect(late.outcome == .timedOut && late.correctCount == 0)
    }

    @Test func pauseAndResume() {
        let d = drill(limit: 10)
        d.pause(at: t0.addingTimeInterval(4))
        #expect(d.deadline == nil)
        #expect(d.remaining(at: t0.addingTimeInterval(100)) == 6)
        #expect(!d.tick(t0.addingTimeInterval(100)))             // paused: no timeout
        d.resume(at: t0.addingTimeInterval(100))
        #expect(d.remaining(at: t0.addingTimeInterval(103)) == 3)
        #expect(!d.tick(t0.addingTimeInterval(105)))
        #expect(d.tick(t0.addingTimeInterval(106)))
    }

    @Test func movingRestartsTheClock() {
        let d = drill(limit: 10)
        d.pause(at: t0.addingTimeInterval(8))
        d.next(at: t0.addingTimeInterval(50))
        #expect(d.remaining(at: t0.addingTimeInterval(50)) == 10)
    }

    @Test func settingTheLimit() {
        let d = drill()
        #expect(d.remaining(at: t0) == nil)
        d.setTimeLimit(5, now: t0)
        #expect(d.remaining(at: t0.addingTimeInterval(1)) == 4)
        d.setTimeLimit(nil, now: t0)
        #expect(d.remaining(at: t0) == nil && !d.tick(t0.addingTimeInterval(1000)))
    }
}
