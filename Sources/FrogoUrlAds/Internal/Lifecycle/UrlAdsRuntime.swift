import Foundation

/// Internal process-wide runtime container owned by `UrlAdsSdk`.
/// Retains no UIViewController references and exposes atomic config/pool snapshots.
internal enum UrlAdsRuntime {
    struct RuntimeState {
        let config: UrlAdsConfig
        let sanitizedPool: [UrlAdItem]
    }

    private static let stateLock = NSLock()
    private static var state: RuntimeState?

    static let rotationEngine = AdRotationEngine()
    static let frequencyCapManager = FrequencyCapManager(clock: SystemElapsedClock.shared)
    static let sessionRegistry = InterstitialSessionRegistry(clock: SystemElapsedClock.shared)

    private static var _preflightProber: UrlPreflightProber = HttpPreflightProber(clock: SystemElapsedClock.shared)
    static var preflightProber: UrlPreflightProber {
        get {
            stateLock.lock()
            defer { stateLock.unlock() }
            return _preflightProber
        }
        set {
            stateLock.lock()
            defer { stateLock.unlock() }
            _preflightProber = newValue
        }
    }

    private static var _hostResolver: HostResolver = DnsHostResolver.shared
    static var hostResolver: HostResolver {
        get {
            stateLock.lock()
            defer { stateLock.unlock() }
            return _hostResolver
        }
        set {
            stateLock.lock()
            defer { stateLock.unlock() }
            _hostResolver = newValue
        }
    }

    static let backgroundQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "com.frogobox.urlads.preflight"
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .userInitiated
        return queue
    }()

    static let mediaQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "com.frogobox.urlads.media"
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .utility
        return queue
    }()

    static func initialize(config: UrlAdsConfig) {
        let sanitizedCount: Int
        stateLock.lock()
        UrlAdsLogger.enabled = config.enableDebugLogging
        let items = UrlSanitizer.sanitizeItems(config.adSources, config: config)
        state = RuntimeState(config: config, sanitizedPool: items)
        rotationEngine.reset()
        OpenGraphMetadataFetcher.clearCache()
        SafeImageLoader.clearCache()
        sanitizedCount = items.count
        stateLock.unlock()

        UrlAdsLogger.d(
            "UrlAdsSdk initialized: \(sanitizedCount)/\(config.adSources.count) valid sources, " +
                "strategy=\(config.rotationStrategy.rawValue), delay=\(config.defaultCloseDelaySeconds)s, " +
                "allowHttp=\(config.allowHttp)"
        )
    }

    static func isInitialized() -> Bool {
        currentState() != nil
    }

    static func currentState() -> RuntimeState? {
        stateLock.lock()
        defer { stateLock.unlock() }
        return state
    }

    static func currentConfig() -> UrlAdsConfig? {
        currentState()?.config
    }

    static func currentSanitizedPool() -> [UrlAdItem] {
        currentState()?.sanitizedPool ?? []
    }

    static func updateSources(_ items: [UrlAdItem]) {
        stateLock.lock()
        guard let current = state else {
            stateLock.unlock()
            return
        }
        let sanitized = UrlSanitizer.sanitizeItems(items, config: current.config)
        state = RuntimeState(config: current.config, sanitizedPool: sanitized)
        rotationEngine.reset()
        let count = sanitized.count
        stateLock.unlock()

        UrlAdsLogger.d("Updated ad sources: \(count)/\(items.count) valid")
    }

    static func resetSessionFrequencyCap() {
        frequencyCapManager.reset()
    }

    internal static func resetForTesting() {
        stateLock.lock()
        state = nil
        _preflightProber = HttpPreflightProber(clock: SystemElapsedClock.shared)
        _hostResolver = DnsHostResolver.shared
        rotationEngine.reset()
        frequencyCapManager.reset()
        sessionRegistry.clearAll()
        OpenGraphMetadataFetcher.clearCache()
        SafeImageLoader.clearCache()
        UrlAdsLogger.enabled = false
        stateLock.unlock()
    }
}
