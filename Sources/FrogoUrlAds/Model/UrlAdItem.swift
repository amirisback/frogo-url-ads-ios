import Foundation

/// Represents a single URL-backed interstitial ad source.
///
/// Immutable and enforces Better Ads clamping (`0...5` seconds) on `durationSeconds`
/// and positive weight clamping (`>= 1`) on `weight`.
public struct UrlAdItem: Equatable, Hashable, Sendable {
    public let url: String
    public let id: String
    public let title: String?
    public let ctaText: String?
    public let clickUrl: String?
    /// Per-item close delay override, safely clamped to `0...5` seconds.
    public let durationSeconds: Int?
    /// Relative weight for `RotationStrategy.weighted`, safely clamped to `>= 1`.
    public let weight: Int
    public let contentType: AdContentType
    public let clickBehavior: ClickBehavior?
    public let affiliate: AffiliateMetadata?

    public var effectiveWeight: Int { weight }

    public init(
        url: String,
        id: String? = nil,
        title: String? = nil,
        ctaText: String? = nil,
        clickUrl: String? = nil,
        durationSeconds: Int? = nil,
        weight: Int = 1,
        contentType: AdContentType = .auto,
        clickBehavior: ClickBehavior? = nil,
        affiliate: AffiliateMetadata? = nil
    ) {
        self.url = url
        self.id = id?.nonBlank ?? Self.generateStableId(for: url)
        self.title = title
        self.ctaText = ctaText
        self.clickUrl = clickUrl
        self.durationSeconds = durationSeconds.map {
            min(max($0, UrlAdsConfig.minCloseDelaySeconds), UrlAdsConfig.maxCloseDelaySeconds)
        }
        self.weight = max(1, weight)
        self.contentType = contentType
        self.clickBehavior = clickBehavior
        self.affiliate = affiliate
    }

    public func copy(
        url: String? = nil,
        id: String? = nil,
        title: String?? = nil,
        ctaText: String?? = nil,
        clickUrl: String?? = nil,
        durationSeconds: Int?? = nil,
        weight: Int? = nil,
        contentType: AdContentType? = nil,
        clickBehavior: ClickBehavior?? = nil,
        affiliate: AffiliateMetadata?? = nil
    ) -> UrlAdItem {
        UrlAdItem(
            url: url ?? self.url,
            id: id ?? self.id,
            title: title ?? self.title,
            ctaText: ctaText ?? self.ctaText,
            clickUrl: clickUrl ?? self.clickUrl,
            durationSeconds: durationSeconds ?? self.durationSeconds,
            weight: weight ?? self.weight,
            contentType: contentType ?? self.contentType,
            clickBehavior: clickBehavior ?? self.clickBehavior,
            affiliate: affiliate ?? self.affiliate
        )
    }

    public static func fromUrl(_ url: String) -> UrlAdItem {
        UrlAdItem(url: url)
    }

    /// Creates an item from text copied with a marketplace or social app's share button, such as
    /// `Product name https://vt.tokopedia.com/t/...`. The first link becomes `url` and the remaining
    /// text becomes `title`. Returns nil when `text` contains no http(s) link.
    public static func fromSharedText(_ text: String) -> UrlAdItem? {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = sharedUrlRegex.firstMatch(in: text, options: [], range: range),
              let swiftRange = Range(match.range, in: text) else {
            return nil
        }

        let rawUrl = String(text[swiftRange])
        let trailingTrimChars = CharacterSet(charactersIn: ".,;!)]\"'")
        let url = rawUrl.trimmingTrailingCharacters(in: trailingTrimChars)

        var remaining = text
        remaining.replaceSubrange(swiftRange, with: " ")
        let collapsed = remaining
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let title: String? = collapsed.contains(where: { $0.isLetter || $0.isNumber }) ? collapsed : nil
        return UrlAdItem(url: url, title: title)
    }

    /// Deterministic FNV-1a 32-bit hex ID so IDs stay stable across process launches.
    internal static func generateStableId(for url: String) -> String {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        var hash: UInt32 = 2166136261
        for byte in trimmed.utf8 {
            hash ^= UInt32(byte)
            hash &*= 16777619
        }
        return "ad_\(String(hash, radix: 16))"
    }

    private static let sharedUrlRegex = try! NSRegularExpression(
        pattern: "https?://\\S+",
        options: [.caseInsensitive]
    )

    /// Fluent builder matching the Android SDK ergonomics.
    public final class Builder {
        private let url: String
        private var _id: String?
        private var _title: String?
        private var _ctaText: String?
        private var _clickUrl: String?
        private var _durationSeconds: Int?
        private var _weight: Int = 1
        private var _contentType: AdContentType = .auto
        private var _clickBehavior: ClickBehavior?
        private var _affiliate: AffiliateMetadata?

        public init(url: String) {
            self.url = url
        }

        @discardableResult
        public func id(_ value: String) -> Builder { _id = value; return self }
        @discardableResult
        public func title(_ value: String?) -> Builder { _title = value; return self }
        @discardableResult
        public func ctaText(_ value: String?) -> Builder { _ctaText = value; return self }
        @discardableResult
        public func clickUrl(_ value: String?) -> Builder { _clickUrl = value; return self }
        @discardableResult
        public func durationSeconds(_ value: Int?) -> Builder { _durationSeconds = value; return self }
        @discardableResult
        public func weight(_ value: Int) -> Builder { _weight = max(1, value); return self }
        @discardableResult
        public func contentType(_ value: AdContentType) -> Builder { _contentType = value; return self }
        @discardableResult
        public func clickBehavior(_ value: ClickBehavior?) -> Builder { _clickBehavior = value; return self }
        @discardableResult
        public func affiliate(_ value: AffiliateMetadata?) -> Builder { _affiliate = value; return self }

        public func build() -> UrlAdItem {
            UrlAdItem(
                url: url,
                id: _id?.nonBlank,
                title: _title,
                ctaText: _ctaText,
                clickUrl: _clickUrl,
                durationSeconds: _durationSeconds,
                weight: _weight,
                contentType: _contentType,
                clickBehavior: _clickBehavior,
                affiliate: _affiliate
            )
        }
    }
}

private extension String {
    func trimmingTrailingCharacters(in characterSet: CharacterSet) -> String {
        var result = self
        while let last = result.unicodeScalars.last, characterSet.contains(last) {
            result.unicodeScalars.removeLast()
        }
        return result
    }
}
