# Frogo URL Ads iOS (`FrogoUrlAds`)

Zero-tracking, security-hardened **iOS Swift Package (SPM)** rewrite of [`frogo-url-ads-android`](https://github.com/amirisback/frogo-url-ads-android).

Supports hardened `WKWebView` landing pages, direct dark-stage images, **15 native affiliate card variants** across 3 families (editorial + playable mini-games), and **TikTok videos** in TikTok's official Embed Player — with **zero third-party dependencies**.

## Requirements

- **iOS 15.0+**
- **Swift 5.9+** / **Xcode 15+**
- Frameworks used: `Foundation`, `UIKit`, `WebKit`, `AVFoundation`, `ImageIO`, `SwiftUI` (no external packages)

## Installation (Swift Package Manager)

Add `frogo-url-ads-ios` in Xcode (`File -> Add Package Dependencies...`) or inside `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/amirisback/frogo-url-ads-ios.git", from: "1.0.0")
]
```

## Quick Start

### 1. Initialize once at app startup

```swift
import FrogoUrlAds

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
```

### 2. UIKit Lifecycle (`load` -> `isReady` -> `show` -> `destroy`)

```swift
let interstitial = UrlInterstitialAd()

interstitial.load(
    onLoaded: { item in
        if interstitial.isReady {
            interstitial.show(
                from: viewController,
                onDismissed: { _ in continueFlow() },
                onError: { _, _ in continueFlow() }
            )
        }
    },
    onFailed: { error in
        continueFlow()
    }
)

// On teardown:
interstitial.destroy()
```

### 3. SwiftUI Integration

```swift
import SwiftUI
import FrogoUrlAds

struct ResultView: View {
    @StateObject private var ad = UrlInterstitialAdController()

    var body: some View {
        Button("Continue") {
            if ad.isReady {
                ad.show(onDismissed: { _ in /* next */ })
            }
        }
        .onAppear { ad.load() }
        .onDisappear { ad.destroy() }
    }
}
```

### 4. Affiliate CSV Import & Share-Sheet Text

```swift
let items = AffiliateCsvParser.parse(data: csvData, defaultPlatform: .shopee)
UrlAdsSdk.updateSources(items)

if let shared = UrlAdItem.fromSharedText("Kaos Polos Hitam https://vt.tokopedia.com/t/ZSxxxx/") {
    UrlAdsSdk.updateSources([shared])
}
```

## Module Map (Android -> iOS)

| Android (`com.frogobox.urlads`) | iOS (`FrogoUrlAds`) |
|---|---|
| `UrlAdsSdk`, `UrlInterstitialAd`, `AffiliateCsvParser` | `Sources/FrogoUrlAds/API/` |
| `UrlAdsConfig`, `UrlAdItem`, `AffiliatePlatform`, `AffiliateMetadata`, `UrlAdError` | `Sources/FrogoUrlAds/Model/` |
| `UrlSanitizer`, `ExternalUrlLauncher`, `WebViewSecurityConfig`, `UrlAdsLogger` | `Sources/FrogoUrlAds/Internal/Security/` |
| `AdRotationEngine`, `FallbackLoadCoordinator`, `FrequencyCapManager`, `HttpPreflightProber`, `OpenGraphMetadataFetcher`, `HostResolver`, `UrlAdsClock` | `Sources/FrogoUrlAds/Internal/Engine/` |
| `InterstitialSessionRegistry`, `MainThreadDispatcher`, `UrlAdsRuntime`, `ActivityStateGuard` | `Sources/FrogoUrlAds/Internal/Lifecycle/` |
| `UrlInterstitialActivity`, `HardenedWebViewController`, `CountdownCloseView`, `AffiliateCardView`, `ShopeeVariantRenderer`, `PlayStoreVariantRenderer`, `SocialCreatorVariantRenderer`, `TikTokVideoCardRenderer`, `TikTokEmbedPlayer`, `PlayableMiniGameViews`, `SafeImageLoader`, `ImageHtmlWrapper` | `Sources/FrogoUrlAds/Internal/UI/` |
| Compose helper | `Sources/FrogoUrlAds/SwiftUI/UrlInterstitialAdController.swift` |

## Security Guarantees

- HTTPS-only by default (`allowHttp = false`).
- Strict dot-boundary `allowedDomains` / `blockedDomains` matching enforced on ingestion, redirect hops (`<= 5`), OpenGraph fetches (`<= 3`), image loads (`<= 3`), and external clicks.
- Non-persistent `WKWebsiteDataStore`, zero `WKScriptMessageHandler` bridges, popup/JS dialog blocking, strict TLS challenge cancellation (`cancelAuthenticationChallenge`), and drive-by App Store / Play Store redirect blocking.
- Executable/archive/profile download blocking (`.apk`, `.ipa`, `.mobileconfig`, `.zip`, `.exe`, etc.).
- Never fetches YouTube, Tokopedia, or TikTok pages for OpenGraph scraping.

## Verification Notice

This rewrite was authored on Windows without a macOS/Xcode/Swift toolchain. Run `xcodebuild test -scheme FrogoUrlAds -destination 'platform=iOS Simulator,name=iPhone 15,OS=latest'` on macOS (or via the included `.github/workflows/ios-ci.yml`) to compile and execute the XCTest suite.

## License

Apache License 2.0 — see [LICENSE](LICENSE).
