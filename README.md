<div align="center">

# Frogo URL Ads iOS

**Zero-tracking, security-hardened iOS Swift Package (SPM) driven by your own URLs — supporting hardened `WKWebView` pages, Direct Images, 15 Native Affiliate Card variants, and TikTok videos in TikTok's official player.**

[![GitHub Pages Docs](https://img.shields.io/badge/Docs-GitHub%20Pages-1D4ED8?style=flat-square&logo=githubpages&logoColor=white)](https://amirisback.github.io/frogo-url-ads-ios/)
[![Version](https://img.shields.io/badge/Version-v1.0.0-0F172A?style=flat-square)](https://github.com/amirisback/frogo-url-ads-ios/releases)
[![iOS CI](https://github.com/amirisback/frogo-url-ads-ios/actions/workflows/ios-ci.yml/badge.svg)](https://github.com/amirisback/frogo-url-ads-ios/actions/workflows/ios-ci.yml)
[![iOS 15+](https://img.shields.io/badge/iOS-15.0%2B-166534?style=flat-square&logo=apple&logoColor=white)](https://amirisback.github.io/frogo-url-ads-ios/#installation)
[![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?style=flat-square&logo=swift&logoColor=white)](Package.swift)
[![Zero Tracking](https://img.shields.io/badge/Privacy-Zero%20Tracking-15803D?style=flat-square)](https://amirisback.github.io/frogo-url-ads-ios/#data-safety)

[**Documentation & Interactive API Reference**](https://amirisback.github.io/frogo-url-ads-ios/) · [**Interactive Showcase**](https://amirisback.github.io/frogo-url-ads-ios/#showcase) · [**Quick Start**](#quick-start) · [**Best Practices**](#production-best-practices-do--dont) · [**App Store Privacy**](#app-store-privacy--data-safety-notes)

</div>

---

> **Full Interactive Documentation Portal:** Browse the searchable API reference, interactive code switchers, 15 native card variant matrix, **13 interactive iPhone layout previews**, and **live URL Sanitizer tester** at **[https://amirisback.github.io/frogo-url-ads-ios/](https://amirisback.github.io/frogo-url-ads-ios/)**.

Swift Package (SPM) rewrite of [`frogo-url-ads-android`](https://github.com/amirisback/frogo-url-ads-android) with **zero third-party dependencies**.

## Interactive Layout Previews

Explore all **13 interactive iPhone previews** (with category filters, zoom lightbox, and paired Swift snippets) on **[amirisback.github.io/frogo-url-ads-ios/#showcase](https://amirisback.github.io/frogo-url-ads-ios/#showcase)**:

| # | Preview | Surface / Platform | Highlight |
|---|---|---|---|
| 1 | **Playground Dashboard** | `UrlAdsPlaygroundView` | Status counters, Load/Show actions, 4 QA presets & console |
| 2 | **Web Page Interstitial** | `AdContentType.webPage` | Hardened `WKWebView` + `0–5s` countdown ring |
| 3 | **Direct Image Stage** | `AdContentType.image` | Dark `#0B0D12` backdrop, JS disabled |
| 4 | **Shopee Affiliate** | `AffiliatePlatform.shopee` | 5 native & playable variants + CSV import |
| 5 | **Google Play Store Promo** | `AffiliatePlatform.playStore` | 5 app-promo variants + OG icon/screenshot prefetch |
| 6 | **Social & Creator Card** | YouTube / IG / X / Lynk.id | Automatic `@handle` extraction & gallery strip |
| 7 | **Tokopedia Product** | `AffiliatePlatform.tokopedia` | Native green product card (no scraping) |
| 8 | **Tokopedia Store** | `AffiliatePlatform.tokopediaStore` | Store slug badge + `Kunjungi Toko` CTA |
| 9 | **TikTok Profile (Quiz Poll)** | `AffiliatePlatform.tiktokAccount` | `.playableQuizPoll` mini-game + `@handle` |
| 10 | **TikTok Shop Product** | `AffiliatePlatform.tiktokProduct` | `shop-id.tokopedia.com` & `vt.tokopedia.com` |
| 11 | **TikTok Affiliate (Gift Picker)** | `AffiliatePlatform.tiktok` | `.playableGiftPicker` mini-game |
| 12 | **TikTok Video Embed Player** | `TikTokEmbedPlayer` | Muted official `/player/v1/` iframe + CTA |
| 13 | **Security Sanitization & Logs** | `UrlSanitizer` | Drops `http://`, `javascript:`, `file:///` (`1/4` kept) |

> **Preview Notice:** Because this package was authored on Windows without Xcode, the GitHub Pages showcase uses HTML/CSS previews matching `UrlAdsTheme.swift`. Real simulator screenshots can replace them once built on macOS via `.github/workflows/ios-ci.yml`.

---

## Key Features (v1.0.0)

- **Zero Ad-Server & Zero Third-Party Dependencies:** Built purely on Apple system frameworks (`Foundation`, `UIKit`, `WebKit`, `AVFoundation`, `ImageIO`, `SwiftUI`). Swap URLs atomically at runtime with `UrlAdsSdk.updateSources` / `updateUrls`.
- **AdMob-Like Lifecycle:** Familiar `UrlAdsSdk.initialize(...)` -> `UrlInterstitialAd.load(...)` -> `isReady` -> `show(from:callback:)` -> `destroy()` ergonomics for **UIKit**, **SwiftUI** (`UrlInterstitialAdController`), and **`async/await`**.
- **Native Affiliate Cards (15 Non-Repeating Variants across 3 Families):**
  - **Shopee, Tokopedia & TikTok Shop (5):** 3 editorial layouts (`fullbleedScrim`, `floatingGlassCard`, `splitDockCompact`) + 2 playable mini-games (`playableScratchReveal`, `playableGiftPicker`).
  - **Google Play Store (5):** 3 editorial layouts (`ambientCenterIcon`, `playStoreListing`, `emeraldAccentCard`) + 2 playable mini-games (`playableTapRhythm`, `playableTrySlider`).
  - **Social, Creator & Tokopedia Store (5):** 3 editorial layouts (`spotlightCreatorHero`, `floatingCreatorCard`, `creatorShowcaseSheet`) + 2 playable mini-games (`playableLikeBurst`, `playableQuizPoll`).
- **12 Supported Platforms:** `AffiliatePlatform` (`.shopee`, `.tiktok`, `.playStore`, `.youtube`, `.tiktokAccount`, `.instagram`, `.x`, `.lynkId`, `.tokopedia`, `.tokopediaStore`, `.tiktokProduct`, `.other` + `allDomains`), detected with strict dot-boundary matching and automatic `@handle` extraction. `UrlAdItem.fromSharedText(_:)` turns copied share-sheet text into an ad item.
- **Artwork & Metadata:** Shopee, Google Play, Instagram, X, and Lynk.id cards fetch OpenGraph metadata in the background (bounded `<head>` slice, max 2 MB; +96 KB on Play Store for up to 6 screenshots). YouTube, Tokopedia, and TikTok pages are never read.
- **TikTok Videos:** Full `tiktok.com/@user/video/{id}` links play muted inside TikTok's official Embed Player iframe without scraping TikTok pages or video files.
- **Button-Only Clicks:** Affiliate cards open only from their CTA button. Mini-games stay interactive inside the card, and links inside TikTok's player trigger click callbacks.
- **Zero-Dependency RFC-4180 CSV Import (`AffiliateCsvParser`):** Parses Shopee & TikTok Affiliate CSV exports (handles BOM, quoted commas, NBSP, Indonesian/English headers) while intentionally stripping private `Komisi` / `Commission` columns.
- **Web Page, Direct Image & Video Fallback:** Renders landing pages in a hardened `WKWebView`, frames `image/*` URLs on a dark `#0B0D12` stage with JS disabled, and falls back to `WKWebView` for `AdContentType.video` in v1.0.0.
- **Delivery Controls & Automatic Fallback:** `.sequential`, `.random` (non-repeating), and `.weighted` rotation; HTTP `HEAD` preflight probing (with `GET Range: bytes=0-0` fallback) and host DNS check for affiliate cards; `maxFallbackAttempts` (`0...5`); monotonic-clock `cooldownSeconds` and `maxImpressionsPerSession`.
- **Adaptive Layout & Security Hardening:** Edge-to-edge on iPhone (safe-area & compact landscape aware), centered `600pt` rounded modal on iPad (`>= 600×600`). HTTPS-only default (`allowHttp = false`), dot-boundary `allowedDomains` / `blockedDomains`, non-persistent `WKWebsiteDataStore`, zero `WKScriptMessageHandler` bridges, strict TLS cancellation, popup/JS dialog blocking, and executable download blocking (`.ipa`, `.mobileconfig`, `.apk`, `.zip`, `.exe`, etc.).

---

## Installation (Swift Package Manager)

### Requirements

- **iOS 15.0+**
- **Swift 5.9+** / **Xcode 15.0+**
- **Frameworks:** `Foundation`, `UIKit`, `WebKit`, `AVFoundation`, `ImageIO`, `SwiftUI` (zero external packages)

### `Package.swift`

```swift
dependencies: [
    .package(url: "https://github.com/amirisback/frogo-url-ads-ios.git", from: "1.0.0")
],
targets: [
    .target(
        name: "YourApp",
        dependencies: ["FrogoUrlAds"]
    )
]
```

<details>
<summary>Xcode UI (<code>File → Add Package Dependencies…</code>)</summary>

1. Open your iOS project in Xcode.
2. Go to **File → Add Package Dependencies…**
3. Enter `https://github.com/amirisback/frogo-url-ads-ios.git`
4. Select **Up to Next Major Version** from `1.0.0`, and add `FrogoUrlAds` to your app target.

</details>

---

## Quick Start

### UIKit (Initialization + Closures)

```swift
import UIKit
import FrogoUrlAds

// 1. Initialize once at app startup (AppDelegate or SwiftUI App.init)
UrlAdsSdk.initialize { builder in
    builder.adSources = [
        UrlAdItem(
            url: "https://promo.example.com/app-b",
            id: "promo-app-b",
            title: "Try App B",
            ctaText: "Install Now",
            clickUrl: "https://play.google.com/store/apps/details?id=com.example.appb",
            durationSeconds: 3,
            weight: 3
        ),
        UrlAdItem(
            url: "https://cdn.example.com/creative.webp",
            id: "banner-image",
            title: "Partner Deal",
            ctaText: "Learn More",
            clickUrl: "https://promo.example.com/deal",
            contentType: .image,
            weight: 1
        )
    ]
    builder.rotationStrategy = .weighted
    builder.clickBehavior = .externalBrowser
    builder.defaultCloseDelaySeconds = 3   // Clamped to 0...5s
    builder.loadTimeoutMillis = 10_000     // Clamped to 3_000...30_000ms
    builder.maxFallbackAttempts = 2        // Clamped to 0...5
    builder.cooldownSeconds = 60
    builder.maxImpressionsPerSession = 5
    builder.allowHttp = false
    builder.allowedDomains = ["example.com", "play.google.com"]
    builder.enableDebugLogging = true
}

// 2. Preload before a natural transition point & show when ready
final class ResultViewController: UIViewController {
    private let interstitial = UrlInterstitialAd()

    func preloadAndShow() {
        interstitial.load(
            onLoaded: { [weak self] _ in
                guard let self, self.interstitial.isReady else { return }
                self.interstitial.show(
                    from: self,
                    onShowed: { item in print("Showed: \(item.id)") },
                    onClicked: { item, url in print("Clicked: \(item.id) -> \(url)") },
                    onDismissed: { _ in self.continueFlow() },
                    onError: { _, _ in self.continueFlow() }
                )
            },
            onFailed: { [weak self] _ in self?.continueFlow() }
        )
    }

    deinit { interstitial.destroy() }
    private func continueFlow() {}
}
```

<details>
<summary>SwiftUI (<code>UrlInterstitialAdController</code>)</summary>

```swift
import SwiftUI
import FrogoUrlAds

struct ResultView: View {
    @StateObject private var ad = UrlInterstitialAdController()

    var body: some View {
        Button("Continue") {
            if ad.isReady {
                ad.show(
                    onClicked: { item, url in print("Clicked: \(item.id) -> \(url)") },
                    onDismissed: { _ in /* next screen */ },
                    onError: { _, error in print(error.errorDescription ?? "") }
                )
            }
        }
        .disabled(!ad.isReady)
        .onAppear { ad.load() }
        .onDisappear { ad.destroy() }
    }
}
```

</details>

<details>
<summary>Swift Concurrency (<code>async / await</code>)</summary>

```swift
let interstitial = UrlInterstitialAd()

Task { @MainActor in
    do {
        let item = try await interstitial.load()
        print("Loaded: \(item.id)")
        if interstitial.isReady {
            interstitial.show(from: viewController, onDismissed: { _ in continueFlow() })
        }
    } catch let error as UrlAdError {
        print("[\(error.code.rawValue)] \(error.message)")
        continueFlow()
    }
}
```

</details>

<details>
<summary>Delegate / Listener (<code>SimpleUrlInterstitialListener</code>)</summary>

```swift
final class MyAdListener: SimpleUrlInterstitialListener {
    weak var host: UIViewController?
    private let interstitial: UrlInterstitialAd

    init(host: UIViewController, interstitial: UrlInterstitialAd) {
        self.host = host
        self.interstitial = interstitial
    }

    override func onAdLoaded(adItem: UrlAdItem) {
        guard let host, interstitial.isReady else { return }
        interstitial.show(from: host, callback: self)
    }

    override func onAdFailedToLoad(error: UrlAdError) { continueFlow() }
    override func onAdDismissed(adItem: UrlAdItem) { continueFlow() }
    private func continueFlow() {}
}
```

</details>

<details>
<summary>Tokopedia &amp; TikTok Links (Product, Store, Profile, Affiliate &amp; Video)</summary>

```swift
// Full links are detected automatically and rendered as native cards
UrlAdsSdk.updateUrls([
    "https://www.tokopedia.com/tokosaya/kaos-polos",      // .tokopedia
    "https://www.tokopedia.com/tokosaya",                 // .tokopediaStore
    "https://www.tiktok.com/@tokosaya",                   // .tiktokAccount
    "https://shop-id.tokopedia.com/pdp/kaos-polos/12345", // .tiktokProduct
    "https://vt.tiktok.com/ZSxxxx/"                       // .tiktok (affiliate)
])

// Text copied from an app's share button: splits title and URL automatically
if let shared = UrlAdItem.fromSharedText("Kaos Polos Hitam https://vt.tokopedia.com/t/ZSxxxx/") {
    UrlAdsSdk.updateSources([shared])
}

// Supply media you have permission to use for Tokopedia, TikTok, and YouTube
let videoItem = UrlAdItem(
    url: "https://vt.tokopedia.com/t/ZSxxxx/",
    title: "Kaos Polos Hitam",
    affiliate: AffiliateMetadata(
        platform: .tiktokProduct,
        imageUrl: "https://cdn.example.com/kaos.jpg",
        videoUrl: "https://www.tiktok.com/@tokosaya/video/1234567890123456789" // or direct .mp4
    )
)
```

- Full `tiktok.com/@user/video/{id}` links play muted inside TikTok's official [Embed Player](https://developers.tiktok.com/doc/embed-player/).
- Short links such as `vt.tiktok.com` contain no video ID and render as native affiliate cards.
- Include `tiktok.com` in `allowedDomains` (or use `AffiliatePlatform.allDomains`) for TikTok videos.

</details>

<details>
<summary>Shopee / TikTok Affiliate CSV Import &amp; Dynamic Remote Config</summary>

```swift
// Bulk import from Shopee / TikTok CSV export (commission columns auto-stripped)
if let url = Bundle.main.url(forResource: "shopee_affiliate_sample", withExtension: "csv"),
   let data = try? Data(contentsOf: url) {
    let items = AffiliateCsvParser.parse(data: data, defaultPlatform: .shopee)
    UrlAdsSdk.initialize { builder in
        builder.adSources = items
        builder.rotationStrategy = .random
        builder.allowedDomains = AffiliatePlatform.allDomains
        builder.cooldownSeconds = 60
        builder.maxImpressionsPerSession = 5
    }
}

// Atomically swap URLs at runtime (e.g., Firebase Remote Config)
UrlAdsSdk.updateUrls(["https://promo.example.com/holiday-campaign"])
UrlAdsSdk.updateSources(remoteStructuredItems)
```

</details>

---

## Load, Show & Click Behavior

| Situation | What the SDK does |
|---|---|
| `load()` is called while another load is running | Joins the running load; every pending callback receives the same result on the main thread. |
| Web/image preflight fails or affiliate host cannot resolve | Tries the next non-repeated candidate up to `maxFallbackAttempts`. Returns `.networkUnavailable` when every attempt failed due to network/DNS. |
| Presented on iPad (`>= 600×600`) | Frames the interstitial in a centered `600pt` rounded modal over a dimmed scrim instead of edge-to-edge full screen. |
| `WKWebView` stalls while loading | A 3-second escape hatch unlocks the close button automatically; fatal render errors unlock close immediately at `0s`. |
| User taps an affiliate card outside its CTA button | Nothing opens and `onAdClicked` is not called. Mini-games react to taps, and links inside TikTok's player trigger click callbacks. |
| User taps the CTA button on an affiliate card | Opens the external app/browser unless the item sets its own `clickBehavior` or the global value is `.callbackOnly`. Global `.inAppWebView` does not apply to affiliate cards. |

---

## Configuration Summary (`UrlAdsConfig.Builder`)

| Option | Default | Range / Behavior |
|---|---|---|
| `adSources` / `urls` | `[]` | Sanitized on ingestion; invalid schemes or disallowed domains are dropped safely. |
| `rotationStrategy` | `.sequential` | `.sequential`, `.random` (non-repeating when size > 1), `.weighted` (`weight >= 1`). |
| `defaultCloseDelaySeconds` | `3` | Clamped to **`0...5`s** per Better Ads Standards. Error screens unlock at `0s`. |
| `loadTimeoutMillis` | `10_000` | Clamped to `3_000...30_000` ms. |
| `maxFallbackAttempts` | `2` | Clamped to `0...5`. Never retries an already-failed candidate in the same load cycle. |
| `cooldownSeconds` | `0` | Clamped `>= 0`. Enforced via monotonic `UrlAdsClock`. |
| `maxImpressionsPerSession` | `nil` | Max impressions per session (`nil` or `<= 0` = unlimited). |
| `clickBehavior` | `.externalBrowser` | `.externalBrowser`, `.inAppWebView`, or `.callbackOnly`. |
| `allowHttp` | `false` | Strict HTTPS-only by default. Never enable `true` in production releases. |
| `allowedDomains` | `[]` | Dot-boundary allowlist enforced across ingestion, redirects, and clicks (or use `AffiliatePlatform.allDomains`). |
| `blockedDomains` | `[]` | Denylist always taking precedence over `allowedDomains`. |
| `enableDebugLogging` | `false` | Logs query-redacted URLs only (`UrlSanitizer.redactForLogging`). |

> See the full searchable API reference (`UrlAdItem`, `AffiliateMetadata`, all 12 `AffiliatePlatform` cases, all 10 `UrlAdErrorCode` codes, and SDK methods) at **[amirisback.github.io/frogo-url-ads-ios/#api-reference](https://amirisback.github.io/frogo-url-ads-ios/#api-reference)**.

---

## Production Best Practices (DO / DON'T)

| Area | DO | DON'T |
|---|---|---|
| **Lifecycle & Memory** | Initialize once in `AppDelegate` / `App.init()`; preload early; call `destroy()` in `deinit` or SwiftUI `.onDisappear`. | Retain strong `self` in callbacks, call `show(from:)` on dismissing VCs, or skip `destroy()`. |
| **Security Hardening** | Keep `allowHttp = false`, pin `allowedDomains` / `AffiliatePlatform.allDomains`, rely on built-in TLS cancel & download blocking. | Ship `allowHttp = true` in release, weaken SSL trust checks, or expose private commission columns. |
| **Better Ads & UX** | Show only at natural pauses (level complete, task finish), set `cooldownSeconds >= 60` + `maxImpressionsPerSession`, keep `0–5s` close delay. | Trigger interstitials on cold launch, ambush routine taps, or obscure the `Ad` badge / `48pt` close button. |
| **Fallback Resilience** | Provide multiple ranked URLs (`maxFallbackAttempts = 2...3`) and continue user flow seamlessly on load/show errors. | Block navigation waiting on network probes or retry `load()` in a tight error loop. |

---

## App Store Privacy & Data Safety Notes

| Privacy Category | Core SDK (`FrogoUrlAds`) | Host Developer Responsibility |
|---|---|---|
| **Data sent to Frogobox** | **None** (zero analytics/telemetry endpoints) | None |
| **IDFA / ATT** | **Not accessed** (does not import `AdSupport` or `AppTrackingTransparency`) | Only prompt ATT if another SDK in your app tracks users |
| **Data sent to other servers** | Standard HTTP(S) requests to your ad URLs, media CDNs, OG pages (not YouTube, Tokopedia, or TikTok pages), and TikTok's official Embed Player | Review and declare data practices of pages you control and third parties your ads load |
| **Cookies & storage** | Ephemeral cookie-less `URLSession` and `WKWebsiteDataStore.nonPersistent()` | No persistent cookies stored across sessions by the SDK |
| **Logs** | Query parameters and fragments redacted automatically | Keep `enableDebugLogging = false` in production if preferred |

---

## Module Map (Android -> iOS)

| Android (`com.frogobox.urlads`) | iOS (`FrogoUrlAds`) |
|---|---|
| `UrlAdsSdk`, `UrlInterstitialAd`, `AffiliateCsvParser` | `Sources/FrogoUrlAds/API/` |
| `UrlAdsConfig`, `UrlAdItem`, `AffiliatePlatform`, `AffiliateMetadata`, `UrlAdError` | `Sources/FrogoUrlAds/Model/` |
| `UrlSanitizer`, `ExternalUrlLauncher`, `WebViewSecurityConfig`, `UrlAdsLogger` | `Sources/FrogoUrlAds/Internal/Security/` |
| `AdRotationEngine`, `FallbackLoadCoordinator`, `FrequencyCapManager`, `HttpPreflightProber`, `OpenGraphMetadataFetcher`, `HostResolver`, `UrlAdsClock` | `Sources/FrogoUrlAds/Internal/Engine/` |
| `InterstitialSessionRegistry`, `MainThreadDispatcher`, `UrlAdsRuntime`, `ViewControllerStateGuard` | `Sources/FrogoUrlAds/Internal/Lifecycle/` |
| `UrlInterstitialActivity`, `HardenedWebViewController`, `CountdownCloseView`, `AffiliateCardView`, `ShopeeVariantRenderer`, `PlayStoreVariantRenderer`, `SocialCreatorVariantRenderer`, `TikTokVideoCardRenderer`, `TikTokEmbedPlayer`, `PlayableMiniGameViews`, `SafeImageLoader`, `ImageHtmlWrapper` | `Sources/FrogoUrlAds/Internal/UI/` |
| Compose helper | `Sources/FrogoUrlAds/SwiftUI/UrlInterstitialAdController.swift` |
| Sample QA Playground & CSV | `Examples/UrlAdsPlayground/` |
| Unit tests (4 files, 22 XCTest cases) | `Tests/FrogoUrlAdsTests/` |

---

## Sample Playground (`Examples/UrlAdsPlayground/`)

Drop `UrlAdsPlaygroundView.swift` and `shopee_affiliate_sample.csv` into an Xcode iOS App target depending on `FrogoUrlAds` to test the **4 built-in QA presets** and live event console:

1. **`Tokopedia & TikTok (6)`** — Tokopedia product/store, TikTok profile/product/affiliate, and official TikTok Video Embed Player.
2. **`Play Store`** — Google Play promo card with OpenGraph icon, description & screenshot prefetching.
3. **`Social & Creator (5)`** — Cycles YouTube video/channel, Instagram, X, and Lynk.id cards.
4. **`Security Mix (1/4 valid)`** — Proves `UrlSanitizer` drops `http://`, `javascript:`, and `file:///` down to `1/4`.

---

## Verification Notice & Tests

This rewrite was authored on Windows without a macOS/Xcode/Swift toolchain. Run the **22 XCTest cases** across 4 suites on macOS (or via [`.github/workflows/ios-ci.yml`](.github/workflows/ios-ci.yml)):

```bash
xcodebuild test \
  -scheme FrogoUrlAds \
  -destination 'platform=iOS Simulator,name=iPhone 15,OS=latest' \
  -enableCodeCoverage YES \
  CODE_SIGNING_ALLOWED=NO
```

---

## Privacy Policy, Security & License

- **Documentation Portal:** [https://amirisback.github.io/frogo-url-ads-ios/](https://amirisback.github.io/frogo-url-ads-ios/)
- **Android SDK:** [frogo-url-ads-android](https://github.com/amirisback/frogo-url-ads-android)
- **Privacy Policy:** [PRIVACY-POLICY.md](PRIVACY-POLICY.md)
- **Security Policy:** [SECURITY.md](SECURITY.md)
- **License:** [LICENSE](LICENSE)
