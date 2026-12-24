import Foundation

/// Controls how user-initiated ad clicks (link tap with user gesture or native CTA tap) are handled.
public enum ClickBehavior: String, CaseIterable, Sendable, Equatable {
    /// Opens the validated destination URL in an external browser via `UIApplication.shared.open`.
    case externalBrowser = "EXTERNAL_BROWSER"

    /// Navigates to the validated destination URL inside the interstitial WKWebView.
    case inAppWebView = "IN_APP_WEBVIEW"

    /// Notifies `UrlInterstitialShowCallback.onAdClicked(adItem:targetUrl:)` without navigating.
    case callbackOnly = "CALLBACK_ONLY"
}
