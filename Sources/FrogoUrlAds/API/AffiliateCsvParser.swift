import Foundation

/// Zero-dependency RFC-4180 CSV parser converting Shopee Affiliate and TikTok Shop Affiliate
/// product exports into `UrlAdItem` entries configured for native `.affiliateCard` display
/// and external browser/app launching.
///
/// Commission columns (`Komisi`, `Komisi hingga`, `Commission`) are intentionally ignored so
/// private publisher earnings are never included in end-user ad metadata.
public enum AffiliateCsvParser {
    private static let productIdHeaders: Set<String> = ["id produk", "product id", "item id", "id"]
    private static let productNameHeaders: Set<String> = ["nama produk", "product name", "title", "nama", "name"]
    private static let priceHeaders: Set<String> = ["harga", "price"]
    private static let soldHeaders: Set<String> = ["penjualan", "sold", "sales", "terjual"]
    private static let shopHeaders: Set<String> = ["nama toko", "shop name", "store name", "store", "shop", "toko", "seller"]
    private static let affiliateLinkHeaders: Set<String> = [
        "link komisi ekstra", "extra commission link", "affiliate link",
        "link affiliate", "short link", "shortlink", "tracking link"
    ]
    private static let productLinkHeaders: Set<String> = ["link produk", "product link", "url", "link"]
    private static let imageUrlHeaders: Set<String> = [
        "image url", "gambar", "foto", "thumbnail", "image", "cover", "avatar", "avatar url", "foto profil"
    ]
    private static let galleryUrlHeaders: Set<String> = [
        "gallery urls", "gallery", "post images", "posts", "media urls", "foto post"
    ]
    private static let videoUrlHeaders: Set<String> = ["video url", "video", "url video", "link video"]
    private static let platformHeaders: Set<String> = ["platform", "marketplace"]

    private static let igTokenRegex = try! NSRegularExpression(pattern: "\\big\\b", options: [.caseInsensitive])

    /// Parses raw CSV text into `[UrlAdItem]`. Rows missing a destination URL are skipped silently.
    public static func parse(_ csv: String, defaultPlatform: AffiliatePlatform? = nil) -> [UrlAdItem] {
        let cleaned = csv.hasPrefix("\u{FEFF}") ? String(csv.dropFirst()) : csv
        let rows = parseRfc4180Rows(cleaned)
        guard rows.count >= 2 else { return [] }

        let headerRow = rows[0].map(normalizeHeader)
        let columns = ColumnMap.from(headers: headerRow)
        guard columns.affiliateLink >= 0 || columns.productLink >= 0 else { return [] }

        var items: [UrlAdItem] = []
        items.reserveCapacity(rows.count - 1)

        for rowIndex in 1..<rows.count {
            let row = rows[rowIndex]
            if row.allSatisfy({ $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                continue
            }

            let affiliateUrl = normalizedCell(row, at: columns.affiliateLink)
            let productUrl = normalizedCell(row, at: columns.productLink)
            guard let chosenUrl = affiliateUrl ?? productUrl else { continue }

            let explicitPlatform = normalizedCell(row, at: columns.platform).flatMap(parsePlatform)
            let rawDetected = AffiliatePlatform.detect(chosenUrl)
            // A TikTok product URL supplied in an affiliate-link column is treated as an affiliate link
            let detectedPlatform: AffiliatePlatform = (affiliateUrl != nil && rawDetected == .tiktokProduct)
                ? .tiktok
                : rawDetected

            let platform: AffiliatePlatform
            if let explicitPlatform {
                platform = explicitPlatform
            } else if detectedPlatform != .other {
                platform = detectedPlatform
            } else if let defaultPlatform {
                platform = defaultPlatform
            } else {
                platform = .other
            }

            let productId = normalizedCell(row, at: columns.productId)
            let title = normalizedCell(row, at: columns.productName)
            let price = normalizedCell(row, at: columns.price)
            let soldCount = normalizedCell(row, at: columns.sold)
            let shopName = normalizedCell(row, at: columns.shop)
            let imageUrl = normalizedCell(row, at: columns.imageUrl)
            let videoUrl = normalizedCell(row, at: columns.videoUrl)
            let galleryUrls: [String] = normalizedCell(row, at: columns.galleryUrls)?
                .split(whereSeparator: { $0 == "|" || $0 == ";" })
                .compactMap { part in
                    let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
                    return trimmed.isEmpty ? nil : trimmed
                } ?? []

            let stableId: String
            if let productId {
                stableId = "\(platform.rawValue.lowercased())_\(productId)"
            } else {
                stableId = UrlAdItem.generateStableId(for: chosenUrl)
            }

            items.append(
                UrlAdItem(
                    url: chosenUrl,
                    id: stableId,
                    title: title,
                    ctaText: platform.defaultCtaText,
                    clickUrl: chosenUrl,
                    contentType: .affiliateCard,
                    clickBehavior: .externalBrowser,
                    affiliate: AffiliateMetadata(
                        platform: platform,
                        productId: productId,
                        price: price,
                        soldCount: soldCount,
                        shopName: shopName,
                        imageUrl: imageUrl,
                        videoUrl: videoUrl,
                        productPageUrl: productUrl != chosenUrl ? productUrl : nil,
                        galleryUrls: galleryUrls
                    )
                )
            )
        }
        return items
    }

    /// Reads UTF-8 CSV content from `data` and parses it into `[UrlAdItem]`.
    public static func parse(data: Data, defaultPlatform: AffiliatePlatform? = nil) -> [UrlAdItem] {
        guard let text = String(data: data, encoding: .utf8) else { return [] }
        return parse(text, defaultPlatform: defaultPlatform)
    }

    private static func parsePlatform(_ raw: String) -> AffiliatePlatform? {
        let value = raw.lowercased()
        if value.contains("shopee") { return .shopee }
        if value.contains("akun tiktok") || value.contains("tiktok account") || value.contains("tiktok profile") {
            return .tiktokAccount
        }
        if value.contains("produk tiktok") || value.contains("tiktok product") {
            return .tiktokProduct
        }
        if value.contains("tiktok") { return .tiktok }
        if value.contains("toko tokopedia") || value.contains("tokopedia store") || value.contains("tokopedia shop") {
            return .tokopediaStore
        }
        if value.contains("tokopedia") { return .tokopedia }
        if value.contains("play store") || value.contains("playstore") || value.contains("google play") {
            return .playStore
        }
        if value.contains("youtube") || value.contains("youtu.be") { return .youtube }
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        if value.contains("instagram") || igTokenRegex.firstMatch(in: value, options: [], range: range) != nil {
            return .instagram
        }
        if value == "x" || value.contains("akun x") || value.contains("twitter") { return .x }
        if value.contains("lynk") { return .lynkId }
        return nil
    }

    private static func normalizeHeader(_ raw: String) -> String {
        collapseWhitespace(raw.replacingOccurrences(of: "\u{00A0}", with: " ")).lowercased()
    }

    private static func normalizedCell(_ row: [String], at index: Int) -> String? {
        guard index >= 0, index < row.count else { return nil }
        let cleaned = collapseWhitespace(row[index].replacingOccurrences(of: "\u{00A0}", with: " "))
        return cleaned.isEmpty ? nil : cleaned
    }

    private static func collapseWhitespace(_ value: String) -> String {
        value.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private struct ColumnMap {
        let productId: Int
        let productName: Int
        let price: Int
        let sold: Int
        let shop: Int
        let affiliateLink: Int
        let productLink: Int
        let imageUrl: Int
        let videoUrl: Int
        let galleryUrls: Int
        let platform: Int

        static func from(headers: [String]) -> ColumnMap {
            ColumnMap(
                productId: headers.firstIndex(where: { AffiliateCsvParser.productIdHeaders.contains($0) }) ?? -1,
                productName: headers.firstIndex(where: { AffiliateCsvParser.productNameHeaders.contains($0) }) ?? -1,
                price: headers.firstIndex(where: { AffiliateCsvParser.priceHeaders.contains($0) }) ?? -1,
                sold: headers.firstIndex(where: { AffiliateCsvParser.soldHeaders.contains($0) }) ?? -1,
                shop: headers.firstIndex(where: { AffiliateCsvParser.shopHeaders.contains($0) }) ?? -1,
                affiliateLink: headers.firstIndex(where: { AffiliateCsvParser.affiliateLinkHeaders.contains($0) }) ?? -1,
                productLink: headers.firstIndex(where: { AffiliateCsvParser.productLinkHeaders.contains($0) }) ?? -1,
                imageUrl: headers.firstIndex(where: { AffiliateCsvParser.imageUrlHeaders.contains($0) }) ?? -1,
                videoUrl: headers.firstIndex(where: { AffiliateCsvParser.videoUrlHeaders.contains($0) }) ?? -1,
                galleryUrls: headers.firstIndex(where: { AffiliateCsvParser.galleryUrlHeaders.contains($0) }) ?? -1,
                platform: headers.firstIndex(where: { AffiliateCsvParser.platformHeaders.contains($0) }) ?? -1
            )
        }
    }

    internal static func parseRfc4180Rows(_ input: String) -> [[String]] {
        let chars = Array(input)
        var rows: [[String]] = []
        var currentRow: [String] = []
        var field = ""
        var inQuotes = false
        var i = 0
        let count = chars.count

        while i < count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < count && chars[i + 1] == "\"" {
                        field.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else {
                switch ch {
                case "\"":
                    if field.isEmpty {
                        inQuotes = true
                    } else {
                        field.append("\"")
                    }
                case ",":
                    currentRow.append(field)
                    field = ""
                case "\r":
                    currentRow.append(field)
                    field = ""
                    rows.append(currentRow)
                    currentRow = []
                    if i + 1 < count && chars[i + 1] == "\n" {
                        i += 1
                    }
                case "\n":
                    currentRow.append(field)
                    field = ""
                    rows.append(currentRow)
                    currentRow = []
                default:
                    field.append(ch)
                }
            }
            i += 1
        }

        if !field.isEmpty || !currentRow.isEmpty {
            currentRow.append(field)
            rows.append(currentRow)
        }

        return rows
    }
}
