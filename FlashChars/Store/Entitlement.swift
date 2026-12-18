import Foundation

/// What the user may do right now. Computed from the purchases alone, so it survives a reinstall.
enum Entitlement: Equatable {
    case unlocked
    case trial(endsAt: Date)
    case expired
    case notStarted

    static let trialLength: TimeInterval = 3 * 24 * 3600

    /// `trialPurchasedAt` is the purchase date of the $0 trial transaction.
    static func evaluate(unlocked: Bool, trialPurchasedAt: Date?, now: Date) -> Entitlement {
        if unlocked { return .unlocked }
        guard let start = trialPurchasedAt else { return .notStarted }
        let end = start.addingTimeInterval(trialLength)
        return now < end ? .trial(endsAt: end) : .expired
    }

    var hasAccess: Bool {
        switch self {
        case .unlocked, .trial: true
        case .expired, .notStarted: false
        }
    }

    /// "3 days left", or hours on the last day.
    static func timeLeft(until end: Date, now: Date) -> String {
        let seconds = max(0, end.timeIntervalSince(now))
        if seconds >= 24 * 3600 {
            let days = Int((seconds / (24 * 3600)).rounded(.up))
            return days == 1 ? "1 day left" : "\(days) days left"
        }
        let hours = max(1, Int((seconds / 3600).rounded(.up)))
        return hours == 1 ? "1 hour left" : "\(hours) hours left"
    }
}
