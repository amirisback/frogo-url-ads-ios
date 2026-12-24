import XCTest
@testable import FrogoUrlAds

final class OpenGraphTikTokSharedTextTests: XCTestCase {
    func testParsesPlayStoreOpenGraphAndScreenshots() {
        let html = """
        <!doctype html>
        <html><head>
          <meta property="og:title" content="Beat Pulse Tile: Piano Rhythm - Apps on Google Play">
          <meta property="og:description" content="Tap, slice &amp; shoot to the beat!">
          <meta property="og:image" content="https://play-lh.googleusercontent.com/ICON_ASSET=s0-br30">
        </head><body>
          <img src="https://play-lh.googleusercontent.com/ICON_ASSET=w240" alt="Icon image" itemprop="image" />
          <img src="https://play-lh.googleusercontent.com/SHOT_1=w526" srcset="https://play-lh.googleusercontent.com/SHOT_1=w1052 2x" alt="Screenshot 1" itemprop="image" />
          <img src="https://evil-play-lh.googleusercontent.com/SPOOF=w526" alt="Screenshot 2" itemprop="image" />
        </body></html>
        """
        let meta = OpenGraphMetadataFetcher.parseHeadHtml(
            html: html,
            baseUrl: "https://play.google.com/store/apps/details?id=com.example",
            config: UrlAdsConfig.Builder().build()
        )
        XCTAssertEqual(meta.title, "Beat Pulse Tile: Piano Rhythm")
        XCTAssertEqual(meta.description, "Tap, slice & shoot to the beat!")
        XCTAssertEqual(meta.imageUrl, "https://play-lh.googleusercontent.com/ICON_ASSET=s0-br30")
        XCTAssertEqual(meta.screenshotUrls, ["https://play-lh.googleusercontent.com/SHOT_1=w1052"])
    }

    func testProhibitsFetchingYouTubeTokopediaAndTikTok() {
        let prohibited = [
            "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
            "https://youtu.be/dQw4w9WgXcQ",
            "https://www.tokopedia.com/toko/kaos",
            "https://vt.tokopedia.com/t/ZSabc/",
            "https://tokopedia.link/abc",
            "https://vt.tiktok.com/ZSabc/",
            "https://www.tiktok.com/@user"
        ]
        for url in prohibited {
            XCTAssertTrue(OpenGraphMetadataFetcher.isFetchProhibited(url), url)
        }
        XCTAssertFalse(OpenGraphMetadataFetcher.isFetchProhibited("https://shopee.co.id/a"))
        XCTAssertFalse(OpenGraphMetadataFetcher.isFetchProhibited("https://not-youtube.com/a"))
    }

    func testTikTokEmbedPlayerRules() {
        let videoUrl = "https://www.tiktok.com/@scout2015/video/6718335390845095173"
        let videoId = "6718335390845095173"
        let config = UrlAdsConfig.Builder().build()

        XCTAssertEqual(AffiliatePlatform.extractTikTokVideoId("\(videoUrl)?is_from_webapp=1"), videoId)
        XCTAssertNil(AffiliatePlatform.extractTikTokVideoId("https://vt.tiktok.com/ZSabc/"))
        XCTAssertNil(AffiliatePlatform.extractTikTokVideoId("https://evil-tiktok.com/@user/video/\(videoId)"))

        let product = AffiliateMetadata(platform: .tokopedia, videoUrl: videoUrl)
        XCTAssertEqual(
            TikTokEmbedPlayer.resolveVideoId(affiliate: product, resolvedUrl: "https://www.tokopedia.com/toko/kaos", config: config),
            videoId
        )

        let mp4Meta = AffiliateMetadata(platform: .tiktok, videoUrl: "https://cdn.example.com/promo.mp4")
        XCTAssertNil(TikTokEmbedPlayer.resolveVideoId(affiliate: mp4Meta, resolvedUrl: videoUrl, config: config))

        let restricted = UrlAdsConfig.Builder().allowedDomains(["tokopedia.com"]).build()
        XCTAssertNil(TikTokEmbedPlayer.resolveVideoId(affiliate: product, resolvedUrl: "https://www.tokopedia.com/toko/kaos", config: restricted))

        let html = TikTokEmbedPlayer.buildHostHtml(videoId: videoId)
        XCTAssertTrue(html.contains("https://www.tiktok.com/player/v1/\(videoId)?autoplay=1&amp;"))
        XCTAssertTrue(html.contains("force_muted=1"))
    }

    func testUrlAdItemFromSharedText() {
        let shared = UrlAdItem.fromSharedText(
            "[PAYDAY SALE] BUY 1 GET 2 - ASI Booster 60 Kapsul https://vt.tokopedia.com/t/ZSabc12-AbCdE/"
        )
        XCTAssertEqual(shared?.url, "https://vt.tokopedia.com/t/ZSabc12-AbCdE/")
        XCTAssertEqual(shared?.title, "[PAYDAY SALE] BUY 1 GET 2 - ASI Booster 60 Kapsul")
        XCTAssertEqual(AffiliatePlatform.detect(shared?.url), .tiktokProduct)

        let bare = UrlAdItem.fromSharedText(" https://vt.tokopedia.com/t/ZSabc/ ")
        XCTAssertEqual(bare?.url, "https://vt.tokopedia.com/t/ZSabc/")
        XCTAssertNil(bare?.title)

        XCTAssertNil(UrlAdItem.fromSharedText("Tanpa link"))
        XCTAssertNil(UrlAdItem.fromSharedText(""))
    }
}
