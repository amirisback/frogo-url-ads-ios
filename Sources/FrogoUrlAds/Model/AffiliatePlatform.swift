import Foundation

/// Supported marketplace, app store, and social/creator platforms for native promo card
/// styling, default CTA labels, and domain allowlist presets.
public enum AffiliatePlatform: String, CaseIterable, Sendable, Equatable {
    case shopee = "SHOPEE"
    case tiktok = "TIKTOK"
    case playStore = "PLAY_STORE"
    case youtube = "YOUTUBE"
    case tiktokAccount = "TIKTOK_ACCOUNT"
    case instagram = "INSTAGRAM"
    case x = "X"
    case lynkId = "LYNK_ID"
    /// Plain (non-affiliate) Tokopedia product link.
    case tokopedia = "TOKOPEDIA"
    /// Tokopedia store page, e.g. `https://www.tokopedia.com/{store}`.
    case tokopediaStore = "TOKOPEDIA_STORE"
    /// Plain (non-affiliate) TikTok Shop product link. Use `.tiktok` for TikTok affiliate links.
    case tiktokProduct = "TIKTOK_PRODUCT"
    case other = "OTHER"

    public var displayName: String {
        switch self {
        case .shopee: return "Shopee"
        case .tiktok: return "TikTok Shop"
        case .playStore: return "Google Play"
        case .youtube: return "YouTube"
        case .tiktokAccount: return "TikTok"
        case .instagram: return "Instagram"
        case .x: return "X"
        case .lynkId: return "Lynk.id"
        case .tokopedia: return "Tokopedia"
        case .tokopediaStore: return "Toko Tokopedia"
        case .tiktokProduct: return "TikTok Shop"
        case .other: return "Partner"
        }
    }

    public var badgeLabel: String {
        switch self {
        case .shopee: return "SHOPEE AFFILIATE"
        case .tiktok: return "TIKTOK AFFILIATE"
        case .playStore: return "GOOGLE PLAY"
        case .youtube: return "YOUTUBE"
        case .tiktokAccount: return "TIKTOK"
        case .instagram: return "INSTAGRAM"
        case .x: return "X"
        case .lynkId: return "LYNK.ID"
        case .tokopedia: return "TOKOPEDIA"
        case .tokopediaStore: return "TOKO TOKOPEDIA"
        case .tiktokProduct: return "TIKTOK SHOP"
        case .other: return "PRODUK PILIHAN"
        }
    }

    public var defaultCtaText: String {
        switch self {
        case .shopee: return "Beli di Shopee"
        case .tiktok: return "Beli di TikTok Shop"
        case .playStore: return "Install di Play Store"
        case .youtube: return "Tonton di YouTube"
        case .tiktokAccount: return "Ikuti di TikTok"
        case .instagram: return "Ikuti di Instagram"
        case .x: return "Ikuti di X"
        case .lynkId: return "Buka di Lynk.id"
        case .tokopedia: return "Beli di Tokopedia"
        case .tokopediaStore: return "Kunjungi Toko"
        case .tiktokProduct: return "Lihat di TikTok Shop"
        case .other: return "Lihat Produk"
        }
    }

    public var defaultDomains: Set<String> {
        switch self {
        case .shopee:
            return ["s.shopee.co.id", "shopee.co.id", "shp.ee", "shopee.com", "img.susercontent.com"]
        case .tiktok:
            return [
                "vt.tiktok.com", "vm.tiktok.com", "tiktok.com",
                "shop.tiktok.com", "shop-id.tokopedia.com", "vt.tokopedia.com", "tokopedia.com"
            ]
        case .playStore:
            return ["play.google.com", "play-lh.googleusercontent.com"]
        case .youtube:
            return [
                "youtube.com", "youtu.be", "m.youtube.com",
                "i.ytimg.com", "yt3.googleusercontent.com", "yt3.ggpht.com"
            ]
        case .tiktokAccount:
            return ["tiktok.com", "www.tiktok.com", "m.tiktok.com", "tiktokcdn.com"]
        case .instagram:
            return ["instagram.com", "instagr.am", "cdninstagram.com", "fbcdn.net"]
        case .x:
            return ["x.com", "twitter.com", "t.co", "pbs.twimg.com"]
        case .lynkId:
            return ["lynk.id", "cdn.lynk.id", "assets.lynk.id", "cdn.lynkid.my.id"]
        case .tokopedia, .tokopediaStore:
            return ["tokopedia.com", "tokopedia.link", "images.tokopedia.net"]
        case .tiktokProduct:
            return ["tiktok.com", "shop-id.tokopedia.com", "vt.tokopedia.com", "ibyteimg.com"]
        case .other:
            return []
        }
    }

    /// True for platforms promoting an account, channel, or store profile instead of a single product.
    public var isSocialOrCreator: Bool {
        switch self {
        case .youtube, .tiktokAccount, .instagram, .x, .lynkId, .tokopediaStore:
            return true
        default:
            return false
        }
    }

    /// Combined allowlist containing all supported marketplace, Play Store, and social/creator domains.
    public static let allDomains: Set<String> = {
        var combined = Set<String>()
        for platform in AffiliatePlatform.allCases where platform != .other {
            combined.formUnion(platform.defaultDomains)
        }
        return combined
    }()

    private static let reservedInstagramSegments: Set<String> = [
        "p", "reel", "reels", "stories", "explore", "tv", "accounts", "direct", "about"
    ]
    private static let reservedXSegments: Set<String> = [
        "i", "home", "explore", "search", "intent", "hashtag", "share", "settings", "messages", "compose"
    ]
    private static let reservedLynkSegments: Set<String> = [
        "login", "register", "signup", "pricing", "blog", "about", "privacy", "terms", "help", "faq"
    ]
    private static let reservedTokopediaSegments: Set<String> = [
        "about", "affiliate", "blog", "cart", "careers", "categories", "deals", "discovery", "feed",
        "find", "help", "login", "now", "official-store", "order-list", "p", "play", "privacy", "promo",
        "register", "rekomendasi", "s", "search", "terms", "top-up", "wishlist"
    ]
    private static let tokopediaStoreTabs: Set<String> = ["product", "review", "etalase", "info", "feed"]
    private static let tiktokVideoIdRegex = try! NSRegularExpression(pattern: "^[0-9]{8,24}$")
    private static let youtubeVideoIdRegex = try! NSRegularExpression(pattern: "^[A-Za-z0-9_-]{11}$")

    /// Detects the platform from `url` using strict dot-boundary host matching.
    public static func detect(_ url: String?) -> AffiliatePlatform {
        guard let url, let host = UrlSanitizer.extractHost(url) else {
            return .other
        }
        if shopee.defaultDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) }) {
            return .shopee
        }
        if playStore.defaultDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) }) {
            return .playStore
        }
        if youtube.defaultDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) }) {
            return .youtube
        }
        if instagram.defaultDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) }) {
            return .instagram
        }
        if x.defaultDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) }) {
            return .x
        }
        if lynkId.defaultDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) }) {
            return .lynkId
        }
        if isTikTokProfileUrl(url, host: host) {
            return .tiktokAccount
        }
        if isTikTokProductUrl(url, host: host) {
            return .tiktokProduct
        }
        if isTokopediaHost(host) {
            return extractTokopediaStoreSlug(url) != nil ? .tokopediaStore : .tokopedia
        }
        if tiktok.defaultDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) }) {
            return .tiktok
        }
        return .other
    }

    /// Extracts a displayable `@handle` from social/creator URLs when present.
    /// Tokopedia store URLs return the store name without an `@` prefix.
    public static func extractHandle(_ url: String?, platform: AffiliatePlatform? = nil) -> String? {
        guard let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let resolvedPlatform = platform ?? detect(url)
        let segments = extractPathSegments(url)
        guard let first = segments.first else {
            return nil
        }

        switch resolvedPlatform {
        case .youtube, .tiktokAccount, .tiktok:
            return first.hasPrefix("@") && first.count > 1 ? first : nil
        case .instagram:
            let clean = first.hasPrefix("@") ? String(first.dropFirst()) : first
            return !clean.isEmpty && !reservedInstagramSegments.contains(clean.lowercased()) ? "@\(clean)" : nil
        case .x:
            let clean = first.hasPrefix("@") ? String(first.dropFirst()) : first
            return !clean.isEmpty && !reservedXSegments.contains(clean.lowercased()) ? "@\(clean)" : nil
        case .lynkId:
            let clean = first.hasPrefix("@") ? String(first.dropFirst()) : first
            return !clean.isEmpty && !reservedLynkSegments.contains(clean.lowercased()) ? "@\(clean)" : nil
        case .tokopediaStore:
            return extractTokopediaStoreSlug(url)
        default:
            return nil
        }
    }

    /// Extracts an 11-character YouTube video ID from standard watch, shorts, embed, live, or youtu.be URLs.
    public static func extractYouTubeVideoId(_ url: String?) -> String? {
        guard let url else { return nil }
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              let host = components.host?.lowercased() else {
            return nil
        }
        let segments = extractPathSegments(trimmed)
        let candidate: String?
        if UrlSanitizer.matchesDomain(host: host, domain: "youtu.be") {
            candidate = segments.first
        } else if UrlSanitizer.matchesDomain(host: host, domain: "youtube.com") {
            let first = segments.first?.lowercased()
            switch first {
            case "watch":
                candidate = queryValue(in: components, key: "v")
            case "shorts", "embed", "live":
                candidate = segments.count > 1 ? segments[1] : nil
            default:
                candidate = queryValue(in: components, key: "v")
            }
        } else {
            candidate = nil
        }
        guard let value = candidate, matches(youtubeVideoIdRegex, value) else {
            return nil
        }
        return value
    }

    /// Extracts the video ID from full `tiktok.com/@user/video/{id}` URLs.
    /// Short links such as `vt.tiktok.com` do not contain the ID and return nil.
    internal static func extractTikTokVideoId(_ url: String?) -> String? {
        guard let url, let host = UrlSanitizer.extractHost(url) else { return nil }
        guard UrlSanitizer.matchesDomain(host: host, domain: "tiktok.com") else { return nil }
        let segments = extractPathSegments(url)
        guard segments.count >= 3, segments[0].hasPrefix("@"), segments[1] == "video" else {
            return nil
        }
        let candidate = segments[2]
        return matches(tiktokVideoIdRegex, candidate) ? candidate : nil
    }

    /// Returns true when `url` points to a YouTube channel/profile rather than a single video.
    public static func isYouTubeChannelUrl(_ url: String?) -> Bool {
        guard let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        if extractYouTubeVideoId(url) != nil {
            return false
        }
        guard let host = UrlSanitizer.extractHost(url),
              UrlSanitizer.matchesDomain(host: host, domain: "youtube.com"),
              let first = extractPathSegments(url).first else {
            return false
        }
        let lower = first.lowercased()
        return first.hasPrefix("@") || lower == "channel" || lower == "c" || lower == "user"
    }

    private static func isTikTokProfileUrl(_ url: String, host: String) -> Bool {
        guard UrlSanitizer.matchesDomain(host: host, domain: "tiktok.com") else { return false }
        if host.hasPrefix("vt.") || host.hasPrefix("vm.") || host.hasPrefix("shop.") {
            return false
        }
        let segments = extractPathSegments(url)
        return segments.count == 1 && segments[0].hasPrefix("@") && segments[0].count > 1
    }

    private static func isTikTokProductUrl(_ url: String, host: String) -> Bool {
        if UrlSanitizer.matchesDomain(host: host, domain: "vt.tokopedia.com") {
            return true
        }
        guard UrlSanitizer.matchesDomain(host: host, domain: "tiktok.com") ||
                UrlSanitizer.matchesDomain(host: host, domain: "shop-id.tokopedia.com") else {
            return false
        }
        let segments = extractPathSegments(url).map { $0.lowercased() }
        if segments.first?.hasPrefix("@") == true {
            return false
        }
        if let pdpIndex = segments.firstIndex(of: "pdp"), pdpIndex <= 1, segments.count > pdpIndex + 1 {
            return true
        }
        if let viewIndex = segments.firstIndex(of: "view"),
           viewIndex <= 1,
           segments.count > viewIndex + 2,
           segments[viewIndex + 1] == "product" {
            return true
        }
        return false
    }

    private static func isTokopediaHost(_ host: String) -> Bool {
        if UrlSanitizer.matchesDomain(host: host, domain: "shop-id.tokopedia.com") ||
            UrlSanitizer.matchesDomain(host: host, domain: "vt.tokopedia.com") {
            return false
        }
        return UrlSanitizer.matchesDomain(host: host, domain: "tokopedia.com") ||
            UrlSanitizer.matchesDomain(host: host, domain: "tokopedia.link")
    }

    private static func extractTokopediaStoreSlug(_ url: String) -> String? {
        guard let host = UrlSanitizer.extractHost(url),
              host == "tokopedia.com" || host == "www.tokopedia.com" || host == "m.tokopedia.com" else {
            return nil
        }
        let segments = extractPathSegments(url)
        guard let slug = segments.first,
              !reservedTokopediaSegments.contains(slug.lowercased()) else {
            return nil
        }
        let isStorePage = segments.count == 1 ||
            (segments.count > 1 && tokopediaStoreTabs.contains(segments[1].lowercased()))
        return isStorePage ? slug : nil
    }

    private static func extractPathSegments(_ url: String) -> [String] {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed) else {
            return []
        }
        return components.path
            .split(separator: "/")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func queryValue(in components: URLComponents, key: String) -> String? {
        components.queryItems?
            .first(where: { $0.name.caseInsensitiveCompare(key) == .orderedSame })?
            .value?
            .nonBlank
    }

    private static func matches(_ regex: NSRegularExpression, _ value: String) -> Bool {
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        return regex.firstMatch(in: value, options: [], range: range) != nil
    }
}
