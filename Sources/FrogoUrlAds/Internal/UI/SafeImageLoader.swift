import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(UIKit) && !os(watchOS)
import UIKit
import ImageIO
#endif

/// Zero-dependency bounded image loader for affiliate product photos and app icons.
/// Enforces `UrlSanitizer` validation on every redirect hop, caps download size to 2 MB,
/// downsamples images to max 1024px, and caches compressed bytes (max 6 MB / 16 entries).
internal enum SafeImageLoader {
    private static let maxImageBytes = 2 * 1024 * 1024
    private static let maxCacheBytes = 6 * 1024 * 1024
    private static let maxCacheEntries = 16
    private static let maxImageDimensionPx: Int = 1024
    private static let maxRedirects = 3
    private static let timeoutSeconds: TimeInterval = 8.0
    private static let redirectCodes: Set<Int> = [301, 302, 303, 307, 308]
    private static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 " +
        "(KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    private static let cacheLock = NSLock()
    private static var cachedBytesTotal = 0
    private static var byteCache: [String: Data] = [:]
    private static var cacheOrder: [String] = []

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        return URLSession(configuration: config, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }()

    /// Warms the compressed-bytes cache without decoding an image.
    static func prefetch(_ rawUrl: String, config: UrlAdsConfig) {
        guard case let .valid(normalizedUrl, _, _) = UrlSanitizer.validate(rawUrl, config: config) else {
            return
        }
        guard getCachedBytes(for: normalizedUrl) == nil else { return }
        guard let downloaded = fetchImageBytes(startUrl: normalizedUrl, config: config) else { return }
        putCachedBytes(downloaded, for: normalizedUrl)
    }

    #if canImport(UIKit) && !os(watchOS)
    static func loadImage(_ rawUrl: String, config: UrlAdsConfig) -> UIImage? {
        guard case let .valid(normalizedUrl, _, _) = UrlSanitizer.validate(rawUrl, config: config) else {
            return nil
        }
        if let cached = getCachedBytes(for: normalizedUrl) {
            return decodeSampledImage(from: cached)
        }
        guard let downloaded = fetchImageBytes(startUrl: normalizedUrl, config: config),
              let image = decodeSampledImage(from: downloaded) else {
            return nil
        }
        putCachedBytes(downloaded, for: normalizedUrl)
        return image
    }

    private static func decodeSampledImage(from data: Data) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return UIImage(data: data)
        }
        let downsampleOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxImageDimensionPx
        ]
        if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions as CFDictionary) {
            return UIImage(cgImage: cgImage)
        }
        return UIImage(data: data)
    }
    #endif

    static func clearCache() {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        byteCache.removeAll()
        cacheOrder.removeAll()
        cachedBytesTotal = 0
    }

    internal static func clearCacheForTesting() {
        clearCache()
    }

    private static func getCachedBytes(for key: String) -> Data? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        guard let data = byteCache[key] else { return nil }
        if let idx = cacheOrder.firstIndex(of: key) {
            cacheOrder.remove(at: idx)
        }
        cacheOrder.append(key)
        return data
    }

    private static func putCachedBytes(_ data: Data, for key: String) {
        guard data.count <= maxImageBytes else { return }
        cacheLock.lock()
        defer { cacheLock.unlock() }

        if let previous = byteCache.updateValue(data, forKey: key) {
            cachedBytesTotal -= previous.count
        }
        cachedBytesTotal += data.count
        if let idx = cacheOrder.firstIndex(of: key) {
            cacheOrder.remove(at: idx)
        }
        cacheOrder.append(key)

        while !cacheOrder.isEmpty && (byteCache.count > maxCacheEntries || cachedBytesTotal > maxCacheBytes) {
            let eldest = cacheOrder.removeFirst()
            if let removed = byteCache.removeValue(forKey: eldest) {
                cachedBytesTotal -= removed.count
            }
        }
    }

    private static func fetchImageBytes(startUrl: String, config: UrlAdsConfig) -> Data? {
        var currentUrl = startUrl
        for hop in 0...maxRedirects {
            guard let url = URL(string: currentUrl) else { return nil }
            var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: timeoutSeconds)
            request.httpMethod = "GET"
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("image/webp,image/png,image/jpeg,image/*;q=0.8", forHTTPHeaderField: "Accept")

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
                UrlAdsLogger.w("Affiliate media load failed: \(UrlSanitizer.redactForLogging(currentUrl))", error: fetchError)
                return nil
            }
            guard let response = httpResponse else { return nil }

            let status = response.statusCode
            if redirectCodes.contains(status) {
                guard hop < maxRedirects,
                      let location = response.value(forHTTPHeaderField: "Location")?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !location.isEmpty,
                      let resolved = URL(string: location, relativeTo: url)?.absoluteURL.absoluteString,
                      case let .valid(nextUrl, _, _) = UrlSanitizer.validate(resolved, config: config) else {
                    return nil
                }
                currentUrl = nextUrl
                continue
            }

            guard (200...299).contains(status) else { return nil }
            if let contentType = response.value(forHTTPHeaderField: "Content-Type"),
               !UrlSanitizer.isImageContentType(contentType) {
                return nil
            }
            if response.expectedContentLength > Int64(maxImageBytes) {
                return nil
            }
            guard let data = responseData, !data.isEmpty, data.count <= maxImageBytes else {
                return nil
            }
            return data
        }
        return nil
    }
}
