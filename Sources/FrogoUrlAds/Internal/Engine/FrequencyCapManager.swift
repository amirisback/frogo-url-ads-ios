import Foundation

/// In-memory frequency cap and cooldown manager backed by a monotonic `UrlAdsClock`.
internal final class FrequencyCapManager: @unchecked Sendable {
    enum CheckResult: Equatable {
        case allowed
        case capped(reason: String, remainingCooldownMillis: Int64)
    }

    private let clock: UrlAdsClock
    private let lock = NSLock()
    private var impressionsInSession: Int = 0
    private var lastDismissedAtMs: Int64?

    init(clock: UrlAdsClock = SystemElapsedClock.shared) {
        self.clock = clock
    }

    func checkEligibility(config: UrlAdsConfig) -> CheckResult {
        lock.lock()
        defer { lock.unlock() }

        if let maxImpressions = config.maxImpressionsPerSession,
           impressionsInSession >= maxImpressions {
            return .capped(
                reason: "Session impression limit reached (\(impressionsInSession)/\(maxImpressions))",
                remainingCooldownMillis: 0
            )
        }

        let cooldownSeconds = config.cooldownSeconds
        if cooldownSeconds > 0, let dismissedAt = lastDismissedAtMs {
            let cooldownMillis = Int64(cooldownSeconds) * 1_000
            let elapsed = max(0, clock.elapsedRealtimeMillis() - dismissedAt)
            if elapsed < cooldownMillis {
                let remaining = cooldownMillis - elapsed
                return .capped(
                    reason: "Cooldown active (\(remaining)ms remaining)",
                    remainingCooldownMillis: remaining
                )
            }
        }

        return .allowed
    }

    func recordImpression() {
        lock.lock()
        defer { lock.unlock() }
        impressionsInSession += 1
    }

    func recordDismissal() {
        lock.lock()
        defer { lock.unlock() }
        lastDismissedAtMs = clock.elapsedRealtimeMillis()
    }

    func getImpressionsInSession() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return impressionsInSession
    }

    func getRemainingCooldownMillis(config: UrlAdsConfig) -> Int64 {
        lock.lock()
        defer { lock.unlock() }
        guard let dismissedAt = lastDismissedAtMs, config.cooldownSeconds > 0 else {
            return 0
        }
        let cooldownMillis = Int64(config.cooldownSeconds) * 1_000
        let elapsed = max(0, clock.elapsedRealtimeMillis() - dismissedAt)
        return max(0, cooldownMillis - elapsed)
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        impressionsInSession = 0
        lastDismissedAtMs = nil
    }
}
