import Foundation

/// Defines how the SDK selects the next ad candidate from the sanitized source pool.
public enum RotationStrategy: String, CaseIterable, Sendable, Equatable {
    /// Iterates through valid ad items in insertion order and wraps around.
    case sequential = "SEQUENTIAL"

    /// Selects uniformly at random while avoiding consecutive repeats when pool size > 1.
    case random = "RANDOM"

    /// Selects probabilistically based on each `UrlAdItem.weight`.
    case weighted = "WEIGHTED"
}
