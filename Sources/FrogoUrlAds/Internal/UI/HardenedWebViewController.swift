#if canImport(UIKit) && canImport(WebKit) && !os(watchOS)
import UIKit
import WebKit

/// Owns the lifecycle, security configuration, timeout cancellation, navigation policy,
/// and anti-leak teardown of the interstitial `WKWebView`.
internal final class HardenedWebViewController: NSObject, WKNavigationDelegate, WKUIDelegate {
    private let adItem: UrlAdItem
    private let config: UrlAdsConfig
    private let onProgressChanged: (Int) -> Void
    private let onPageReady: () -> Void
    private let onUserClick: (String) -> Void
    private let onOpenExternal: (String) -> Void
    private let onRenderError: (String) -> Void
    private let onRenderProcessCrashed: () -> Void

    private(set) var webView: WKWebView?
    private var progressObservation: NSKeyValueObservation?
    private var timeoutWorkItem: DispatchWorkItem?
    private var nonGestureRedirects = 0
    private var hasReportedPageReady = false
    private var hasFailed = false
    private var tornDown = false

    init(
        adItem: UrlAdItem,
        config: UrlAdsConfig,
        onProgressChanged: @escaping (Int) -> Void,
        onPageReady: @escaping () -> Void,
        onUserClick: @escaping (String) -> Void,
        onOpenExternal: @escaping (String) -> Void,
        onRenderError: @escaping (String) -> Void,
        onRenderProcessCrashed: @escaping () -> Void
    ) {
        self.adItem = adItem
        self.config = config
        self.onProgressChanged = onProgressChanged
        self.onPageReady = onPageReady
        self.onUserClick = onUserClick
        self.onOpenExternal = onOpenExternal
        self.onRenderError = onRenderError
        self.onRenderProcessCrashed = onRenderProcessCrashed
        super.init()

        let configuration = WebViewSecurityConfig.makeConfiguration(enableJavaScript: false)
        let created = WKWebView(frame: .zero, configuration: configuration)
        created.backgroundColor = UrlAdsColors.backdropCanvas
        created.isOpaque = true
        created.scrollView.backgroundColor = UrlAdsColors.backdropCanvas
        created.scrollView.showsHorizontalScrollIndicator = false
        created.scrollView.showsVerticalScrollIndicator = true
        created.allowsBackForwardNavigationGestures = false
        created.navigationDelegate = self
        created.uiDelegate = self

        progressObservation = created.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            guard let self, !self.tornDown else { return }
            let pct = Int((view.estimatedProgress * 100.0).rounded())
            self.onProgressChanged(min(max(pct, 0), 100))
        }

        self.webView = created
    }

    func loadContent(resolvedUrl: String, resolvedContentType: AdContentType) {
        guard let targetView = webView else { return }
        let validation = UrlSanitizer.validate(resolvedUrl, config: config)
        guard case let .valid(normalizedUrl, _, _) = validation else {
            let reason: String
            if case let .invalid(msg) = validation { reason = msg } else { reason = "Invalid URL" }
            onRenderError("Blocked unsafe URL before WebView load: \(reason)")
            return
        }
        if UrlSanitizer.isBlockedDownload(url: normalizedUrl, mimeType: nil) {
            onRenderError("Blocked prohibited download URL before WebView load")
            return
        }

        scheduleTimeout()

        let shouldRenderAsImage = resolvedContentType == .image ||
            (resolvedContentType == .auto && UrlSanitizer.isLikelyImageUrl(normalizedUrl))
        WebViewSecurityConfig.configureJavaScript(targetView, enabled: !shouldRenderAsImage)

        if shouldRenderAsImage {
            let safeClickUrl = adItem.clickUrl.flatMap { rawClick -> String? in
                if case let .valid(normalized, _, _) = UrlSanitizer.validate(rawClick, config: config) {
                    return normalized
                }
                return nil
            }
            let html = ImageHtmlWrapper.buildHtml(
                imageUrl: normalizedUrl,
                clickUrl: safeClickUrl,
                altText: adItem.title
            )
            targetView.loadHTMLString(html, baseURL: URL(string: normalizedUrl))
        } else if let url = URL(string: normalizedUrl) {
            targetView.load(URLRequest(url: url))
        } else {
            onRenderError("Malformed URL before WebView load")
        }
    }

    func navigateInWebView(_ urlString: String) {
        guard let targetView = webView else { return }
        guard case let .valid(normalizedUrl, _, _) = UrlSanitizer.validate(urlString, config: config),
              !UrlSanitizer.isBlockedDownload(url: normalizedUrl, mimeType: nil),
              let url = URL(string: normalizedUrl) else {
            return
        }
        let isImage = UrlSanitizer.isLikelyImageUrl(normalizedUrl)
        WebViewSecurityConfig.configureJavaScript(targetView, enabled: !isImage)
        targetView.load(URLRequest(url: url))
    }

    func teardown() {
        guard !tornDown else { return }
        tornDown = true
        cancelTimeout()
        progressObservation?.invalidate()
        progressObservation = nil

        guard let target = webView else { return }
        webView = nil
        target.stopLoading()
        target.navigationDelegate = nil
        target.uiDelegate = nil
        target.removeFromSuperview()
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        let rawUrl = url.absoluteString
        if rawUrl == "about:blank" {
            decisionHandler(.allow)
            return
        }

        let validation = UrlSanitizer.validate(rawUrl, config: config)
        guard case let .valid(normalizedUrl, _, host) = validation else {
            if case let .invalid(reason) = validation {
                UrlAdsLogger.w("Blocked WKWebView navigation: \(reason)")
            }
            decisionHandler(.cancel)
            return
        }

        if UrlSanitizer.isBlockedDownload(url: normalizedUrl, mimeType: nil) {
            UrlAdsLogger.w("Blocked WKWebView download URL: \(UrlSanitizer.redactForLogging(normalizedUrl))")
            decisionHandler(.cancel)
            return
        }

        let hasUserGesture = navigationAction.navigationType == .linkActivated
        if hasUserGesture {
            nonGestureRedirects = 0
            onUserClick(normalizedUrl)
            switch config.resolveClickBehavior(for: adItem) {
            case .externalBrowser:
                onOpenExternal(normalizedUrl)
                decisionHandler(.cancel)
            case .inAppWebView:
                decisionHandler(.allow)
            case .callbackOnly:
                decisionHandler(.cancel)
            }
            return
        }

        // Only guard main-frame non-gesture redirects
        guard navigationAction.targetFrame?.isMainFrame ?? true else {
            decisionHandler(.allow)
            return
        }

        // Block drive-by redirects to App Store / Play Store without user gesture
        if UrlSanitizer.matchesDomain(host: host, domain: "apps.apple.com") ||
            UrlSanitizer.matchesDomain(host: host, domain: "play.google.com") {
            UrlAdsLogger.w("Blocked drive-by store redirect without user gesture")
            decisionHandler(.cancel)
            return
        }

        if navigationAction.navigationType == .other {
            nonGestureRedirects += 1
            if nonGestureRedirects > UrlSanitizer.maxRedirectHops {
                UrlAdsLogger.w("Blocked WKWebView redirect chain exceeding \(UrlSanitizer.maxRedirectHops) hops")
                webView.stopLoading()
                reportFailure("Redirect limit (\(UrlSanitizer.maxRedirectHops)) exceeded")
                decisionHandler(.cancel)
                return
            }
        }

        decisionHandler(.allow)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if let url = navigationResponse.response.url?.absoluteString,
           UrlSanitizer.isBlockedDownload(url: url, mimeType: navigationResponse.response.mimeType) {
            UrlAdsLogger.w("Blocked WKWebView download response: \(UrlSanitizer.redactForLogging(url))")
            decisionHandler(.cancel)
            return
        }
        if navigationResponse.isForMainFrame,
           let http = navigationResponse.response as? HTTPURLResponse,
           http.statusCode >= 400 {
            reportFailure("HTTP \(http.statusCode) while rendering ad")
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        nonGestureRedirects = 0
        if hasFailed || webView.url?.absoluteString == "about:blank" { return }
        if !hasReportedPageReady {
            hasReportedPageReady = true
            cancelTimeout()
            onPageReady()
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        // Ignore deliberate cancellations triggered by our policy delegate
        if nsError.domain == WKErrorDomain && nsError.code == WKError.frameLoadInterruptedByPolicyChange.rawValue {
            return
        }
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        reportFailure("WKWebView error (\(nsError.code)): \(error.localizedDescription)")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        reportFailure("WKWebView error (\(nsError.code)): \(error.localizedDescription)")
    }

    func webView(
        _ webView: WKWebView,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        // Security invariant: NEVER trust invalid SSL/TLS certificates in any build configuration.
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
            completionHandler(.cancelAuthenticationChallenge, nil)
            webView.stopLoading()
            reportFailure("SSL certificate validation failed")
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        UrlAdsLogger.w("WKWebView content process terminated unexpectedly")
        hasFailed = true
        cancelTimeout()
        teardown()
        onRenderProcessCrashed()
    }

    // MARK: - WKUIDelegate (Block popups & JS phishing dialogs)

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        UrlAdsLogger.w("Blocked popup window request from ad content")
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        UrlAdsLogger.w("Blocked JS alert dialog from ad content")
        completionHandler()
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        UrlAdsLogger.w("Blocked JS confirm dialog from ad content")
        completionHandler(false)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        UrlAdsLogger.w("Blocked JS prompt dialog from ad content")
        completionHandler(nil)
    }

    // MARK: - Helpers

    private func scheduleTimeout() {
        cancelTimeout()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, !self.tornDown else { return }
            self.webView?.stopLoading()
            self.reportFailure("Ad page load timed out after \(self.config.loadTimeoutMillis)ms")
        }
        timeoutWorkItem = workItem
        let delay = DispatchTimeInterval.milliseconds(Int(config.loadTimeoutMillis))
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func cancelTimeout() {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
    }

    private func reportFailure(_ reason: String) {
        guard !hasFailed else { return }
        hasFailed = true
        cancelTimeout()
        onRenderError(reason)
    }
}
#endif
