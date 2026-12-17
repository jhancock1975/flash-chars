import Foundation
import Testing
@testable import FlashChars

@MainActor
struct PracticeSessionTests {
    let 木 = RadicalStore.radical(number: 75)!
    let 水 = RadicalStore.radical(number: 85)!
    let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    func session(limit: TimeInterval? = nil) -> PracticeSession {
        var order = [木, 水]
        return PracticeSession(radicals: [木, 水], timeLimit: limit, now: t0) { _, _ in
            let r = order.removeFirst(); order.append(r); return r
        }
    }

    @Test func correctAnswer() {
        let s = session()
        for k in ["ㄇ", "ㄨ", "ˋ"] { s.type(k) }
        s.submit(at: t0)
        #expect(s.outcome == .correct)
        #expect(s.correctCount == 1 && s.answeredCount == 1 && s.streak == 1)
    }

    @Test func wrongAnswerResetsStreak() {
        let s = session()
        s.type("ㄇ"); s.type("ㄨ"); s.type("ˇ")
        s.submit(at: t0)
        #expect(s.outcome == .wrong("ㄇㄨˇ"))
        #expect(s.correctCount == 0 && s.streak == 0)
    }

    @Test func deleteAndEmptySubmit() {
        let s = session()
        s.submit(at: t0)
        #expect(s.outcome == nil)
        s.type("ㄅ"); s.deleteBackward()
        #expect(s.input.isEmpty)
    }

    @Test func noTimerNeverExpires() {
        let s = session()
        #expect(s.deadline == nil)
        #expect(!s.tick(t0.addingTimeInterval(10_000)))
        #expect(s.outcome == nil)
    }

    @Test func timerExpiresAtTheLimit() {
        let s = session(limit: 10)
        #expect(s.remaining(at: t0.addingTimeInterval(4)) == 6)
        #expect(!s.tick(t0.addingTimeInterval(9.9)))
        #expect(s.tick(t0.addingTimeInterval(10)))
        #expect(s.outcome == .timedOut)
        #expect(s.answeredCount == 1)
        s.type("ㄇ")
        #expect(s.input.isEmpty, "keypad is dead after time runs out")
    }

    @Test func lateSubmitCountsAsTimeout() {
        let s = session(limit: 10)
        for k in ["ㄇ", "ㄨ", "ˋ"] { s.type(k) }
        s.submit(at: t0.addingTimeInterval(11))
        #expect(s.outcome == .timedOut)
        #expect(s.correctCount == 0)
    }

    @Test func nextRestartsTheClock() {
        let s = session(limit: 10)
        s.tick(t0.addingTimeInterval(10))
        s.next(at: t0.addingTimeInterval(20))
        #expect(s.current == 水)
        #expect(s.outcome == nil && s.input.isEmpty)
        #expect(s.deadline == t0.addingTimeInterval(30))
    }

    @Test func togglingTimerMidQuestion() {
        let s = session()
        s.setTimeLimit(5, now: t0)
        #expect(s.deadline == t0.addingTimeInterval(5))
        s.setTimeLimit(nil, now: t0)
        #expect(s.deadline == nil)
    }

    @Test func pausedClockDoesNotRunOut() {
        let s = session(limit: 10)
        s.pause(at: t0.addingTimeInterval(4))
        #expect(!s.tick(t0.addingTimeInterval(500)))
        #expect(s.remaining(at: t0.addingTimeInterval(500)) == 6)
        s.resume(at: t0.addingTimeInterval(500))
        #expect(s.deadline == t0.addingTimeInterval(506))
        #expect(!s.tick(t0.addingTimeInterval(505)))
        #expect(s.tick(t0.addingTimeInterval(506)))
    }

    @Test func pauseWithoutTimerIsHarmless() {
        let s = session()
        s.pause(at: t0); s.resume(at: t0)
        #expect(s.deadline == nil)
    }

    @Test func randomPickAvoidsRepeat() {
        for _ in 0..<50 {
            #expect(PracticeSession.randomPick([木, 水], 木) == 水)
        }
    }
}
