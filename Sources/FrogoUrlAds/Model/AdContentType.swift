import Foundation

/// Hints how a `UrlAdItem.url` should be presented inside the interstitial surface.
public enum AdContentType: String, CaseIterable, Sendable, Equatable {
    /// Automatically detects image URLs/Content-Types vs standard web landing pages.
    case auto = "AUTO"

    /// Renders the URL directly as an interactive web page in the hardened WKWebView.
    case webPage = "WEB_PAGE"

    /// Wraps a direct image URL in a lightweight dark-backdrop aspect-fit HTML stage.
    case image = "IMAGE"

    /// Renders a lightweight native promo card optimized for Shopee, Tokopedia, TikTok, Play Store, and social links.
    case affiliateCard = "AFFILIATE_CARD"

    /// Reserved for future native video support; rendered via WKWebView fallback in v1.0.0.
    case video = "VIDEO"
}
