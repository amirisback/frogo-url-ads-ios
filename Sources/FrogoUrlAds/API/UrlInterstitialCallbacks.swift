import Foundation

/// Callback protocol for asynchronous interstitial ad preloading.
/// All methods are guaranteed to be invoked on the main thread.
public protocol UrlInterstitialLoadCallback: AnyObject {
    func onAdLoaded(adItem: UrlAdItem)
    func onAdFailedToLoad(error: UrlAdError)
}

/// Callback protocol for interstitial presentation, click, dismissal, and runtime errors.
/// All methods are guaranteed to be invoked on the main thread.
public protocol UrlInterstitialShowCallback: AnyObject {
    func onAdShowed(adItem: UrlAdItem)
    func onAdClicked(adItem: UrlAdItem, targetUrl: String)
    func onAdDismissed(adItem: UrlAdItem)
    func onAdError(adItem: UrlAdItem?, error: UrlAdError)
}

/// Combined listener protocol for callers who prefer a single callback object.
public protocol UrlInterstitialListener: UrlInterstitialLoadCallback, UrlInterstitialShowCallback {}

/// Convenience open base class for callers who only want to override a subset of callbacks.
open class SimpleUrlInterstitialListener: UrlInterstitialListener {
    public init() {}
    open func onAdLoaded(adItem: UrlAdItem) {}
    open func onAdFailedToLoad(error: UrlAdError) {}
    open func onAdShowed(adItem: UrlAdItem) {}
    open func onAdClicked(adItem: UrlAdItem, targetUrl: String) {}
    open func onAdDismissed(adItem: UrlAdItem) {}
    open func onAdError(adItem: UrlAdItem?, error: UrlAdError) {}
}

/// Closure-backed adapter for `UrlInterstitialLoadCallback`.
public final class ClosureUrlInterstitialLoadCallback: UrlInterstitialLoadCallback {
    private let loadedHandler: (UrlAdItem) -> Void
    private let failedHandler: (UrlAdError) -> Void

    public init(
        onLoaded: @escaping (UrlAdItem) -> Void = { _ in },
        onFailed: @escaping (UrlAdError) -> Void = { _ in }
    ) {
        self.loadedHandler = onLoaded
        self.failedHandler = onFailed
    }

    public func onAdLoaded(adItem: UrlAdItem) { loadedHandler(adItem) }
    public func onAdFailedToLoad(error: UrlAdError) { failedHandler(error) }
}

/// Closure-backed adapter for `UrlInterstitialShowCallback`.
public final class ClosureUrlInterstitialShowCallback: UrlInterstitialShowCallback {
    private let showedHandler: (UrlAdItem) -> Void
    private let clickedHandler: (UrlAdItem, String) -> Void
    private let dismissedHandler: (UrlAdItem) -> Void
    private let errorHandler: (UrlAdItem?, UrlAdError) -> Void

    public init(
        onShowed: @escaping (UrlAdItem) -> Void = { _ in },
        onClicked: @escaping (UrlAdItem, String) -> Void = { _, _ in },
        onDismissed: @escaping (UrlAdItem) -> Void = { _ in },
        onError: @escaping (UrlAdItem?, UrlAdError) -> Void = { _, _ in }
    ) {
        self.showedHandler = onShowed
        self.clickedHandler = onClicked
        self.dismissedHandler = onDismissed
        self.errorHandler = onError
    }

    public func onAdShowed(adItem: UrlAdItem) { showedHandler(adItem) }
    public func onAdClicked(adItem: UrlAdItem, targetUrl: String) { clickedHandler(adItem, targetUrl) }
    public func onAdDismissed(adItem: UrlAdItem) { dismissedHandler(adItem) }
    public func onAdError(adItem: UrlAdItem?, error: UrlAdError) { errorHandler(adItem, error) }
}
