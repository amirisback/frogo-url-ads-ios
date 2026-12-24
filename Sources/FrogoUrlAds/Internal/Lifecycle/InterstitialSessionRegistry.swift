import Foundation

internal final class InterstitialSession {
    let token: String
    let adItem: UrlAdItem
    let resolvedUrl: String
    let resolvedContentType: AdContentType
    let configSnapshot: UrlAdsConfig
    let showCallback: UrlInterstitialShowCallback?
    let createdAtRealtimeMs: Int64
    let onShowedInternal: () -> Void
    let onDismissedInternal: () -> Void

    private let lock = NSLock()
    private var _attachedToView: Bool = false
    private var _impressionDispatched: Bool = false
    private var _dismissedDispatched: Bool = false

    var isAttachedToView: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _attachedToView
    }

    var impressionDispatched: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _impressionDispatched
    }

    init(
        token: String,
        adItem: UrlAdItem,
        resolvedUrl: String,
        resolvedContentType: AdContentType,
        configSnapshot: UrlAdsConfig,
        showCallback: UrlInterstitialShowCallback?,
        createdAtRealtimeMs: Int64,
        onShowedInternal: @escaping () -> Void,
        onDismissedInternal: @escaping () -> Void
    ) {
        self.token = token
        self.adItem = adItem
        self.resolvedUrl = resolvedUrl
        self.resolvedContentType = resolvedContentType
        self.configSnapshot = configSnapshot
        self.showCallback = showCallback
        self.createdAtRealtimeMs = createdAtRealtimeMs
        self.onShowedInternal = onShowedInternal
        self.onDismissedInternal = onDismissedInternal
    }

    func markAttached() {
        lock.lock()
        defer { lock.unlock() }
        _attachedToView = true
    }

    func tryMarkImpressionDispatched() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if _impressionDispatched { return false }
        _impressionDispatched = true
        return true
    }

    func tryMarkDismissedDispatched() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if _dismissedDispatched { return false }
        _dismissedDispatched = true
        return true
    }
}

/// In-memory registry handing off active interstitial sessions via opaque UUID tokens
/// so view controllers never hold global leaked host state.
internal final class InterstitialSessionRegistry: @unchecked Sendable {
    static let defaultOrphanTtlMillis: Int64 = 60_000

    private let clock: UrlAdsClock
    private let orphanTtlMillis: Int64
    private let lock = NSLock()
    private var sessions: [String: InterstitialSession] = [:]
    private var displayActive: Bool = false
    private var displayAcquiredAtMs: Int64?

    init(
        clock: UrlAdsClock = SystemElapsedClock.shared,
        orphanTtlMillis: Int64 = InterstitialSessionRegistry.defaultOrphanTtlMillis
    ) {
        self.clock = clock
        self.orphanTtlMillis = orphanTtlMillis
    }

    /// Whether an interstitial currently owns the display. Expired orphans are swept first.
    var isShowing: Bool {
        lock.lock()
        defer { lock.unlock() }
        _ = sweepOrphansLocked()
        return displayActive
    }

    func tryAcquireDisplay() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        _ = sweepOrphansLocked()
        if displayActive { return false }
        displayActive = true
        displayAcquiredAtMs = clock.elapsedRealtimeMillis()
        return true
    }

    func releaseDisplay() {
        lock.lock()
        defer { lock.unlock() }
        displayActive = false
        displayAcquiredAtMs = nil
    }

    func register(
        adItem: UrlAdItem,
        resolvedUrl: String,
        resolvedContentType: AdContentType,
        configSnapshot: UrlAdsConfig,
        showCallback: UrlInterstitialShowCallback?,
        onShowedInternal: @escaping () -> Void = {},
        onDismissedInternal: @escaping () -> Void = {}
    ) -> InterstitialSession {
        lock.lock()
        defer { lock.unlock() }
        _ = sweepOrphansLocked()
        let token = UUID().uuidString
        let session = InterstitialSession(
            token: token,
            adItem: adItem,
            resolvedUrl: resolvedUrl,
            resolvedContentType: resolvedContentType,
            configSnapshot: configSnapshot,
            showCallback: showCallback,
            createdAtRealtimeMs: clock.elapsedRealtimeMillis(),
            onShowedInternal: onShowedInternal,
            onDismissedInternal: onDismissedInternal
        )
        sessions[token] = session
        displayAcquiredAtMs = nil
        return session
    }

    func get(token: String?) -> InterstitialSession? {
        guard let token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        lock.lock()
        defer { lock.unlock() }
        return sessions[token]
    }

    func markAttached(token: String?) -> InterstitialSession? {
        guard let token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        lock.lock()
        defer { lock.unlock() }
        guard let session = sessions[token] else { return nil }
        session.markAttached()
        return session
    }

    @discardableResult
    func remove(token: String?) -> InterstitialSession? {
        guard let token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        lock.lock()
        defer { lock.unlock() }
        return sessions.removeValue(forKey: token)
    }

    @discardableResult
    func sweepOrphans() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return sweepOrphansLocked()
    }

    func activeSessionCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return sessions.count
    }

    func clearAll() {
        lock.lock()
        defer { lock.unlock() }
        sessions.removeAll()
        displayActive = false
        displayAcquiredAtMs = nil
    }

    private func sweepOrphansLocked() -> Int {
        let now = clock.elapsedRealtimeMillis()
        var removedKeys: [String] = []
        for (key, session) in sessions {
            let age = now - session.createdAtRealtimeMs
            if !session.isAttachedToView && age >= orphanTtlMillis {
                removedKeys.append(key)
            }
        }
        for key in removedKeys {
            sessions.removeValue(forKey: key)
        }
        let hasFreshPendingDisplay = displayAcquiredAtMs.map { (now - $0) < orphanTtlMillis } ?? false
        if sessions.isEmpty && !hasFreshPendingDisplay && (!removedKeys.isEmpty || displayAcquiredAtMs != nil) {
            displayActive = false
            displayAcquiredAtMs = nil
        }
        return removedKeys.count
    }
}
