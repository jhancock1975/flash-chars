import Foundation
import Testing
@testable import FlashChars

struct EntitlementTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let hour: TimeInterval = 3600

    private func state(unlocked: Bool = false, trial: Date?, after: TimeInterval) -> Entitlement {
        .evaluate(unlocked: unlocked, trialPurchasedAt: trial, now: start.addingTimeInterval(after))
    }

    @Test func notStarted() {
        #expect(state(trial: nil, after: 0) == .notStarted)
    }

    @Test func trialIsActiveForSeventyTwoHours() {
        let ends = start.addingTimeInterval(72 * hour)
        #expect(state(trial: start, after: hour) == .trial(endsAt: ends))
        #expect(state(trial: start, after: 71 * hour) == .trial(endsAt: ends))
    }

    @Test func trialExpiresAtSeventyTwoHours() {
        #expect(state(trial: start, after: 72 * hour) == .expired)
        #expect(state(trial: start, after: 500 * hour) == .expired)
    }

    @Test func unlockBeatsAnExpiredTrial() {
        #expect(state(unlocked: true, trial: start, after: 500 * hour) == .unlocked)
    }

    @Test func unlockWithoutTrial() {
        #expect(state(unlocked: true, trial: nil, after: 0) == .unlocked)
    }

    @Test func timeLeftWording() {
        let end = start.addingTimeInterval(72 * hour)
        #expect(Entitlement.timeLeft(until: end, now: start.addingTimeInterval(hour)) == "3 days left")
        #expect(Entitlement.timeLeft(until: end, now: start.addingTimeInterval(48 * hour)) == "1 day left")
        #expect(Entitlement.timeLeft(until: end, now: start.addingTimeInterval(60 * hour)) == "12 hours left")
        #expect(Entitlement.timeLeft(until: end, now: start.addingTimeInterval(71.5 * hour)) == "1 hour left")
    }
}
