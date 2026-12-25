# Frogo URL Ads iOS (`FrogoUrlAds`)

[![iOS CI](https://github.com/amirisback/frogo-url-ads-ios/actions/workflows/ios-ci.yml/badge.svg)](https://github.com/amirisback/frogo-url-ads-ios/actions/workflows/ios-ci.yml)
[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-0b6bcb)](https://amirisback.github.io/frogo-url-ads-ios/)
[![iOS 15+](https://img.shields.io/badge/iOS-15.0%2B-000000?logo=apple)](https://developer.apple.com/ios/)
[![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)](https://swift.org)
[![SPM](https://img.shields.io/badge/SPM-compatible-brightgreen)](Package.swift)
[![Zero Dependencies](https://img.shields.io/badge/dependencies-0-success)](Package.swift)
[![License](https://img.shields.io/badge/license-Apache%202.0-blue)](LICENSE)

Zero-tracking, security-hardened **iOS Swift Package (SPM)** rewrite of [`frogo-url-ads-android`](https://github.com/amirisback/frogo-url-ads-android).

Render hardened `WKWebView` landing pages, dark-stage direct images, **15 native affiliate & creator card variants** (including 6 playable mini-games), and **TikTok videos** via TikTok's official Embed Player — with **zero external dependencies**.

> **Full Documentation:** [https://amirisback.github.io/frogo-url-ads-ios/](https://amirisback.github.io/frogo-url-ads-ios/) (source in [`docs/`](docs/))

---

## Features

- **Zero external packages** — built purely with Apple system frameworks (`Foundation`, `UIKit`, `WebKit`, `AVFoundation`, `ImageIO`, `SwiftUI`).
- **AdMob-like interstitial lifecycle** — `load()` -> `isReady` -> `show(from:)` -> `destroy()` for UIKit, `UrlInterstitialAdController` for SwiftUI, and `async throws` support.
- **12 supported platforms** with automatic strict dot-boundary URL detection, brand palettes, default Indonesian CTAs, and domain allowlist presets (`AffiliatePlatform.allDomains`).
- **15 native card variants** across 3 families (3 editorial + 2 playable mini-games per family), picked with non-repeating randomization:
  - **Marketplace / Shopee** — `fullbleedScrim`, `floatingGlassCard`, `splitDockCompact`, `playableScratchReveal`, `playableGiftPicker`
  - **Google Play Store** — `ambientCenterIcon`, `playStoreListing`, `emeraldAccentCard`, `playableTapRhythm`, `playableTrySlider`
  - **Social & Creator** — `spotlightCreatorHero`, `floatingCreatorCard`, `creatorShowcaseSheet`, `playableLikeBurst`, `playableQuizPoll`
- **Official TikTok Embed Player** — plays full `tiktok.com/@user/video/{id}` links via `https://www.tiktok.com/player/v1/{id}` inside a sandboxed `WKWebView` iframe (muted autoplay loop) without scraping TikTok pages.
- **Zero-dependency RFC-4180 CSV parser** (`AffiliateCsvParser`) — parses Shopee Affiliate & TikTok Shop exports (handles BOM, quoted commas, NBSP, Indonesian/English headers) while intentionally ignoring commission columns.
- **Share-sheet text helper** (`UrlAdItem.fromSharedText(_:)`) — extracts URL and title from copied marketplace/social share text.
- **Smart rotation, fallback & frequency capping** — `.sequential`, `.random` (non-repeating), and `.weighted` rotation, automatic host/preflight fallback retries, session impression cap, and monotonic-clock cooldown.
- **Adaptive layout** — edge-to-edge full-screen on iPhone (respects safe-area insets & compact landscape), centered 600pt rounded modal frame on iPad (`>= 600x600`).
- **Strict security hardening** — HTTPS-only default, strict domain allowlist/blocklist, non-persistent `WKWebsiteDataStore`, no `WKScriptMessageHandler` bridges, strict TLS rejection, popup/JS dialog blocking, executable download blocking, and URL redaction in logs.

---

## Requirements

| Requirement | Minimum |
|---|---|
| iOS | **15.0+** |
| Swift | **5.9+** |
| Xcode | **15.0+** |
| External Dependencies | **None** |
| System Frameworks | `Foundation`, `UIKit`, `WebKit`, `AVFoundation`, `ImageIO`, `SwiftUI` |

---

## Installation (Swift Package Manager)

### Xcode

1. Open your project in Xcode.
2. Go to **File -> Add Package Dependencies...**
3. Enter `https://github.com/amirisback/frogo-url-ads-ios.git`.
4. Choose a version rule (e.g. **Up to Next Major Version** from `1.0.0`) and add `FrogoUrlAds` to your app target.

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

---

## Quick Start

### 1. Initialize once at app startup

Call `UrlAdsSdk.initialize` in `AppDelegate.application(_:didFinishLaunchingWithOptions:)` or SwiftUI `App.init()`:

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
    builder.defaultCloseDelaySeconds = 3   // Clamped to 0...5s (Better Ads)
    builder.loadTimeoutMillis = 10_000     // Clamped to 3_000...30_000ms
    builder.maxFallbackAttempts = 2        // Clamped to 0...5
    builder.cooldownSeconds = 60           // Clamped to >= 0
    builder.maxImpressionsPerSession = 5   // <= 0 becomes unlimited (nil)
    builder.allowHttp = false
    builder.allowedDomains = ["example.com", "play.google.com"]
    // Or allow all built-in affiliate/creator domains:
    // builder.allowedDomains = AffiliatePlatform.allDomains
    builder.blockedDomains = ["tracker.example.com"]
    builder.enableDebugLogging = true
}
```

### 2. UIKit Lifecycle (`load` -> `isReady` -> `show` -> `destroy`)

```swift
import UIKit
import FrogoUrlAds

final class ResultViewController: UIViewController {
    private let interstitial = UrlInterstitialAd()

    override func viewDidLoad() {
        super.viewDidLoad()
        interstitial.load(
            onLoaded: { [weak self] item in
                guard let self, self.interstitial.isReady else { return }
                self.interstitial.show(
                    from: self,
                    onShowed: { item in print("Showed: \(item.id)") },
                    onClicked: { item, target in print("Clicked: \(item.id) -> \(target)") },
                    onDismissed: { _ in self.continueFlow() },
                    onError: { _, error in
                        print("Show error: \(error.code.rawValue) - \(error.message)")
                        self.continueFlow()
                    }
                )
            },
            onFailed: { [weak self] error in
                print("Load error: \(error.code.rawValue) - \(error.message)")
                self?.continueFlow()
            }
        )
    }

    deinit {
        interstitial.destroy()
    }

    private func continueFlow() { /* navigate next */ }
}
```

You can also use `async/await` for loading:

```swift
do {
    let item = try await interstitial.load()
    if interstitial.isReady {
        interstitial.show(from: viewController, onDismissed: { _ in continueFlow() })
    }
} catch let error as UrlAdError {
    print("\(error.code.rawValue): \(error.message)")
}
```

Or implement `UrlInterstitialListener` / subclass `SimpleUrlInterstitialListener` for delegate-style callbacks.

### 3. SwiftUI Integration

```swift
import SwiftUI
import FrogoUrlAds

struct ResultView: View {
    @StateObject private var ad = UrlInterstitialAdController()

    var body: some View {
        Button("Continue") {
            if ad.isReady {
                ad.show(
                    onClicked: { item, url in print("Clicked \(item.id): \(url)") },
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

### 4. Affiliate CSV Import & Share-Sheet Text

```swift
// Import Shopee Affiliate or TikTok Shop CSV exports
let items = AffiliateCsvParser.parse(data: csvData, defaultPlatform: .shopee)
UrlAdsSdk.updateSources(items)

// Parse share-sheet text copied from Tokopedia / TikTok / Shopee
if let shared = UrlAdItem.fromSharedText("Kaos Polos Hitam https://vt.tokopedia.com/t/ZSxxxx/") {
    UrlAdsSdk.updateSources([shared])
}
```

Commission columns (`Komisi`, `Komisi hingga`, `Commission`) are ignored automatically so private publisher earnings never leak into runtime ad metadata or debug summaries.

A ready-to-use SwiftUI QA playground and sample CSV are included in [`Examples/UrlAdsPlayground/`](Examples/UrlAdsPlayground/).

---

## Configuration Reference (`UrlAdsConfig.Builder`)

| Property | Type | Default | Constraint / Notes |
|---|---|---|---|
| `adSources` | `[UrlAdItem]` | `[]` | Merged with `urls` on `build()` |
| `urls` | `[String]` | `[]` | Converted via `UrlAdItem.fromUrl` |
| `rotationStrategy` | `RotationStrategy` | `.sequential` | `.sequential`, `.random`, `.weighted` |
| `defaultCloseDelaySeconds` | `Int` | `3` | Clamped to `0...5` seconds |
| `loadTimeoutMillis` | `Int64` | `10_000` | Clamped to `3_000...30_000` ms |
| `maxFallbackAttempts` | `Int` | `2` | Clamped to `0...5` retries |
| `cooldownSeconds` | `Int` | `0` | Clamped to `>= 0` |
| `maxImpressionsPerSession` | `Int?` | `nil` | Values `<= 0` normalize to `nil` (unlimited) |
| `allowHttp` | `Bool` | `false` | HTTPS-only by default |
| `clickBehavior` | `ClickBehavior` | `.externalBrowser` | `.externalBrowser`, `.inAppWebView`, `.callbackOnly` |
| `allowedDomains` | `Set<String>` | `[]` | Empty = allow any HTTPS host not in `blockedDomains` |
| `blockedDomains` | `Set<String>` | `[]` | Always takes precedence over `allowedDomains` |
| `enableDebugLogging` | `Bool` | `false` | Logs always redact query params & fragments |

### Runtime Controls (`UrlAdsSdk`)

- `UrlAdsSdk.isInitialized` — check if SDK has been configured.
- `UrlAdsSdk.updateSources(_:)` / `UrlAdsSdk.updateUrls(_:)` — atomically replace active ad pool at runtime (re-sanitized with active config).
- `UrlAdsSdk.resetSessionFrequencyCap()` — reset session impression counter and cooldown timer.
- `UrlAdsSdk.activeSourceCount` — count of valid sanitized items currently in pool.
- `UrlAdsSdk.sessionImpressionCount` — impressions shown this app session.
- `UrlAdsSdk.remainingCooldownMillis` — remaining cooldown in ms (`0` if ready).

---

## Supported Platforms (`AffiliatePlatform`)

| Case | Display Name | Default CTA | Card Family |
|---|---|---|---|
| `.shopee` | Shopee | `Beli di Shopee` | Marketplace (5 variants) |
| `.tiktok` | TikTok Shop | `Beli di TikTok Shop` | Marketplace / TikTok Embed |
| `.tiktokProduct` | TikTok Shop | `Lihat di TikTok Shop` | Marketplace (5 variants) |
| `.tokopedia` | Tokopedia | `Beli di Tokopedia` | Marketplace (5 variants) |
| `.tokopediaStore` | Toko Tokopedia | `Kunjungi Toko` | Social & Creator (5 variants) |
| `.playStore` | Google Play | `Install di Play Store` | Play Store (5 variants) |
| `.youtube` | YouTube | `Tonton di YouTube` | Social & Creator (5 variants) |
| `.tiktokAccount` | TikTok | `Ikuti di TikTok` | Social & Creator (5 variants) |
| `.instagram` | Instagram | `Ikuti di Instagram` | Social & Creator (5 variants) |
| `.x` | X | `Ikuti di X` | Social & Creator (5 variants) |
| `.lynkId` | Lynk.id | `Buka di Lynk.id` | Social & Creator (5 variants) |
| `.other` | Partner | `Lihat Produk` | Marketplace / WebView |

Use `AffiliatePlatform.allDomains` to allowlist every built-in marketplace, app store, and creator domain in one line.

---

## Error Codes (`UrlAdErrorCode`)

| Code | Meaning |
|---|---|
| `NOT_INITIALIZED` | `load()` or `show()` called before `UrlAdsSdk.initialize` |
| `EMPTY_OR_INVALID_SOURCES` | No valid ad URLs remained after security sanitization |
| `NETWORK_UNAVAILABLE` | Device offline or DNS/host resolution failed |
| `LOAD_TIMEOUT` | Preflight probe or `WKWebView` load exceeded `loadTimeoutMillis` |
| `WEB_RENDER_ERROR` | HTTP >= 400, TLS failure, blocked download/redirect, or render crash |
| `ALL_FALLBACKS_FAILED` | All fallback candidates failed during load |
| `FREQUENCY_CAPPED` | Cooldown timer active or `maxImpressionsPerSession` reached |
| `AD_NOT_READY` | `show()` called before load finished or after `destroy()` |
| `INVALID_ACTIVITY_STATE` | Host `UIViewController` not attached to window, dismissing, or presenting |
| `ALREADY_SHOWING` | Another interstitial ad is currently displayed |

---

## Security Guarantees

- **HTTPS-only by default** (`allowHttp = false`).
- **Strict input validation** — rejects control chars, protocol-relative URLs, unencoded whitespace, userinfo credentials (`https://trusted.com@evil.com`), oversized URLs (`> 2048` chars), and invalid ports.
- **Dot-boundary domain matching** — `example.com` matches `example.com` and `ads.example.com`, never `evil-example.com` or `notexample.com`. Enforced on ingestion, HTTP preflight redirects (`<= 5`), `WKWebView` redirects (`<= 5`), OpenGraph fetches (`<= 3`), image loads (`<= 3`), and external clicks.
- **Hardened `WKWebView`** — non-persistent `WKWebsiteDataStore`, zero `WKScriptMessageHandler` bridges, `javaScriptCanOpenWindowsAutomatically = false`, fraudulent website warnings enabled, JavaScript disabled for static image stage, popups and JS `alert`/`confirm`/`prompt` blocked.
- **Strict TLS** — cancels invalid server trust challenges in all build configurations.
- **Drive-by & download protection** — blocks non-gesture App Store / Play Store redirects and blocks executable/archive/profile downloads (`.apk`, `.xapk`, `.apks`, `.aab`, `.dex`, `.jar`, `.zip`, `.exe`, `.msi`, `.dmg`, `.sh`, `.bat`, `.ipa`, `.mobileconfig`).
- **Media & privacy bounds** — OpenGraph fetches stop at `</head>` (max 2 MB, +96 KB extra on Play Store for up to 6 screenshots), images are capped at 2 MB and downsampled to 1024px (byte cache max 6 MB / 16 entries), query parameters & fragments are redacted from logs, and YouTube, Tokopedia, and TikTok pages are never scraped for OpenGraph metadata.

---

## Module Map (Android -> iOS)

| Android (`com.frogobox.urlads`) | iOS (`FrogoUrlAds`) |
|---|---|
| `UrlAdsSdk`, `UrlInterstitialAd`, `AffiliateCsvParser` | `Sources/FrogoUrlAds/API/` |
| `UrlAdsConfig`, `UrlAdItem`, `AffiliatePlatform`, `AffiliateMetadata`, `AdContentType`, `ClickBehavior`, `RotationStrategy`, `UrlAdError` | `Sources/FrogoUrlAds/Model/` |
| `UrlSanitizer`, `ExternalUrlLauncher`, `WebViewSecurityConfig`, `UrlAdsLogger` | `Sources/FrogoUrlAds/Internal/Security/` |
| `AdRotationEngine`, `FallbackLoadCoordinator`, `FrequencyCapManager`, `HttpPreflightProber`, `OpenGraphMetadataFetcher`, `HostResolver`, `UrlAdsClock` | `Sources/FrogoUrlAds/Internal/Engine/` |
| `InterstitialSessionRegistry`, `MainThreadDispatcher`, `UrlAdsRuntime`, `ViewControllerStateGuard` | `Sources/FrogoUrlAds/Internal/Lifecycle/` |
| `UrlInterstitialActivity`, `HardenedWebViewController`, `CountdownCloseView`, `AffiliateCardView`, `ShopeeVariantRenderer`, `PlayStoreVariantRenderer`, `SocialCreatorVariantRenderer`, `TikTokVideoCardRenderer`, `TikTokEmbedPlayer`, `PlayableMiniGameViews`, `SafeImageLoader`, `ImageHtmlWrapper`, `UrlAdsTheme` | `Sources/FrogoUrlAds/Internal/UI/` |
| Compose helper | `Sources/FrogoUrlAds/SwiftUI/UrlInterstitialAdController.swift` |
| Playground & sample CSV | `Examples/UrlAdsPlayground/` |
| Unit tests (4 files, 22 XCTest cases) | `Tests/FrogoUrlAdsTests/` |

---

## Documentation & GitHub Pages

Complete interactive documentation (with dark/light mode, search, copyable snippets, platform catalog, error reference, and live URL/config tester) lives in [`docs/`](docs/):

- **Published site:** [https://amirisback.github.io/frogo-url-ads-ios/](https://amirisback.github.io/frogo-url-ads-ios/)
- **Deployment:** [`.github/workflows/pages.yml`](.github/workflows/pages.yml) deploys only the static docs files (`index.html`, `styles.css`, `docs.js`, `assets/`, `.nojekyll`) on push to `master` / `main`. In GitHub repository **Settings -> Pages**, choose **GitHub Actions** (or **Deploy from a branch -> `/docs`**).

---

## Testing & Verification

The package includes **22 XCTest cases** across 4 suites (`UrlSanitizerTests`, `AffiliateCsvParserTests`, `EngineAndLifecycleTests`, `OpenGraphTikTokSharedTextTests`). Run them on macOS:

```bash
xcodebuild test \
  -scheme FrogoUrlAds \
  -destination 'platform=iOS Simulator,name=iPhone 15,OS=latest' \
  -enableCodeCoverage YES \
  CODE_SIGNING_ALLOWED=NO
```

Or check [`.github/workflows/ios-ci.yml`](.github/workflows/ios-ci.yml) on GitHub Actions (`macos-14`).

---

## License

Apache License 2.0 — see [LICENSE](LICENSE).
