import XCTest
@testable import FrogoUrlAds

final class UrlSanitizerTests: XCTestCase {
    private func assertAccepted(
        _ url: String?,
        allowHttp: Bool = false,
        allowedDomains: Set<String> = [],
        blockedDomains: Set<String> = [],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = UrlSanitizer.validate(
            url,
            allowHttp: allowHttp,
            allowedDomains: allowedDomains,
            blockedDomains: blockedDomains
        )
        if case .valid = result {
            return
        }
        XCTFail("Expected ACCEPT for '\(String(describing: url))', got \(result)", file: file, line: line)
    }

    private func assertRejected(
        _ url: String?,
        allowHttp: Bool = true,
        allowedDomains: Set<String> = [],
        blockedDomains: Set<String> = [],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let result = UrlSanitizer.validate(
            url,
            allowHttp: allowHttp,
            allowedDomains: allowedDomains,
            blockedDomains: blockedDomains
        )
        if case .invalid = result {
            return
        }
        XCTFail("Expected REJECT for '\(String(describing: url))', got \(result)", file: file, line: line)
    }

    func testAcceptsValidHttpsUrlsAndNormalizesScheme() {
        assertAccepted("https://promo.example.com/landing?utm=1", allowHttp: false)
        assertAccepted("https://promo.example.com:8443/path#sec", allowHttp: false)

        guard case let .valid(normalized, scheme, host) = UrlSanitizer.validate(
            "HTTPS://promo.example.com/OfferPath?Token=AbC",
            allowHttp: false
        ) else {
            return XCTFail("Expected valid normalized HTTPS URL")
        }
        XCTAssertEqual(normalized, "https://promo.example.com/OfferPath?Token=AbC")
        XCTAssertEqual(scheme, "https")
        XCTAssertEqual(host, "promo.example.com")
    }

    func testEnforcesHttpsOnlyByDefault() {
        assertRejected("http://insecure.example.com", allowHttp: false)
        assertAccepted("http://staging.example.com/ad", allowHttp: true)
    }

    func testRejectsDangerousSchemesAndObfuscation() {
        let dangerous = [
            "javascript:alert(1)",
            "JaVaScRiPt:alert(document.cookie)",
            "   javascript:void(0)",
            "\u{0000}https://evil.com",
            "https://good.com\r\nSet-Cookie:a=b",
            "file:///etc/hosts",
            "data:text/html,<script>alert(1)</script>",
            "blob:https://example.com/uuid",
            "intent://scan/#Intent;scheme=zxing;end",
            "market://details?id=com.evil.app",
            "itms-services://?action=download-manifest",
            "tel:+628123456789",
            "sms:123",
            "mailto:a@b.com",
            "about:blank",
            "vbscript:msgbox(1)"
        ]
        for url in dangerous {
            assertRejected(url)
        }
    }

    func testRejectsMalformedUserinfoOversizedAndWhitespace() {
        assertRejected(nil)
        assertRejected("")
        assertRejected("   ")
        assertRejected("//evil.com/phish")
        assertRejected("https://")
        assertRejected("https:///path")
        assertRejected("https://trusted.com@evil.com/login")
        assertRejected("https://user:pass@example.com/ad")
        assertRejected("https://example.com/" + String(repeating: "a", count: 3000))
        assertRejected("https://example.com/ad with spaces")
    }

    func testEnforcesAllowedAndBlockedDomainsWithDotBoundary() {
        let allowed: Set<String> = ["example.com", "studio.org"]
        assertAccepted("https://example.com/promo", allowedDomains: allowed)
        assertAccepted("https://ads.example.com/promo", allowedDomains: allowed)
        assertAccepted("https://deep.cdn.example.com/img.png", allowedDomains: allowed)
        assertAccepted("https://studio.org/app", allowedDomains: allowed)

        assertRejected("https://evil-example.com/promo", allowedDomains: allowed)
        assertRejected("https://notexample.com/promo", allowedDomains: allowed)
        assertRejected("https://example.com.evil.net/promo", allowedDomains: allowed)

        let blocked: Set<String> = ["tracker.example.com", "malware.org"]
        assertAccepted("https://ads.example.com/banner", allowedDomains: ["example.com"], blockedDomains: blocked)
        assertRejected("https://tracker.example.com/pixel", allowedDomains: ["example.com"], blockedDomains: blocked)
        assertRejected("https://sub.tracker.example.com/pixel", allowedDomains: ["example.com"], blockedDomains: blocked)
        assertRejected("https://malware.org/bad", blockedDomains: blocked)
        assertAccepted("https://notmalware.org/ok", blockedDomains: blocked)
    }

    func testSanitizeItemDropsInvalidMainUrlAndStripsNestedBadUrls() {
        let config = UrlAdsConfig.Builder()
            .allowHttp(false)
            .allowedDomains(["example.com"])
            .build()

        XCTAssertNil(UrlSanitizer.sanitizeItem(UrlAdItem(url: "javascript:alert(1)"), config: config))

        let item = UrlAdItem(
            url: "https://ads.example.com/product",
            id: "aff-1",
            clickUrl: "https://evil-example.com/steal",
            affiliate: AffiliateMetadata(
                platform: .tiktok,
                price: "39.000",
                imageUrl: "https://cdn.example.com/cover.webp",
                productPageUrl: "https://evil-example.com/phish",
                galleryUrls: ["https://cdn.example.com/p1.jpg", "javascript:alert(1)"]
            )
        )
        let sanitized = UrlSanitizer.sanitizeItem(item, config: config)
        XCTAssertNotNil(sanitized)
        XCTAssertNil(sanitized?.clickUrl)
        XCTAssertEqual(sanitized?.affiliate?.imageUrl, "https://cdn.example.com/cover.webp")
        XCTAssertNil(sanitized?.affiliate?.productPageUrl)
        XCTAssertEqual(sanitized?.affiliate?.galleryUrls, ["https://cdn.example.com/p1.jpg"])
    }

    func testDetectsBlockedDownloadsAndRedactsLogs() {
        XCTAssertTrue(UrlSanitizer.isBlockedDownload(url: "https://evil.com/app.apk", mimeType: nil))
        XCTAssertTrue(UrlSanitizer.isBlockedDownload(url: "https://evil.com/app.ipa", mimeType: nil))
        XCTAssertTrue(UrlSanitizer.isBlockedDownload(url: "https://evil.com/a.mobileconfig", mimeType: nil))
        XCTAssertTrue(UrlSanitizer.isBlockedDownload(url: "https://evil.com/file", mimeType: "application/vnd.android.package-archive"))
        XCTAssertFalse(UrlSanitizer.isBlockedDownload(url: "https://example.com/page", mimeType: "text/html"))

        XCTAssertEqual(
            UrlSanitizer.redactForLogging("https://promo.example.com/ad?token=secret&user=123#frag"),
            "https://promo.example.com/ad"
        )

        let html = ImageHtmlWrapper.buildHtml(
            imageUrl: "https://cdn.example.com/ad.png?a=1&b=\"x\"",
            clickUrl: "https://example.com/click?q=<script>",
            altText: "Promo \"Best\""
        )
        XCTAssertFalse(html.contains("<script>"))
        XCTAssertTrue(html.contains("&amp;"))
        XCTAssertTrue(html.contains("&quot;"))
        XCTAssertTrue(html.contains("#0B0D12"))
    }
}
