import Foundation

/// Monotonic time source abstraction for deterministic unit testing.
internal protocol UrlAdsClock: Sendable {
    func elapsedRealtimeMillis() -> Int64
}

internal struct SystemElapsedClock: UrlAdsClock {
    static let shared = SystemElapsedClock()

    func elapsedRealtimeMillis() -> Int64 {
        Int64(ProcessInfo.processInfo.systemUptime * 1_000.0)
    }
}
