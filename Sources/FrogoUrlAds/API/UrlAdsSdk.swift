import Foundation

/// Primary static entry point for configuring and managing the Frogo URL Ads iOS SDK.
///
/// Call `initialize` once during app startup (e.g. `AppDelegate` or SwiftUI `App.init()`).
public enum UrlAdsSdk {
    /// Initializes the SDK with a pre-built `UrlAdsConfig`.
    public static func initialize(config: UrlAdsConfig) {
        UrlAdsRuntime.initialize(config: config)
    }

    /// Initializes the SDK using a Swift builder closure.
    public static func initialize(_ configure: (UrlAdsConfig.Builder) -> Void) {
        let builder = UrlAdsConfig.Builder()
        configure(builder)
        initialize(config: builder.build())
    }

    /// Whether the SDK has been initialized.
    public static var isInitialized: Bool {
        UrlAdsRuntime.isInitialized()
    }

    /// Atomically replaces the active ad pool at runtime (e.g. after Firebase Remote Config fetch).
    /// All items are sanitized through the active `UrlAdsConfig` security rules.
    public static func updateSources(_ items: [UrlAdItem]) {
        UrlAdsRuntime.updateSources(items)
    }

    /// Convenience helper replacing the active ad pool with plain URL strings.
    public static func updateUrls(_ urls: [String]) {
        updateSources(urls.map(UrlAdItem.fromUrl))
    }

    /// Resets in-memory session impression count and cooldown timer.
    public static func resetSessionFrequencyCap() {
        UrlAdsRuntime.resetSessionFrequencyCap()
    }

    /// Returns the number of valid sanitized ad sources currently in the pool.
    public static var activeSourceCount: Int {
        UrlAdsRuntime.currentSanitizedPool().count
    }

    /// Returns the number of impressions displayed during the current app session.
    public static var sessionImpressionCount: Int {
        UrlAdsRuntime.frequencyCapManager.getImpressionsInSession()
    }

    /// Returns remaining cooldown duration in milliseconds, or `0` if ready.
    public static var remainingCooldownMillis: Int64 {
        guard let config = UrlAdsRuntime.currentConfig() else { return 0 }
        return UrlAdsRuntime.frequencyCapManager.getRemainingCooldownMillis(config: config)
    }
}
