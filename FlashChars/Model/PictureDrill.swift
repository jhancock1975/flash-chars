import Foundation
import Observation

/// The picture drill: a shuffled deck of all radicals the learner pages through,
/// naming each from its picture. Time is passed in rather than read, like
/// PracticeSession, so the countdown can be tested without waiting.
@MainActor
@Observable
final class PictureDrill {
    enum Outcome: Equatable {
        case correct
        case wrong(String)
        case timedOut
        case skipped
    }

    private(set) var deck: [Radical]
    private(set) var index = 0
    /// Each card keeps its outcome, so swiping back to an answered card shows its
    /// answer and does not let it be scored twice.
    private(set) var results: [Int: Outcome] = [:]
    var outcome: Outcome? { results[current.number] }
    /// Typed zhuyin or pinyin; cleared when the card changes.
    var input = ""
    private(set) var correctCount = 0
    private(set) var answeredCount = 0

    /// nil when the timer is off.
    private(set) var deadline: Date?
    private(set) var timeLimit: TimeInterval?
    /// Time left when the clock was paused (tab switched away, app backgrounded).
    private(set) var pausedRemaining: TimeInterval?

    /// `pinned` goes first (UI tests need to know the answer); the rest are shuffled.
    init(radicals: [Radical] = RadicalStore.all,
         pinned: Radical? = nil,
         timeLimit: TimeInterval? = nil,
         now: Date = .now,
         shuffle: ([Radical]) -> [Radical] = { $0.shuffled() }) {
        precondition(!radicals.isEmpty, "no radicals loaded")
        var deck = shuffle(radicals)
        if let pinned, let at = deck.firstIndex(of: pinned) {
            deck.remove(at: at)
            deck.insert(pinned, at: 0)
        }
        self.deck = deck
        self.timeLimit = timeLimit
        self.deadline = timeLimit.map { now.addingTimeInterval($0) }
    }

    var current: Radical { deck[index] }
    var isAnswered: Bool { outcome != nil }

    func remaining(at now: Date) -> TimeInterval? {
        if let pausedRemaining, outcome == nil { return pausedRemaining }
        guard let deadline, outcome == nil else { return nil }
        return max(0, deadline.timeIntervalSince(now))
    }

    /// Record an answer the view has already judged. Ignored once the card has an outcome.
    func submit(correct: Bool, given: String, at now: Date = .now) {
        guard outcome == nil else { return }
        if tick(now) { return }
        answeredCount += 1
        if correct {
            correctCount += 1
            results[current.number] = .correct
        } else {
            results[current.number] = .wrong(given)
        }
    }

    func skip() {
        guard outcome == nil else { return }
        answeredCount += 1
        results[current.number] = .skipped
    }

    /// Call as time passes. Returns true if this call ran the clock out.
    @discardableResult
    func tick(_ now: Date) -> Bool {
        guard outcome == nil, let deadline, now >= deadline else { return false }
        answeredCount += 1
        results[current.number] = .timedOut
        return true
    }

    /// Move to another card (wrapping round the deck), clearing the input. An
    /// unanswered card gets a fresh clock; an answered one shows its answer.
    func move(by step: Int, at now: Date = .now) {
        index = ((index + step) % deck.count + deck.count) % deck.count
        pausedRemaining = nil
        input = ""
        deadline = outcome == nil ? timeLimit.map { now.addingTimeInterval($0) } : nil
    }

    func next(at now: Date = .now) { move(by: 1, at: now) }
    func previous(at now: Date = .now) { move(by: -1, at: now) }

    /// Turn the timer on or off; restarts the clock for the current card.
    func setTimeLimit(_ limit: TimeInterval?, now: Date = .now) {
        timeLimit = limit
        pausedRemaining = nil
        deadline = (outcome == nil) ? limit.map { now.addingTimeInterval($0) } : nil
    }

    /// Stop the clock while the drill is off screen.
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
