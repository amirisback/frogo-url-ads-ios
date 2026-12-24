#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI
import FrogoUrlAds

/// Minimal SwiftUI playground mirroring the 9 QA presets from `:app` on Android.
/// Drop into an Xcode iOS App target that depends on the `FrogoUrlAds` Swift Package.
public struct UrlAdsPlaygroundView: View {
    @StateObject private var adController = UrlInterstitialAdController()
    @State private var eventLog: [String] = []
    @State private var activePreset: String = "Tokopedia & TikTok (6)"

    public init() {
        if !UrlAdsSdk.isInitialized {
            UrlAdsSdk.initialize { builder in
                builder.adSources = Self.tokopediaAndTikTokPreset
                builder.rotationStrategy = .sequential
                builder.defaultCloseDelaySeconds = 3
                builder.allowedDomains = AffiliatePlatform.allDomains
                builder.allowHttp = false
                builder.enableDebugLogging = true
            }
        }
    }

    public var body: some View {
        NavigationView {
            List {
                Section("Status") {
                    LabeledContent("Active Preset", value: activePreset)
                    LabeledContent("Pool Size", value: "\(UrlAdsSdk.activeSourceCount)")
                    LabeledContent("Session Impressions", value: "\(UrlAdsSdk.sessionImpressionCount)")
                    LabeledContent("Ad Ready", value: adController.isReady ? "YES" : "NO")
                }

                Section("Actions") {
                    Button("Load Interstitial") {
                        adController.load(
                            onLoaded: { item in log("Loaded: \(item.id) (\(item.url))") },
                            onFailed: { error in log("Load Failed: \(error.code.rawValue) - \(error.message)") }
                        )
                    }
                    Button("Show Interstitial") {
                        adController.show(
                            onShowed: { item in log("Showed: \(item.id)") },
                            onClicked: { item, url in log("Clicked: \(item.id) -> \(url)") },
                            onDismissed: { item in log("Dismissed: \(item.id)") },
                            onError: { _, error in log("Show Error: \(error.code.rawValue) - \(error.message)") }
                        )
                    }
                    .disabled(!adController.isReady)

                    Button("Reset Frequency Cap") {
                        UrlAdsSdk.resetSessionFrequencyCap()
                        log("Frequency cap reset")
                    }
                }

                Section("QA Presets") {
                    Button("Tokopedia & TikTok (6)") {
                        applyPreset("Tokopedia & TikTok (6)", items: Self.tokopediaAndTikTokPreset)
                    }
                    Button("Play Store") {
                        applyPreset("Play Store", items: Self.playStorePreset)
                    }
                    Button("Social & Creator (5)") {
                        applyPreset("Social & Creator (5)", items: Self.socialPreset)
                    }
                    Button("Security Mix (1/4 valid)") {
                        applyPreset("Security Mix", items: Self.securityMixPreset)
                    }
                }

                Section("Event Console") {
                    if eventLog.isEmpty {
                        Text("No events yet").foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(eventLog.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.caption.monospaced())
                        }
                    }
                }
            }
            .navigationTitle("Frogo URL Ads")
        }
        .onDisappear {
            adController.destroy()
        }
    }

    private func applyPreset(_ name: String, items: [UrlAdItem]) {
        activePreset = name
        UrlAdsSdk.updateSources(items)
        log("Preset '\(name)' applied (pool \(UrlAdsSdk.activeSourceCount)/\(items.count))")
    }

    private func log(_ message: String) {
        eventLog.insert(message, at: 0)
    }

    private static let tokopediaAndTikTokPreset: [UrlAdItem] = [
        UrlAdItem(url: "https://www.tokopedia.com/tokosaya/kaos-polos", title: "Kaos Polos Hitam"),
        UrlAdItem(url: "https://www.tokopedia.com/tokosaya", title: "Toko Saya"),
        UrlAdItem(url: "https://www.tiktok.com/@tokosaya", title: "@tokosaya"),
        UrlAdItem(url: "https://shop-id.tokopedia.com/pdp/kaos-polos/12345", title: "Kaos TikTok Shop"),
        UrlAdItem(url: "https://vt.tiktok.com/ZSxxxx/", title: "TikTok Affiliate"),
        UrlAdItem(
            url: "https://www.tiktok.com/@scout2015/video/6718335390845095173",
            title: "TikTok Video Embed"
        )
    ]

    private static let playStorePreset: [UrlAdItem] = [
        UrlAdItem(
            url: "https://play.google.com/store/apps/details?id=com.cocopocinki.piano.tiles.game.beatpulsetilepianorhythm",
            title: "Beat Pulse Tile",
            affiliate: AffiliateMetadata(platform: .playStore, price: "Gratis")
        )
    ]

    private static let socialPreset: [UrlAdItem] = [
        UrlAdItem(url: "https://www.youtube.com/watch?v=dQw4w9WgXcQ", title: "YouTube Video"),
        UrlAdItem(url: "https://www.youtube.com/@GoogleDevelopers", title: "Google Developers"),
        UrlAdItem(url: "https://www.instagram.com/frogobox/", title: "Frogobox IG"),
        UrlAdItem(url: "https://x.com/android", title: "Android on X"),
        UrlAdItem(url: "https://lynk.id/frogobox", title: "Frogobox Lynk.id")
    ]

    private static let securityMixPreset: [UrlAdItem] = [
        UrlAdItem(url: "https://www.tokopedia.com/tokosaya/kaos-polos", title: "Valid HTTPS"),
        UrlAdItem(url: "http://insecure.example.com/ad", title: "Blocked HTTP"),
        UrlAdItem(url: "javascript:alert(1)", title: "Blocked JS"),
        UrlAdItem(url: "file:///etc/hosts", title: "Blocked File")
    ]
}
#endif
