import Foundation

/// End-user-safe display metadata for a native affiliate product card.
/// Private publisher metrics (such as commission rates or amounts) are intentionally excluded.
public struct AffiliateMetadata: Equatable, Hashable, Sendable {
    public let platform: AffiliatePlatform
    public let productId: String?
    public let price: String?
    public let soldCount: String?
    public let shopName: String?
    public let imageUrl: String?
    public let videoUrl: String?
    public let productPageUrl: String?
    public let galleryUrls: [String]

    public init(
        platform: AffiliatePlatform,
        productId: String? = nil,
        price: String? = nil,
        soldCount: String? = nil,
        shopName: String? = nil,
        imageUrl: String? = nil,
        videoUrl: String? = nil,
        productPageUrl: String? = nil,
        galleryUrls: [String] = []
    ) {
        self.platform = platform
        self.productId = productId
        self.price = price
        self.soldCount = soldCount
        self.shopName = shopName
        self.imageUrl = imageUrl
        self.videoUrl = videoUrl
        self.productPageUrl = productPageUrl
        self.galleryUrls = galleryUrls
    }

    /// Returns a copy with updated fields while preserving immutability.
    public func copy(
        platform: AffiliatePlatform? = nil,
        productId: String?? = nil,
        price: String?? = nil,
        soldCount: String?? = nil,
        shopName: String?? = nil,
        imageUrl: String?? = nil,
        videoUrl: String?? = nil,
        productPageUrl: String?? = nil,
        galleryUrls: [String]? = nil
    ) -> AffiliateMetadata {
        AffiliateMetadata(
            platform: platform ?? self.platform,
            productId: productId ?? self.productId,
            price: price ?? self.price,
            soldCount: soldCount ?? self.soldCount,
            shopName: shopName ?? self.shopName,
            imageUrl: imageUrl ?? self.imageUrl,
            videoUrl: videoUrl ?? self.videoUrl,
            productPageUrl: productPageUrl ?? self.productPageUrl,
            galleryUrls: galleryUrls ?? self.galleryUrls
        )
    }

    public var debugDescriptionSummary: String {
        let hasImage = !(imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        let hasVideo = !(videoUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        let hasProductPage = !(productPageUrl?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        return "AffiliateMetadata(platform=\(platform.rawValue), productId=\(String(describing: productId)), " +
            "price=\(String(describing: price)), soldCount=\(String(describing: soldCount)), " +
            "shopName=\(String(describing: shopName)), hasImage=\(hasImage), " +
            "hasVideo=\(hasVideo), hasProductPageUrl=\(hasProductPage), galleryCount=\(galleryUrls.count))"
    }

    /// Fluent builder matching the Android SDK ergonomics.
    public final class Builder {
        private let platform: AffiliatePlatform
        private var _productId: String?
        private var _price: String?
        private var _soldCount: String?
        private var _shopName: String?
        private var _imageUrl: String?
        private var _videoUrl: String?
        private var _productPageUrl: String?
        private var _galleryUrls: [String] = []

        public init(platform: AffiliatePlatform) {
            self.platform = platform
        }

        @discardableResult
        public func productId(_ value: String?) -> Builder { _productId = value; return self }
        @discardableResult
        public func price(_ value: String?) -> Builder { _price = value; return self }
        @discardableResult
        public func soldCount(_ value: String?) -> Builder { _soldCount = value; return self }
        @discardableResult
        public func shopName(_ value: String?) -> Builder { _shopName = value; return self }
        @discardableResult
        public func imageUrl(_ value: String?) -> Builder { _imageUrl = value; return self }
        @discardableResult
        public func videoUrl(_ value: String?) -> Builder { _videoUrl = value; return self }
        @discardableResult
        public func productPageUrl(_ value: String?) -> Builder { _productPageUrl = value; return self }
        @discardableResult
        public func galleryUrls(_ urls: [String]?) -> Builder {
            _galleryUrls = (urls ?? []).compactMap { raw in
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : trimmed
            }
            return self
        }

        public func build() -> AffiliateMetadata {
            AffiliateMetadata(
                platform: platform,
                productId: _productId?.nonBlank,
                price: _price?.nonBlank,
                soldCount: _soldCount?.nonBlank,
                shopName: _shopName?.nonBlank,
                imageUrl: _imageUrl?.nonBlank,
                videoUrl: _videoUrl?.nonBlank,
                productPageUrl: _productPageUrl?.nonBlank,
                galleryUrls: _galleryUrls
            )
        }
    }
}

extension String {
    var nonBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}
