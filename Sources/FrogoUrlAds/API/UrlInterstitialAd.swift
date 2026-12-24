import Foundation
#if canImport(UIKit) && !os(watchOS)
import UIKit
#endif

/// AdMob-like interstitial ad controller with `load()` -> `isReady` -> `show(from:callback:)` -> `destroy()` lifecycle.
///
/// Retains no `UIViewController` reference to guarantee zero host memory leaks.
public final class UrlInterstitialAd {
    private let lifecycleLock = NSLock()
    private var preparedAd: PreparedAd?
    private var activeLoadOperation: Operation?
    private var activePrefetchOperation: Operation?
    private var pendingLoadCallbacks: [UrlInterstitialLoadCallback] = []
    private var loading = false
    private var destroyed = false

    public init() {}

    /// Whether an ad is loaded, ready to show, and this controller has not been destroyed.
    public var isReady: Bool {
        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }
        return !destroyed && preparedAd != nil
    }

    /// Loads the next ad. A call made while a load is already running joins it, and its
    /// callback receives the same result.
    public func load(callback: UrlInterstitialLoadCallback? = nil) {
        lifecycleLock.lock()
        if destroyed {
            lifecycleLock.unlock()
            return
        }
        // Join before validating: sources or caps may have changed since the running load began.
        if loading {
            if let callback { pendingLoadCallbacks.append(callback) }
            lifecycleLock.unlock()
            return
        }
        lifecycleLock.unlock()

        guard let runtimeState = UrlAdsRuntime.currentState() else {
            dispatchLoadFailure(
                callback,
                error: UrlAdError(code: .notInitialized, message: "UrlAdsSdk.initialize() must be called before load()")
            )
            return
        }

        let config = runtimeState.config
        if case let .capped(reason, _) = UrlAdsRuntime.frequencyCapManager.checkEligibility(config: config) {
            dispatchLoadFailure(callback, error: UrlAdError(code: .frequencyCapped, message: reason))
            return
        }

        let sanitizedPool = runtimeState.sanitizedPool
        guard !sanitizedPool.isEmpty else {
            dispatchLoadFailure(
                callback,
                error: UrlAdError(
                    code: .emptyOrInvalidSources,
                    message: "No valid ad URLs available after security sanitization"
                )
            )
            return
        }

        lifecycleLock.lock()
        if destroyed {
            lifecycleLock.unlock()
            return
        }
        if let callback { pendingLoadCallbacks.append(callback) }
        if loading {
            lifecycleLock.unlock()
            return
        }
        loading = true
        preparedAd = nil
        lifecycleLock.unlock()

        let coordinator = FallbackLoadCoordinator(
            rotationEngine: UrlAdsRuntime.rotationEngine,
            prober: UrlAdsRuntime.preflightProber,
            hostResolver: UrlAdsRuntime.hostResolver
        )

        let operation = BlockOperation()
        operation.addExecutionBlock { [weak self, weak operation] in
            guard let self else { return }

            let outcome = coordinator.executeLoad(
                pool: sanitizedPool,
                config: config,
                isCancelled: { [weak self, weak operation] in
                    guard let self else { return true }
                    return self.isDestroyed || (operation?.isCancelled ?? false)
                }
            )

            defer {
                self.lifecycleLock.lock()
                if self.activeLoadOperation === operation {
                    self.activeLoadOperation = nil
                }
                self.lifecycleLock.unlock()
            }

            guard !self.isDestroyed, !(operation?.isCancelled ?? false) else { return }

            switch outcome {
            case let .loaded(loadedAd):
                self.lifecycleLock.lock()
                if self.destroyed {
                    self.lifecycleLock.unlock()
                    return
                }
                self.preparedAd = loadedAd
                self.lifecycleLock.unlock()

                if loadedAd.resolvedContentType == .affiliateCard {
                    self.prefetchAffiliateMedia(loadedAd, config: config)
                }
                self.finishLoad { $0.onAdLoaded(adItem: loadedAd.adItem) }

            case let .failed(error):
                self.finishLoad { $0.onAdFailedToLoad(error: error) }

            case .cancelled:
                break
            }
        }

        lifecycleLock.lock()
        if destroyed {
            lifecycleLock.unlock()
            operation.cancel()
            return
        }
        activeLoadOperation = operation
        lifecycleLock.unlock()

        UrlAdsRuntime.backgroundQueue.addOperation(operation)
    }

    /// Closure convenience wrapper around `load(callback:)`.
    public func load(
        onLoaded: @escaping (UrlAdItem) -> Void = { _ in },
        onFailed: @escaping (UrlAdError) -> Void = { _ in }
    ) {
        load(callback: ClosureUrlInterstitialLoadCallback(onLoaded: onLoaded, onFailed: onFailed))
    }

    /// Swift concurrency convenience wrapper around `load(callback:)`.
    @available(iOS 15.0, macOS 12.0, *)
    public func load() async throws -> UrlAdItem {
        try await withCheckedThrowingContinuation { continuation in
            let resumed = LockedBool()
            load(
                onLoaded: { item in
                    if resumed.trySetTrue() {
                        continuation.resume(returning: item)
                    }
                },
                onFailed: { error in
                    if resumed.trySetTrue() {
                        continuation.resume(throwing: error)
                    }
                }
            )
        }
    }

    #if canImport(UIKit) && !os(watchOS)
    /// Presents the loaded interstitial ad modally from `viewController`.
    public func show(from viewController: UIViewController, callback: UrlInterstitialShowCallback? = nil) {
        lifecycleLock.lock()
        let isDestroyedSnapshot = destroyed
        let currentPreparedSnapshot = preparedAd
        lifecycleLock.unlock()

        if isDestroyedSnapshot {
            dispatchShowError(
                callback,
                adItem: nil,
                error: UrlAdError(code: .adNotReady, message: "UrlInterstitialAd has been destroyed")
            )
            return
        }

        guard UrlAdsRuntime.isInitialized() else {
            dispatchShowError(
                callback,
                adItem: nil,
                error: UrlAdError(code: .notInitialized, message: "UrlAdsSdk.initialize() must be called before show()")
            )
            return
        }

        guard ViewControllerStateGuard.isUsable(viewController) else {
            dispatchShowError(
                callback,
                adItem: currentPreparedSnapshot?.adItem,
                error: UrlAdError(
                    code: .invalidActivityState,
                    message: "Host UIViewController is not attached to a window, is dismissing, or already presenting"
                )
            )
            return
        }

        if UrlAdsRuntime.sessionRegistry.isShowing {
            dispatchShowError(
                callback,
                adItem: currentPreparedSnapshot?.adItem,
                error: UrlAdError(code: .alreadyShowing, message: "Another interstitial ad is currently being displayed")
            )
            return
        }

        guard let config = UrlAdsRuntime.currentConfig() else {
            dispatchShowError(
                callback,
                adItem: nil,
                error: UrlAdError(code: .notInitialized, message: "UrlAdsSdk configuration is unavailable")
            )
            return
        }

        if case let .capped(reason, _) = UrlAdsRuntime.frequencyCapManager.checkEligibility(config: config) {
            dispatchShowError(
                callback,
                adItem: currentPreparedSnapshot?.adItem,
                error: UrlAdError(code: .frequencyCapped, message: reason)
            )
            return
        }

        lifecycleLock.lock()
        let prepared = preparedAd
        preparedAd = nil
        lifecycleLock.unlock()

        guard let prepared else {
            dispatchShowError(
                callback,
                adItem: nil,
                error: UrlAdError(code: .adNotReady, message: "Interstitial ad is not ready; call load() first")
            )
            return
        }

        guard UrlAdsRuntime.sessionRegistry.tryAcquireDisplay() else {
            lifecycleLock.lock()
            if !destroyed && preparedAd == nil {
                preparedAd = prepared
            }
            lifecycleLock.unlock()
            dispatchShowError(
                callback,
                adItem: prepared.adItem,
                error: UrlAdError(code: .alreadyShowing, message: "Another interstitial ad is currently being displayed")
            )
            return
        }

        let session = UrlAdsRuntime.sessionRegistry.register(
            adItem: prepared.adItem,
            resolvedUrl: prepared.resolvedUrl,
            resolvedContentType: prepared.resolvedContentType,
            configSnapshot: config,
            showCallback: callback,
            onShowedInternal: {
                UrlAdsRuntime.frequencyCapManager.recordImpression()
            },
            onDismissedInternal: {
                UrlAdsRuntime.frequencyCapManager.recordDismissal()
            }
        )

        MainThreadDispatcher.post {
            guard ViewControllerStateGuard.isUsable(viewController) else {
                UrlAdsRuntime.sessionRegistry.remove(token: session.token)
                UrlAdsRuntime.sessionRegistry.releaseDisplay()
                callback?.onAdError(
                    adItem: prepared.adItem,
                    error: UrlAdError(
                        code: .invalidActivityState,
                        message: "Host UIViewController became unavailable before presentation"
                    )
                )
                return
            }

            let interstitialVC = UrlInterstitialViewController(sessionToken: session.token)
            interstitialVC.modalPresentationStyle = .overFullScreen
            interstitialVC.modalTransitionStyle = .crossDissolve
            viewController.present(interstitialVC, animated: true)
        }
    }

    /// Closure convenience wrapper around `show(from:callback:)`.
    public func show(
        from viewController: UIViewController,
        onShowed: @escaping (UrlAdItem) -> Void = { _ in },
        onClicked: @escaping (UrlAdItem, String) -> Void = { _, _ in },
        onDismissed: @escaping (UrlAdItem) -> Void = { _ in },
        onError: @escaping (UrlAdItem?, UrlAdError) -> Void = { _, _ in }
    ) {
        show(
            from: viewController,
            callback: ClosureUrlInterstitialShowCallback(
                onShowed: onShowed,
                onClicked: onClicked,
                onDismissed: onDismissed,
                onError: onError
            )
        )
    }
    #endif

    /// Cancels any in-flight load or media prefetch and clears prepared ad state.
    public func destroy() {
        lifecycleLock.lock()
        destroyed = true
        loading = false
        pendingLoadCallbacks.removeAll()
        preparedAd = nil
        let loadOp = activeLoadOperation
        activeLoadOperation = nil
        let prefetchOp = activePrefetchOperation
        activePrefetchOperation = nil
        lifecycleLock.unlock()

        loadOp?.cancel()
        prefetchOp?.cancel()
    }

    private var isDestroyed: Bool {
        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }
        return destroyed
    }

    private func prefetchAffiliateMedia(_ loadedAd: PreparedAd, config: UrlAdsConfig) {
        guard !isDestroyed else { return }

        let operation = BlockOperation()
        operation.addExecutionBlock { [weak self, weak operation] in
            defer {
                guard let self else { return }
                self.lifecycleLock.lock()
                if self.activePrefetchOperation === operation {
                    self.activePrefetchOperation = nil
                }
                self.lifecycleLock.unlock()
            }

            guard let self, !self.isDestroyed, !(operation?.isCancelled ?? false) else { return }
            let meta = loadedAd.adItem.affiliate
            let explicitImage = meta?.imageUrl?.nonBlank
            var candidates: [String] = []
            if let pageUrl = meta?.productPageUrl?.nonBlank {
                candidates.append(pageUrl)
            }
            candidates.append(loadedAd.resolvedUrl)

            let detectedPlatform = meta?.platform ?? AffiliatePlatform.detect(loadedAd.resolvedUrl)
            let shouldFetchOg = explicitImage == nil ||
                detectedPlatform == .playStore ||
                detectedPlatform.isSocialOrCreator

            let og = shouldFetchOg ? OpenGraphMetadataFetcher.fetchBest(candidateUrls: candidates, config: config) : nil
            let imageToWarm = explicitImage ?? og?.imageUrl
            if let imageToWarm, !self.isDestroyed, !(operation?.isCancelled ?? false) {
                SafeImageLoader.prefetch(imageToWarm, config: config)
            }
            let galleryToWarm = (meta?.galleryUrls.isEmpty == false ? meta?.galleryUrls : og?.screenshotUrls) ?? []
            for mediaUrl in galleryToWarm.prefix(3) {
                guard !self.isDestroyed, !(operation?.isCancelled ?? false) else { break }
                SafeImageLoader.prefetch(mediaUrl, config: config)
            }
        }

        lifecycleLock.lock()
        if destroyed {
            lifecycleLock.unlock()
            operation.cancel()
            return
        }
        let previous = activePrefetchOperation
        activePrefetchOperation = operation
        lifecycleLock.unlock()

        previous?.cancel()
        UrlAdsRuntime.mediaQueue.addOperation(operation)
    }

    private func finishLoad(_ notify: @escaping (UrlInterstitialLoadCallback) -> Void) {
        lifecycleLock.lock()
        loading = false
        let callbacks = pendingLoadCallbacks
        pendingLoadCallbacks.removeAll()
        lifecycleLock.unlock()

        guard !callbacks.isEmpty else { return }
        MainThreadDispatcher.post { [weak self] in
            guard let self, !self.isDestroyed else { return }
            for callback in callbacks {
                if !self.isDestroyed {
                    notify(callback)
                }
            }
        }
    }

    private func dispatchLoadFailure(_ callback: UrlInterstitialLoadCallback?, error: UrlAdError) {
        guard let callback else { return }
        MainThreadDispatcher.post { [weak self] in
            guard let self, !self.isDestroyed else { return }
            callback.onAdFailedToLoad(error: error)
        }
    }

    private func dispatchShowError(_ callback: UrlInterstitialShowCallback?, adItem: UrlAdItem?, error: UrlAdError) {
        guard let callback else { return }
        MainThreadDispatcher.post {
            callback.onAdError(adItem: adItem, error: error)
        }
    }
}

private final class LockedBool: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    func trySetTrue() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if value { return false }
        value = true
        return true
    }
}
