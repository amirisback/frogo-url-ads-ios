import Foundation

/// Immutable SDK configuration produced via Swift closure DSL (`UrlAdsSdk.initialize { ... }`)
/// or `UrlAdsConfig.Builder`.
///
/// Enforces Better Ads compliance by clamping `defaultCloseDelaySeconds` to `0...5` seconds
/// and defaults to HTTPS-only (`allowHttp = false`).
public struct UrlAdsConfig: Sendable {
    public static let minCloseDelaySeconds: Int = 0
    public static let maxCloseDelaySeconds: Int = 5
    public static let defaultCloseDelaySeconds: Int = 3

    public static let minLoadTimeoutMillis: Int64 = 3_000
    public static let maxLoadTimeoutMillis: Int64 = 30_000
    public static let defaultLoadTimeoutMillis: Int64 = 10_000

    public static let minFallbackAttempts: Int = 0
    public static let maxFallbackAttempts: Int = 5
    public static let defaultMaxFallbackAttempts: Int = 2

    public let adSources: [UrlAdItem]
    public let rotationStrategy: RotationStrategy
    public let defaultCloseDelaySeconds: Int
    public let loadTimeoutMillis: Int64
    public let maxFallbackAttempts: Int
    public let cooldownSeconds: Int
    public let maxImpressionsPerSession: Int?
    public let allowHttp: Bool
    public let clickBehavior: ClickBehavior
    public let allowedDomains: Set<String>
    public let blockedDomains: Set<String>
    public let enableDebugLogging: Bool

    internal init(
        adSources: [UrlAdItem],
        rotationStrategy: RotationStrategy,
        defaultCloseDelaySeconds: Int,
        loadTimeoutMillis: Int64,
        maxFallbackAttempts: Int,
        cooldownSeconds: Int,
        maxImpressionsPerSession: Int?,
        allowHttp: Bool,
        clickBehavior: ClickBehavior,
        allowedDomains: Set<String>,
        blockedDomains: Set<String>,
        enableDebugLogging: Bool
    ) {
        self.adSources = adSources
        self.rotationStrategy = rotationStrategy
        self.defaultCloseDelaySeconds = defaultCloseDelaySeconds
        self.loadTimeoutMillis = loadTimeoutMillis
        self.maxFallbackAttempts = maxFallbackAttempts
        self.cooldownSeconds = cooldownSeconds
        self.maxImpressionsPerSession = maxImpressionsPerSession
        self.allowHttp = allowHttp
        self.clickBehavior = clickBehavior
        self.allowedDomains = allowedDomains
        self.blockedDomains = blockedDomains
        self.enableDebugLogging = enableDebugLogging
    }

    /// Resolves the effective close delay for `item`, strictly clamped to `0...5` seconds.
    public func resolveCloseDelaySeconds(for item: UrlAdItem) -> Int {
        let requested = item.durationSeconds ?? defaultCloseDelaySeconds
        return min(max(requested, Self.minCloseDelaySeconds), Self.maxCloseDelaySeconds)
    }

    /// Resolves the effective click behavior for `item`.
    public func resolveClickBehavior(for item: UrlAdItem) -> ClickBehavior {
        item.clickBehavior ?? clickBehavior
    }

    internal static func normalizeDomains(_ domains: Set<String>) -> Set<String> {
        var result = Set<String>()
        for raw in domains {
            var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if cleaned.hasPrefix("*.") {
                cleaned = String(cleaned.dropFirst(2))
            }
            while cleaned.hasPrefix(".") { cleaned.removeFirst() }
            while cleaned.hasSuffix(".") { cleaned.removeLast() }
            if !cleaned.isEmpty {
                result.insert(cleaned)
            }
        }
        return result
    }

    /// Dual DSL & fluent Builder for `UrlAdsConfig`.
    public final class Builder {
        public var adSources: [UrlAdItem] = []
        public var urls: [String] = []
        public var rotationStrategy: RotationStrategy = .sequential
        public var defaultCloseDelaySeconds: Int = UrlAdsConfig.defaultCloseDelaySeconds
        public var loadTimeoutMillis: Int64 = UrlAdsConfig.defaultLoadTimeoutMillis
        public var maxFallbackAttempts: Int = UrlAdsConfig.defaultMaxFallbackAttempts
        public var cooldownSeconds: Int = 0
        public var maxImpressionsPerSession: Int? = nil
        public var allowHttp: Bool = false
        public var clickBehavior: ClickBehavior = .externalBrowser
        public var allowedDomains: Set<String> = []
        public var blockedDomains: Set<String> = []
        public var enableDebugLogging: Bool = false

        public init() {}

        @discardableResult
        public func adSources(_ items: [UrlAdItem]) -> Builder { adSources = items; return self }
        @discardableResult
        public func urls(_ urls: [String]) -> Builder { self.urls = urls; return self }
        @discardableResult
        public func rotationStrategy(_ strategy: RotationStrategy) -> Builder { rotationStrategy = strategy; return self }
        @discardableResult
        public func defaultCloseDelaySeconds(_ seconds: Int) -> Builder { defaultCloseDelaySeconds = seconds; return self }
        @discardableResult
        public func loadTimeoutMillis(_ millis: Int64) -> Builder { loadTimeoutMillis = millis; return self }
        @discardableResult
        public func maxFallbackAttempts(_ attempts: Int) -> Builder { maxFallbackAttempts = attempts; return self }
        @discardableResult
        public func cooldownSeconds(_ seconds: Int) -> Builder { cooldownSeconds = seconds; return self }
        @discardableResult
        public func maxImpressionsPerSession(_ max: Int?) -> Builder { maxImpressionsPerSession = max; return self }
        @discardableResult
        public func allowHttp(_ allow: Bool) -> Builder { allowHttp = allow; return self }
        @discardableResult
        public func clickBehavior(_ behavior: ClickBehavior) -> Builder { clickBehavior = behavior; return self }
        @discardableResult
        public func allowedDomains(_ domains: Set<String>) -> Builder { allowedDomains = domains; return self }
        @discardableResult
        public func blockedDomains(_ domains: Set<String>) -> Builder { blockedDomains = domains; return self }
        @discardableResult
        public func enableDebugLogging(_ enable: Bool) -> Builder { enableDebugLogging = enable; return self }

        public func build() -> UrlAdsConfig {
            var merged: [UrlAdItem] = adSources.map { $0.copy(weight: $0.effectiveWeight) }
            merged.append(contentsOf: urls.map(UrlAdItem.fromUrl))

            return UrlAdsConfig(
                adSources: merged,
                rotationStrategy: rotationStrategy,
                defaultCloseDelaySeconds: min(
                    max(defaultCloseDelaySeconds, UrlAdsConfig.minCloseDelaySeconds),
                    UrlAdsConfig.maxCloseDelaySeconds
                ),
                loadTimeoutMillis: min(
                    max(loadTimeoutMillis, UrlAdsConfig.minLoadTimeoutMillis),
                    UrlAdsConfig.maxLoadTimeoutMillis
                ),
                maxFallbackAttempts: min(
                    max(maxFallbackAttempts, UrlAdsConfig.minFallbackAttempts),
                    UrlAdsConfig.maxFallbackAttempts
                ),
                cooldownSeconds: max(0, cooldownSeconds),
                maxImpressionsPerSession: maxImpressionsPerSession.flatMap { $0 > 0 ? $0 : nil },
                allowHttp: allowHttp,
                clickBehavior: clickBehavior,
                allowedDomains: UrlAdsConfig.normalizeDomains(allowedDomains),
                blockedDomains: UrlAdsConfig.normalizeDomains(blockedDomains),
                enableDebugLogging: enableDebugLogging
            )
        }
    }
}
