import Foundation

/// Pure-Swift scheduling policy for opt-in weekly automatic update checks.
public struct UpdateCheckScheduler: Sendable {
    public static let weeklyInterval: TimeInterval = 7 * 24 * 60 * 60

    public static func shouldRunAutomaticCheck(
        isEnabled: Bool,
        lastCheckedAt: Date?,
        now: Date = Date(),
        interval: TimeInterval = weeklyInterval
    ) -> Bool {
        guard isEnabled else { return false }
        guard let lastCheckedAt else { return true }
        return now.timeIntervalSince(lastCheckedAt) >= interval
    }
}
