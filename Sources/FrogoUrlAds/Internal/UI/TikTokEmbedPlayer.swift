import Foundation
#if canImport(UIKit) && canImport(WebKit) && !os(watchOS)
import UIKit
import WebKit
#endif

/// Plays a TikTok video through TikTok's official Embed Player
/// (https://developers.tiktok.com/doc/embed-player/).
/// The SDK never reads the video page or the video file directly.
internal enum TikTokEmbedPlayer {
    private static let playerBaseUrl = "https://www.tiktok.com/player/v1/"
    private static let playerPathPrefix = "/player/"
    private static let playerParams =
        "autoplay=1&loop=1&force_muted=1&volume_control=0&fullscreen_button=0&rel=0&native_context_menu=0"

    /// Returns the TikTok video ID to play for an ad, or `nil` when regular cards should be used.
    /// An explicit `affiliate.videoUrl` decides on its own so a direct video file is never replaced.
    static func resolveVideoId(affiliate: AffiliateMetadata?, resolvedUrl: String, config: UrlAdsConfig) -> String? {
        let candidates: [String]
        if let explicitVideo = affiliate?.videoUrl?.nonBlank {
            candidates = [explicitVideo]
        } else {
            var list: [String] = [resolvedUrl]
            if let pageUrl = affiliate?.productPageUrl?.nonBlank {
                list.append(pageUrl)
            }
            candidates = list
        }

        guard let videoId = candidates.compactMap({ AffiliatePlatform.extractTikTokVideoId($0) }).first else {
            return nil
        }
        guard case .valid = UrlSanitizer.validate(buildPlayerUrl(videoId: videoId), config: config) else {
            return nil
        }
        return videoId
    }

    static func buildPlayerUrl(videoId: String) -> String {
        "\(playerBaseUrl)\(videoId)?\(playerParams)"
    }

    /// Hosts the player in an iframe and hides it when TikTok reports a non-autoplay error.
    static func buildHostHtml(videoId: String) -> String {
        let escapedUrl = buildPlayerUrl(videoId: videoId).replacingOccurrences(of: "&", with: "&amp;")
        return """
        <!DOCTYPE html>
        <html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>html,body{margin:0;height:100%;overflow:hidden;background:transparent}
        iframe{display:block;border:0;width:100%;height:100%}</style></head>
        <body><iframe id="player" allow="autoplay" src="\(escapedUrl)"></iframe>
        <script>
        var player = document.getElementById('player');
        window.addEventListener('message', function (event) {
          var data = event.data;
          if (event.source !== player.contentWindow || !data || !data['x-tiktok-player']) return;
          var autoplayBlocked = data.value && data.value.errorCode === 3002;
          if (data.type === 'onPlayerError' && !autoplayBlocked) player.style.display = 'none';
        });
        </script></body></html>
        """
    }

    #if canImport(UIKit) && canImport(WebKit) && !os(watchOS)
    static func createView(
        videoId: String,
        config: UrlAdsConfig,
        onLinkTapped: @escaping (String) -> Void
    ) -> (webView: WKWebView, delegate: PlayerNavigationDelegate) {
        let webConfig = WebViewSecurityConfig.makeConfiguration(
            enableJavaScript: true,
            allowsInlineMediaPlayback: true,
            mediaRequiresUserGesture: false
        )
        let webView = WKWebView(frame: .zero, configuration: webConfig)
        webView.backgroundColor = .clear
        webView.isOpaque = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.backgroundColor = .clear

        let delegate = PlayerNavigationDelegate(config: config, onLinkTapped: onLinkTapped)
        webView.navigationDelegate = delegate

        let bundleId = Bundle.main.bundleIdentifier ?? "com.frogobox.urlads"
        let baseURL = URL(string: "https://\(bundleId)")
        webView.loadHTMLString(buildHostHtml(videoId: videoId), baseURL: baseURL)
        return (webView, delegate)
    }

    static func release(_ webView: WKWebView) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.removeFromSuperview()
    }

    final class PlayerNavigationDelegate: NSObject, WKNavigationDelegate {
        private let config: UrlAdsConfig
        private let onLinkTapped: (String) -> Void

        init(config: UrlAdsConfig, onLinkTapped: @escaping (String) -> Void) {
            self.config = config
            self.onLinkTapped = onLinkTapped
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            let target = url.absoluteString
            if navigationAction.targetFrame?.isMainFrame == false {
                decisionHandler(isPlayerUrl(url) ? .allow : .cancel)
                return
            }
            if navigationAction.navigationType == .other && target.hasPrefix("https://\(Bundle.main.bundleIdentifier ?? "com.frogobox.urlads")") {
                decisionHandler(.allow)
                return
            }
            if navigationAction.navigationType == .linkActivated,
               case .valid = UrlSanitizer.validate(target, config: config) {
                MainThreadDispatcher.post { [weak self] in
                    self?.onLinkTapped(target)
                }
            }
            decisionHandler(.cancel)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            webView.isHidden = true
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            webView.isHidden = true
        }

        func webView(
            _ webView: WKWebView,
            didReceive challenge: URLAuthenticationChallenge,
            completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
        ) {
            if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            completionHandler(.performDefaultHandling, nil)
        }

        private func isPlayerUrl(_ url: URL) -> Bool {
            guard let host = url.host?.lowercased() else { return false }
            return UrlSanitizer.matchesDomain(host: host, domain: "tiktok.com") &&
                url.path.hasPrefix(TikTokEmbedPlayer.playerPathPrefix)
        }
    }
    #endif
}
