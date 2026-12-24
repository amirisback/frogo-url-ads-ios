import XCTest
@testable import FrogoUrlAds

final class AffiliateCsvParserTests: XCTestCase {
    func testParsesShopeeCsvWithQuotedCommasBomAndNbsp() {
        let csv = "\u{FEFF}ID Produk,Nama Produk,Harga,Penjualan,Nama Toko,Komisi hingga,Komisi,Link Produk,Link Komisi Ekstra\r\n" +
            "50471598414,hijab instan khiban two tone,\"21,8RB\",4RB+,Lia_rismawanti,10%,Rp2.178,https://shopee.co.id/product/39832328/50471598414,https://s.shopee.co.id/2BHPtm46t8\r\n" +
            "57969166533,\"Telur Ayam Fresh 1kg - Segar, Tinggi Protein, Kemasan Standar\",\"10,0RB\",1,Ekyolshopp0877,50%,Rp5.000,https://shopee.co.id/product/146945979/57969166533,https://s.shopee.co.id/1gL9Ir60u5\r\n" +
            "55850049767,tas wanita elegant,\"16,5RB\",10RB+,GALERY\u{00A0}AUDREY,12%,Rp1.980,https://shopee.co.id/product/1043528632/55850049767,\r\n"

        let items = AffiliateCsvParser.parse(csv)
        XCTAssertEqual(items.count, 3)

        let first = items[0]
        XCTAssertEqual(first.id, "shopee_50471598414")
        XCTAssertEqual(first.url, "https://s.shopee.co.id/2BHPtm46t8")
        XCTAssertEqual(first.contentType, .affiliateCard)
        XCTAssertEqual(first.clickBehavior, .externalBrowser)
        XCTAssertEqual(first.ctaText, "Beli di Shopee")
        XCTAssertEqual(first.affiliate?.platform, .shopee)
        XCTAssertEqual(first.affiliate?.price, "21,8RB")
        XCTAssertEqual(first.affiliate?.soldCount, "4RB+")
        XCTAssertEqual(first.affiliate?.shopName, "Lia_rismawanti")
        XCTAssertEqual(first.affiliate?.productPageUrl, "https://shopee.co.id/product/39832328/50471598414")

        XCTAssertEqual(items[1].title, "Telur Ayam Fresh 1kg - Segar, Tinggi Protein, Kemasan Standar")
        XCTAssertEqual(items[2].url, "https://shopee.co.id/product/1043528632/55850049767")
        XCTAssertNil(items[2].affiliate?.productPageUrl)
        XCTAssertEqual(items[2].affiliate?.shopName, "GALERY AUDREY")

        let summary = first.affiliate?.debugDescriptionSummary ?? ""
        XCTAssertFalse(summary.contains("Rp2.178"))
        XCTAssertFalse(summary.contains("10%"))
    }

    func testDetectsAllTwelvePlatformsAndStrictBoundaries() {
        XCTAssertEqual(AffiliatePlatform.detect("https://s.shopee.co.id/2BHPtm46t8"), .shopee)
        XCTAssertEqual(AffiliatePlatform.detect("https://vt.tiktok.com/ZSabc/"), .tiktok)
        XCTAssertEqual(AffiliatePlatform.detect("https://play.google.com/store/apps/details?id=com.example"), .playStore)
        XCTAssertEqual(AffiliatePlatform.detect("https://www.youtube.com/watch?v=dQw4w9WgXcQ"), .youtube)
        XCTAssertEqual(AffiliatePlatform.detect("https://www.tiktok.com/@frogobox"), .tiktokAccount)
        XCTAssertEqual(AffiliatePlatform.detect("https://www.instagram.com/frogobox/"), .instagram)
        XCTAssertEqual(AffiliatePlatform.detect("https://x.com/android"), .x)
        XCTAssertEqual(AffiliatePlatform.detect("https://lynk.id/frogobox"), .lynkId)
        XCTAssertEqual(AffiliatePlatform.detect("https://www.tokopedia.com/tokosaya/kaos-polos"), .tokopedia)
        XCTAssertEqual(AffiliatePlatform.detect("https://www.tokopedia.com/tokosaya"), .tokopediaStore)
        XCTAssertEqual(AffiliatePlatform.detect("https://shop-id.tokopedia.com/pdp/kaos/123"), .tiktokProduct)
        XCTAssertEqual(AffiliatePlatform.detect("https://vt.tokopedia.com/t/ZSabc/"), .tiktokProduct)

        // Lookalike spoof domains must return .other
        XCTAssertEqual(AffiliatePlatform.detect("https://evil-shopee.co.id/phish"), .other)
        XCTAssertEqual(AffiliatePlatform.detect("https://evil-tokopedia.com/tokosaya"), .other)
        XCTAssertEqual(AffiliatePlatform.detect("https://tokopedia.com.evil.com/tokosaya"), .other)
        XCTAssertEqual(AffiliatePlatform.detect("https://not-youtube.com/watch?v=dQw4w9WgXcQ"), .other)
    }

    func testKeepsVtTokopediaLinkInAffiliateColumnAsAffiliate() {
        let csv = """
        Nama Produk,Link Produk,Link Affiliate
        Produk,https://vt.tokopedia.com/t/ZSabc/,
        Affiliate,,https://vt.tokopedia.com/t/ZSabc/
        """
        let items = AffiliateCsvParser.parse(csv)
        XCTAssertEqual(items.map { $0.affiliate?.platform }, [.tiktokProduct, .tiktok])
    }

    func testIgTokenDoesNotMisclassifyDigitalOrBig() {
        let csv = """
        ID Produk,Nama Produk,Platform,Link Produk
        p1,Monitor 27" IPS Gaming,Digital Store,https://partner.example.com/monitor
        p2,Speaker 12" Subwoofer,Big Sale,https://partner.example.com/speaker
        p3,Creator Post,IG,https://partner.example.com/ig-post
        """
        let items = AffiliateCsvParser.parse(csv)
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items[0].title, "Monitor 27\" IPS Gaming")
        XCTAssertEqual(items[0].affiliate?.platform, .other)
        XCTAssertEqual(items[1].affiliate?.platform, .other)
        XCTAssertEqual(items[2].affiliate?.platform, .instagram)
    }
}
