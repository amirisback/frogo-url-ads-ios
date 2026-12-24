#if canImport(WebKit) && canImport(UIKit) && !os(watchOS)
import WebKit

/// Applies mandatory WKWebView security hardening with zero `WKScriptMessageHandler`
/// bridges and non-persistent data storage (disabling third-party cookie persistence).
internal enum WebViewSecurityConfig {
    static func makeConfiguration(
        enableJavaScript: Bool = false,
        allowsInlineMediaPlayback: Bool = false,
        mediaRequiresUserGesture: Bool = true
    ) -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.allowsInlineMediaPlayback = allowsInlineMediaPlayback
        config.allowsAirPlayForMediaPlayback = false
        config.allowsPictureInPictureMediaPlayback = false
        config.suppressesIncrementalRendering = false
        config.mediaTypesRequiringUserActionForPlayback = mediaRequiresUserGesture ? .all : []

        let preferences = WKPreferences()
        preferences.javaScriptCanOpenWindowsAutomatically = false
        preferences.isFraudulentWebsiteWarningEnabled = true
        config.preferences = preferences

        let pagePrefs = WKWebpagePreferences()
        pagePrefs.allowsContentJavaScript = enableJavaScript
        config.defaultWebpagePreferences = pagePrefs

        return config
    }

    static func configureJavaScript(_ webView: WKWebView, enabled: Bool) {
        webView.configuration.defaultWebpagePreferences.allowsContentJavaScript = enabled
    }
}
#endif
