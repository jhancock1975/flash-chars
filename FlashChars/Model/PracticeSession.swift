import Foundation
import Observation

/// One run of the radical drill. Time is passed in rather than read, so the
/// countdown can be tested without waiting.
@MainActor
@Observable
final class PracticeSession {
    enum Outcome: Equatable {
        case correct
        case wrong(String)
        case timedOut
        case skipped
    }

    private(set) var current: Radical
    private(set) var outcome: Outcome?
    var input: String = ""
    private(set) var correctCount = 0
    private(set) var answeredCount = 0
    private(set) var streak = 0

    /// nil when the timer is off.
    private(set) var deadline: Date?
    private(set) var timeLimit: TimeInterval?
    /// Time left when the clock was paused (tab switched away, app backgrounded).
    private(set) var pausedRemaining: TimeInterval?

    private let radicals: [Radical]
    private var pickNext: ([Radical], Radical?) -> Radical

    init(radicals: [Radical] = RadicalStore.all,
         timeLimit: TimeInterval? = nil,
         now: Date = .now,
         pick: @escaping ([Radical], Radical?) -> Radical = PracticeSession.randomPick) {
        precondition(!radicals.isEmpty, "no radicals loaded")
        self.radicals = radicals
        self.pickNext = pick
        self.current = pick(radicals, nil)
        self.timeLimit = timeLimit
        self.deadline = timeLimit.map { now.addingTimeInterval($0) }
    }

    nonisolated static func randomPick(_ all: [Radical], _ previous: Radical?) -> Radical {
        var r = all.randomElement()!
        while all.count > 1, r == previous { r = all.randomElement()! }
        return r
    }

    var isAnswered: Bool { outcome != nil }

    func remaining(at now: Date) -> TimeInterval? {
        if let pausedRemaining, outcome == nil { return pausedRemaining }
        guard let deadline, outcome == nil else { return nil }
        return max(0, deadline.timeIntervalSince(now))
    }

    func type(_ symbol: String) {
        guard outcome == nil else { return }
        input += symbol
    }

    func deleteBackward() {
        guard outcome == nil, !input.isEmpty else { return }
        input.removeLast()
    }

    func submit(at now: Date = .now) {
        guard outcome == nil else { return }
        if tick(now) { return }
        guard !Zhuyin.normalize(input).isEmpty else { return }
        answeredCount += 1
        if Zhuyin.matches(input, any: current.zhuyin) {
            correctCount += 1
            streak += 1
            outcome = .correct
        } else {
            streak = 0
            outcome = .wrong(input)
        }
    }

    func skip() {
        guard outcome == nil else { return }
        answeredCount += 1
        streak = 0
        outcome = .skipped
    }

    /// Call as time passes. Returns true if this call ran the clock out.
    @discardableResult
    func tick(_ now: Date) -> Bool {
        guard outcome == nil, let deadline, now >= deadline else { return false }
        answeredCount += 1
        streak = 0
        outcome = .timedOut
        return true
    }

    func next(at now: Date = .now) {
        pausedRemaining = nil
        current = pickNext(radicals, current)
        input = ""
        outcome = nil
        deadline = timeLimit.map { now.addingTimeInterval($0) }
    }

    /// Turn the timer on or off; restarts the clock for the current radical.
    func setTimeLimit(_ limit: TimeInterval?, now: Date = .now) {
        timeLimit = limit
        pausedRemaining = nil
        deadline = (outcome == nil) ? limit.map { now.addingTimeInterval($0) } : nil
    }

    /// Stop the clock while the drill is off screen, so coming back is not an
    /// instant "time's up".
    func pause(at now: Date = .now) {
        guard let deadline, outcome == nil, pausedRemaining == nil else { return }
        pausedRemaining = max(0, deadline.timeIntervalSince(now))
        self.deadline = nil
    }

    func resume(at now: Date = .now) {
        guard let left = pausedRemaining else { return }
        pausedRemaining = nil
        deadline = now.addingTimeInterval(left)
    }
}
