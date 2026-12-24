import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

internal struct OpenGraphMetadata: Equatable, Sendable {
    let title: String?
    let description: String?
    let imageUrl: String?
    let videoUrl: String?
    let screenshotUrls: [String]

    init(
        title: String? = nil,
        description: String? = nil,
        imageUrl: String? = nil,
        videoUrl: String? = nil,
        screenshotUrls: [String] = []
    ) {
        self.title = title
        self.description = description
        self.imageUrl = imageUrl
        self.videoUrl = videoUrl
        self.screenshotUrls = screenshotUrls
    }

    var hasMedia: Bool {
        imageUrl?.nonBlank != nil || videoUrl?.nonBlank != nil || !screenshotUrls.isEmpty
    }
}

/// Lightweight zero-dependency Open Graph / Twitter Card metadata fetcher.
///
/// - Reads bounded `<head>` slices (up to 2 MB, stopping at `</head>`).
/// - On Google Play Store listings, reads 96 KB past `</head>` to extract up to 6 HD app screenshots.
/// - Never reads YouTube, Tokopedia, or TikTok pages, because their terms prohibit automated access.
internal final class OpenGraphMetadataFetcher {
    private static let maxHtmlBytes = 2 * 1024 * 1024
    private static let postHeadExtraBytes = 96 * 1024
    private static let maxScreenshots = 6
    private static let maxRedirects = 3
    private static let timeoutSeconds: TimeInterval = 8.0
    private static let maxCacheEntries = 64
    private static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 " +
        "(KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    /// Sites whose terms prohibit automated access. Their ads use media supplied by the developer.
    private static let noFetchDomains: [String] = [
        "youtube.com", "youtu.be", "youtube-nocookie.com",
        "tokopedia.com", "tokopedia.link", "tiktok.com"
    ]

    private static let redirectCodes: Set<Int> = [301, 302, 303, 307, 308]
    private static let headCloseBytes = Array("</head>".utf8)

    private static let metaTagRegex = try! NSRegularExpression(pattern: "<meta\\b[^>]*>", options: [.caseInsensitive])
    private static let imgTagRegex = try! NSRegularExpression(pattern: "<img\\b[^>]*>", options: [.caseInsensitive])
    private static let attrRegex = try! NSRegularExpression(
        pattern: #"([a-zA-Z_:][a-zA-Z0-9_:\-]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))"#
    )

    private static let genericPlaceholderPatterns: [String] = [
        "deo.shopeemobile.com/shopee/shopee-mobilemall-live-sg/homepagefe/"
    ]

    private static let playStoreTitleSuffixes: [String] = [
        " - Apps on Google Play",
        " - Aplikasi di Google Play"
    ]

    private static let cacheLock = NSLock()
    private static var cache: [String: OpenGraphMetadata] = [:]
    private static var cacheOrder: [String] = []

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        return URLSession(configuration: config, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }()

    static func fetchBest(candidateUrls: [String], config: UrlAdsConfig) -> OpenGraphMetadata? {
        var bestFallback: OpenGraphMetadata?
        var visited = Set<String>()
        for raw in candidateUrls {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, visited.insert(trimmed).inserted else { continue }
            guard let result = fetch(rawUrl: trimmed, config: config) else { continue }
            if result.hasMedia { return result }
            if bestFallback == nil { bestFallback = result }
        }
        return bestFallback
    }

    static func fetch(rawUrl: String, config: UrlAdsConfig) -> OpenGraphMetadata? {
        guard case let .valid(normalizedUrl, _, _) = UrlSanitizer.validate(rawUrl, config: config) else {
            return nil
        }
        guard !isFetchProhibited(normalizedUrl) else { return nil }

        let cacheKey = buildPolicyCacheKey(normalizedUrl: normalizedUrl, config: config)
        cacheLock.lock()
        if let cached = cache[cacheKey] {
            if let idx = cacheOrder.firstIndex(of: cacheKey) {
                cacheOrder.remove(at: idx)
            }
            cacheOrder.append(cacheKey)
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        guard let html = fetchHtmlSlice(startUrl: normalizedUrl, config: config) else {
            return nil
        }
        let parsed = parseHeadHtml(html: html, baseUrl: normalizedUrl, config: config)

        cacheLock.lock()
        cache[cacheKey] = parsed
        if let idx = cacheOrder.firstIndex(of: cacheKey) {
            cacheOrder.remove(at: idx)
        }
        cacheOrder.append(cacheKey)
        while cacheOrder.count > maxCacheEntries {
            let eldest = cacheOrder.removeFirst()
            cache.removeValue(forKey: eldest)
        }
        cacheLock.unlock()
        return parsed
    }

    internal static func buildPolicyCacheKey(normalizedUrl: String, config: UrlAdsConfig) -> String {
        let allowed = config.allowedDomains.sorted().joined(separator: ",")
        let blocked = config.blockedDomains.sorted().joined(separator: ",")
        return "\(config.allowHttp)|\(allowed)|\(blocked)|\(normalizedUrl)"
    }

    static func clearCache() {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        cache.removeAll()
        cacheOrder.removeAll()
    }

    internal static func clearCacheForTesting() {
        clearCache()
    }

    private static func fetchHtmlSlice(startUrl: String, config: UrlAdsConfig) -> String? {
        var currentUrl = startUrl
        for hop in 0...maxRedirects {
            guard let url = URL(string: currentUrl) else { return nil }
            var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: timeoutSeconds)
            request.httpMethod = "GET"
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("text/html,application/xhtml+xml;q=0.9", forHTTPHeaderField: "Accept")
            request.setValue("id-ID,id;q=0.9,en-US;q=0.8,en;q=0.7", forHTTPHeaderField: "Accept-Language")

            let semaphore = DispatchSemaphore(value: 0)
            var responseData: Data?
            var httpResponse: HTTPURLResponse?
            var fetchError: Error?

            let task = session.dataTask(with: request) { data, response, error in
                responseData = data
                httpResponse = response as? HTTPURLResponse
                fetchError = error
                semaphore.signal()
            }
            task.resume()

            if semaphore.wait(timeout: .now() + timeoutSeconds + 0.5) == .timedOut {
                task.cancel()
                return nil
            }
            if let fetchError {
                UrlAdsLogger.w("OpenGraph fetch failed: \(UrlSanitizer.redactForLogging(currentUrl))", error: fetchError)
                return nil
            }
            guard let response = httpResponse else { return nil }

            let status = response.statusCode
            if redirectCodes.contains(status) {
                guard hop < maxRedirects,
                      let location = response.value(forHTTPHeaderField: "Location")?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !location.isEmpty,
                      let resolved = URL(string: location, relativeTo: url)?.absoluteURL.absoluteString,
                      case let .valid(nextUrl, _, _) = UrlSanitizer.validate(resolved, config: config),
                      !isFetchProhibited(nextUrl) else {
                    return nil
                }
                currentUrl = nextUrl
                continue
            }

            guard (200...299).contains(status) else { return nil }
            let contentType = response.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
            if !contentType.isEmpty && !contentType.contains("html") { return nil }
            guard let data = responseData, !data.isEmpty else { return nil }

            let extraAfterHead = isPlayStoreUrl(currentUrl) ? postHeadExtraBytes : 0
            return readHeadBounded(data: data, maxBytes: maxHtmlBytes, extraBytesAfterHead: extraAfterHead)
        }
        return nil
    }

    internal static func readHeadBounded(
        data: Data,
        maxBytes: Int,
        extraBytesAfterHead: Int = 0
    ) -> String {
        var result = Data()
        result.reserveCapacity(min(maxBytes, 64 * 1024))

        let target = headCloseBytes
        var matchIndex = 0
        var foundHeadEnd = false
        var remainingAfterHead = max(0, extraBytesAfterHead)
        var consumed = 0

        data.withUnsafeBytes { rawBuffer in
            let count = min(rawBuffer.count, maxBytes)
            for i in 0..<count {
                let byte = rawBuffer[i]
                if foundHeadEnd {
                    if remainingAfterHead <= 0 { break }
                    remainingAfterHead -= 1
                    consumed = i + 1
                    continue
                }
                let lower = (byte >= 65 && byte <= 90) ? (byte + 32) : byte
                if lower == target[matchIndex] {
                    matchIndex += 1
                    if matchIndex == target.count {
                        foundHeadEnd = true
                        consumed = i + 1
                        if extraBytesAfterHead <= 0 {
                            break
                        }
                    }
                } else {
                    matchIndex = (lower == target[0]) ? 1 : 0
                }
                consumed = i + 1
            }
        }

        let sliceEnd = min(consumed, min(data.count, maxBytes))
        let sliced = data.prefix(sliceEnd)
        return String(data: sliced, encoding: .utf8) ?? String(decoding: sliced, as: UTF8.self)
    }

    internal static func parseHeadHtml(
        html: String,
        baseUrl: String,
        config: UrlAdsConfig
    ) -> OpenGraphMetadata {
        let metaSearchSection: String
        let bodySlice: String
        if let headEndRange = html.range(of: "</head>", options: .caseInsensitive) {
            metaSearchSection = String(html[..<headEndRange.upperBound])
            bodySlice = String(html[headEndRange.upperBound...])
        } else {
            metaSearchSection = html
            bodySlice = ""
        }

        var tags: [String: String] = [:]
        let metaNsRange = NSRange(metaSearchSection.startIndex..<metaSearchSection.endIndex, in: metaSearchSection)
        for match in metaTagRegex.matches(in: metaSearchSection, options: [], range: metaNsRange) {
            guard let range = Range(match.range, in: metaSearchSection) else { continue }
            let attrs = extractAttributes(from: String(metaSearchSection[range]))
            guard let metaKey = (attrs["property"] ?? attrs["name"] ?? attrs["itemprop"])?.lowercased(),
                  let content = attrs["content"]?.nonBlank else {
                continue
            }
            if tags[metaKey] == nil {
                tags[metaKey] = content
            }
        }

        let rawTitle = tags["og:title"] ?? tags["twitter:title"]
        let cleanTitle = rawTitle.map { cleanPlatformTitle($0, baseUrl: baseUrl) }
        let description = (tags["og:description"] ?? tags["twitter:description"] ?? tags["description"])?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonBlank

        let rawImage = tags["og:image:secure_url"] ?? tags["og:image"] ?? tags["twitter:image"] ?? tags["image"]
        let rawVideo = tags["og:video:secure_url"] ?? tags["og:video:url"] ?? tags["og:video"]

        let safeImage = rawImage
            .flatMap { resolveSafeUrl(baseUrl: baseUrl, candidate: $0, config: config) }
            .flatMap { isGenericPlaceholderImage($0) ? nil : $0 }

        let safeVideo = rawVideo
            .flatMap { resolveSafeUrl(baseUrl: baseUrl, candidate: $0, config: config) }
            .flatMap { UrlSanitizer.isLikelyDirectVideoUrl($0) ? $0 : nil }

        let screenshots: [String]
        if isPlayStoreUrl(baseUrl) && !bodySlice.isEmpty {
            screenshots = parsePlayStoreScreenshots(bodyHtml: bodySlice, baseUrl: baseUrl, iconUrl: safeImage, config: config)
        } else {
            screenshots = []
        }

        return OpenGraphMetadata(
            title: cleanTitle,
            description: description,
            imageUrl: safeImage,
            videoUrl: safeVideo,
            screenshotUrls: screenshots
        )
    }

    private static func parsePlayStoreScreenshots(
        bodyHtml: String,
        baseUrl: String,
        iconUrl: String?,
        config: UrlAdsConfig
    ) -> [String] {
        let iconAssetBase = iconUrl?.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init)
        var seenAssets = Set<String>()
        var results: [String] = []

        let bodyNsRange = NSRange(bodyHtml.startIndex..<bodyHtml.endIndex, in: bodyHtml)
        for match in imgTagRegex.matches(in: bodyHtml, options: [], range: bodyNsRange) {
            guard let range = Range(match.range, in: bodyHtml) else { continue }
            let attrs = extractAttributes(from: String(bodyHtml[range]))
            let alt = (attrs["alt"] ?? "").lowercased()
            let itemProp = (attrs["itemprop"] ?? "").lowercased()
            guard alt.contains("screenshot") || itemProp == "image" else { continue }

            guard let candidate = pickBestSrcsetUrl(attrs["srcset"]) ?? attrs["src"],
                  let safeUrl = resolveSafeUrl(baseUrl: baseUrl, candidate: candidate, config: config),
                  let host = UrlSanitizer.extractHost(safeUrl),
                  UrlSanitizer.matchesDomain(host: host, domain: "play-lh.googleusercontent.com") else {
                continue
            }
            let assetBase = String(safeUrl.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
            if let iconAssetBase, assetBase == iconAssetBase { continue }
            if seenAssets.insert(assetBase).inserted {
                results.append(safeUrl)
                if results.count >= maxScreenshots { break }
            }
        }
        return results
    }

    private static func pickBestSrcsetUrl(_ srcset: String?) -> String? {
        guard let srcset = srcset?.nonBlank else { return nil }
        var bestUrl: String?
        var bestWeight: Double = -1
        for entry in srcset.split(separator: ",") {
            let parts = entry.trimmingCharacters(in: .whitespacesAndNewlines)
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
            guard let url = parts.first, !url.isEmpty else { continue }
            let descriptor = (parts.count > 1 ? parts[1] : "").lowercased()
            let weight: Double
            if descriptor.hasSuffix("x"), let val = Double(descriptor.dropLast()) {
                weight = val
            } else if descriptor.hasSuffix("w"), let val = Double(descriptor.dropLast()) {
                weight = val / 500.0
            } else {
                weight = 1.0
            }
            if weight > bestWeight {
                bestWeight = weight
                bestUrl = url
            }
        }
        return bestUrl
    }

    private static func extractAttributes(from tagHtml: String) -> [String: String] {
        var attrs: [String: String] = [:]
        let nsRange = NSRange(tagHtml.startIndex..<tagHtml.endIndex, in: tagHtml)
        for match in attrRegex.matches(in: tagHtml, options: [], range: nsRange) {
            guard let keyRange = Range(match.range(at: 1), in: tagHtml) else { continue }
            let key = tagHtml[keyRange].lowercased()
            let rawValue: String
            if let r2 = Range(match.range(at: 2), in: tagHtml), !r2.isEmpty {
                rawValue = String(tagHtml[r2])
            } else if let r3 = Range(match.range(at: 3), in: tagHtml), !r3.isEmpty {
                rawValue = String(tagHtml[r3])
            } else if let r4 = Range(match.range(at: 4), in: tagHtml), !r4.isEmpty {
                rawValue = String(tagHtml[r4])
            } else {
                rawValue = ""
            }
            attrs[key] = decodeHtmlEntities(rawValue).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return attrs
    }

    internal static func isFetchProhibited(_ url: String) -> Bool {
        guard let host = UrlSanitizer.extractHost(url) else { return false }
        return noFetchDomains.contains(where: { UrlSanitizer.matchesDomain(host: host, domain: $0) })
    }

    private static func isPlayStoreUrl(_ url: String) -> Bool {
        guard let host = UrlSanitizer.extractHost(url) else { return false }
        return UrlSanitizer.matchesDomain(host: host, domain: "play.google.com")
    }

    private static func cleanPlatformTitle(_ title: String, baseUrl: String) -> String {
        if isPlayStoreUrl(baseUrl) {
            for suffix in playStoreTitleSuffixes {
                if title.lowercased().hasSuffix(suffix.lowercased()), title.count > suffix.count {
                    return String(title.dropLast(suffix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isGenericPlaceholderImage(_ url: String) -> Bool {
        let lower = url.lowercased()
        return genericPlaceholderPatterns.contains(where: { lower.contains($0) })
    }

    private static func resolveSafeUrl(baseUrl: String, candidate: String, config: UrlAdsConfig) -> String? {
        guard let base = URL(string: baseUrl),
              let resolved = URL(string: candidate.trimmingCharacters(in: .whitespacesAndNewlines), relativeTo: base)?
                .absoluteURL.absoluteString else {
            return nil
        }
        guard case let .valid(normalizedUrl, _, _) = UrlSanitizer.validate(resolved, config: config) else {
            return nil
        }
        return normalizedUrl
    }

    private static func decodeHtmlEntities(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
    }
}
