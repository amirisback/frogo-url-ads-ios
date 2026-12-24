import Foundation

internal enum UrlValidationResult: Equatable {
    case valid(normalizedUrl: String, scheme: String, host: String)
    case invalid(reason: String)
}

/// Strict URL validator and domain policy enforcer applied at source ingestion,
/// every HTTP/WKWebView redirect hop, and every external browser launch.
internal enum UrlSanitizer {
    static let maxUrlLength: Int = 2048
    static let maxRedirectHops: Int = 5

    private static let imageExtensions: Set<String> = [
        ".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".avif"
    ]

    private static let directVideoExtensions: Set<String> = [
        ".mp4", ".webm", ".m3u8"
    ]

    private static let blockedDownloadExtensions: Set<String> = [
        ".apk", ".xapk", ".apks", ".aab", ".dex", ".jar",
        ".zip", ".exe", ".msi", ".dmg", ".sh", ".bat",
        ".ipa", ".mobileconfig"
    ]

    private static let apkMimeType = "application/vnd.android.package-archive"
    private static let iosProfileMimeType = "application/x-apple-aspen-config"

    static func validate(_ rawUrl: String?, config: UrlAdsConfig) -> UrlValidationResult {
        validateInternal(
            rawUrl: rawUrl,
            allowHttp: config.allowHttp,
            allowedDomains: config.allowedDomains,
            blockedDomains: config.blockedDomains,
            alreadyNormalized: true
        )
    }

    static func validate(
        _ rawUrl: String?,
        allowHttp: Bool = false,
        allowedDomains: Set<String> = [],
        blockedDomains: Set<String> = []
    ) -> UrlValidationResult {
        validateInternal(
            rawUrl: rawUrl,
            allowHttp: allowHttp,
            allowedDomains: allowedDomains,
            blockedDomains: blockedDomains,
            alreadyNormalized: false
        )
    }

    private static func validateInternal(
        rawUrl: String?,
        allowHttp: Bool,
        allowedDomains: Set<String>,
        blockedDomains: Set<String>,
        alreadyNormalized: Bool
    ) -> UrlValidationResult {
        guard let rawUrl else {
            return .invalid(reason: "URL is null")
        }

        // Reject ASCII control characters anywhere in the raw input (including \0, \r, \n, \t)
        if rawUrl.unicodeScalars.contains(where: { $0.value <= 0x1F || $0.value == 0x7F }) {
            return .invalid(reason: "URL contains prohibited control characters")
        }

        let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return .invalid(reason: "URL is blank")
        }

        if trimmed.count > maxUrlLength {
            return .invalid(reason: "URL exceeds maximum length of \(maxUrlLength) characters")
        }

        if trimmed.hasPrefix("//") {
            return .invalid(reason: "Protocol-relative URLs are not allowed")
        }

        if trimmed.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) }) {
            return .invalid(reason: "URL contains unencoded whitespace")
        }

        guard let components = URLComponents(string: trimmed) else {
            return .invalid(reason: "Malformed URL")
        }

        guard let rawScheme = components.scheme?.lowercased(), !rawScheme.isEmpty else {
            return .invalid(reason: "Missing URL scheme")
        }

        let isAllowedScheme = rawScheme == "https" || (allowHttp && rawScheme == "http")
        if !isAllowedScheme {
            return .invalid(reason: "Disallowed URL scheme: \(rawScheme)")
        }

        // Reject userinfo credentials (`https://trusted.com@evil.com`)
        if components.user != nil || components.password != nil || hasRawAuthorityAtSign(trimmed) {
            return .invalid(reason: "URL userinfo credentials are not allowed")
        }

        guard let rawHost = components.host, !rawHost.isEmpty else {
            return .invalid(reason: "URL host is missing")
        }

        var host = rawHost.lowercased()
        while host.hasSuffix(".") { host.removeLast() }
        if host.isEmpty {
            return .invalid(reason: "URL host is empty after normalization")
        }

        if let port = components.port, port < 1 || port > 65535 {
            return .invalid(reason: "URL port is out of range")
        }

        let normalizedBlocked = alreadyNormalized ? blockedDomains : UrlAdsConfig.normalizeDomains(blockedDomains)
        if normalizedBlocked.contains(where: { matchesDomain(host: host, domain: $0) }) {
            return .invalid(reason: "Host '\(host)' is blocked by blockedDomains policy")
        }

        let normalizedAllowed = alreadyNormalized ? allowedDomains : UrlAdsConfig.normalizeDomains(allowedDomains)
        if !normalizedAllowed.isEmpty && !normalizedAllowed.contains(where: { matchesDomain(host: host, domain: $0) }) {
            return .invalid(reason: "Host '\(host)' is not permitted by allowedDomains policy")
        }

        let schemeLength = trimmed.distance(from: trimmed.startIndex, to: trimmed.index(trimmed.startIndex, offsetBy: rawScheme.count))
        let restIndex = trimmed.index(trimmed.startIndex, offsetBy: schemeLength)
        let normalizedUrl = rawScheme + String(trimmed[restIndex...])
        return .valid(normalizedUrl: normalizedUrl, scheme: rawScheme, host: host)
    }

    private static func hasRawAuthorityAtSign(_ urlString: String) -> Bool {
        guard let schemeEnd = urlString.range(of: "://")?.upperBound else {
            return false
        }
        let remainder = urlString[schemeEnd...]
        let authorityEnd = remainder.firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" }) ?? remainder.endIndex
        return remainder[..<authorityEnd].contains("@")
    }

    /// Exact host or strict dot-boundary subdomain match.
    /// Example: `example.com` matches `example.com` and `ads.example.com`,
    /// but does NOT match `evil-example.com` or `notexample.com`.
    static func matchesDomain(host: String, domain: String) -> Bool {
        var normalizedHost = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while normalizedHost.hasSuffix(".") { normalizedHost.removeLast() }

        var normalizedDomain = domain.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalizedDomain.hasPrefix("*.") {
            normalizedDomain = String(normalizedDomain.dropFirst(2))
        }
        while normalizedDomain.hasPrefix(".") { normalizedDomain.removeFirst() }
        while normalizedDomain.hasSuffix(".") { normalizedDomain.removeLast() }

        guard !normalizedHost.isEmpty, !normalizedDomain.isEmpty else {
            return false
        }
        return normalizedHost == normalizedDomain || normalizedHost.hasSuffix(".\(normalizedDomain)")
    }

    /// Sanitizes a `UrlAdItem` against `config`. Returns `nil` if `item.url` is invalid.
    /// Any invalid nested URL (`clickUrl`, `imageUrl`, `videoUrl`, `productPageUrl`, `galleryUrls`) is stripped.
    static func sanitizeItem(_ item: UrlAdItem, config: UrlAdsConfig) -> UrlAdItem? {
        guard case let .valid(normalizedMainUrl, _, _) = validate(item.url, config: config) else {
            return nil
        }

        let safeClickUrl: String? = item.clickUrl.flatMap { rawClick in
            if case let .valid(normalized, _, _) = validate(rawClick, config: config) {
                return normalized
            }
            return nil
        }

        let safeAffiliate: AffiliateMetadata? = item.affiliate.map { meta in
            let safeImage: String? = meta.imageUrl.flatMap { rawImg in
                if case let .valid(normalized, _, _) = validate(rawImg, config: config) {
                    return normalized
                }
                return nil
            }
            let safeVideo: String? = meta.videoUrl.flatMap { rawVid in
                if case let .valid(normalized, _, _) = validate(rawVid, config: config) {
                    return normalized
                }
                return nil
            }
            let safeProductPage: String? = meta.productPageUrl.flatMap { rawPage in
                if case let .valid(normalized, _, _) = validate(rawPage, config: config) {
                    return normalized
                }
                return nil
            }
            let safeGallery: [String] = meta.galleryUrls.compactMap { rawMedia in
                if case let .valid(normalized, _, _) = validate(rawMedia, config: config) {
                    return normalized
                }
                return nil
            }
            return meta.copy(
                imageUrl: .some(safeImage),
                videoUrl: .some(safeVideo),
                productPageUrl: .some(safeProductPage),
                galleryUrls: safeGallery
            )
        }

        return item.copy(
            url: normalizedMainUrl,
            clickUrl: .some(safeClickUrl),
            affiliate: .some(safeAffiliate)
        )
    }

    static func sanitizeItems(_ items: [UrlAdItem], config: UrlAdsConfig) -> [UrlAdItem] {
        items.compactMap { sanitizeItem($0, config: config) }
    }

    static func isLikelyImageUrl(_ url: String) -> Bool {
        guard let components = URLComponents(string: url) else {
            return false
        }
        let path = components.path.lowercased()
        return imageExtensions.contains(where: { path.hasSuffix($0) })
    }

    static func isLikelyDirectVideoUrl(_ url: String) -> Bool {
        guard let components = URLComponents(string: url) else {
            return false
        }
        let path = components.path.lowercased()
        return directVideoExtensions.contains(where: { path.hasSuffix($0) })
    }

    static func isImageContentType(_ contentType: String?) -> Bool {
        guard let contentType else { return false }
        let mediaType = contentType
            .split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
            .first
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() } ?? ""
        return mediaType.hasPrefix("image/")
    }

    static func isBlockedDownload(url: String, mimeType: String?) -> Bool {
        if let mimeType {
            let normalizedMime = mimeType
                .split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
                .first
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() } ?? ""
            if normalizedMime == apkMimeType || normalizedMime == iosProfileMimeType {
                return true
            }
        }
        guard let components = URLComponents(string: url) else {
            return true
        }
        let path = components.path.lowercased()
        return blockedDownloadExtensions.contains(where: { path.hasSuffix($0) })
    }

    static func extractHost(_ url: String) -> String? {
        guard let host = URLComponents(string: url)?.host?.lowercased(), !host.isEmpty else {
            return nil
        }
        return host
    }

    /// Redacts query parameters and fragments before writing any URL to debug logs.
    static func redactForLogging(_ url: String) -> String {
        guard let components = URLComponents(string: url) else {
            return "<malformed-url>"
        }
        let scheme = components.scheme ?? "unknown"
        let host = components.host ?? "invalid-host"
        let path = components.path
        return "\(scheme)://\(host)\(path)"
    }
}
