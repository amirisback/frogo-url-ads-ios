import Foundation
#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Exact color palette matching `urlads_colors.xml` from `frogo-url-ads-android`.
internal enum UrlAdsColors {
    static let backdropCanvas = UIColor(argb: 0xFF0B0D12)
    static let tabletDimScrim = UIColor(argb: 0xCC07090D)
    static let scrimTopStart = UIColor(argb: 0xB80B0D12)
    static let scrimTopMid = UIColor(argb: 0x590B0D12)
    static let scrimTransparent = UIColor(argb: 0x000B0D12)
    static let pillSurface = UIColor(argb: 0xCC111318)
    static let pillBorder = UIColor(argb: 0x33FFFFFF)
    static let closeSurface = UIColor(argb: 0xE6111318)
    static let closeSurfacePressed = UIColor(argb: 0xFF232732)
    static let closeBorder = UIColor(argb: 0x4DFFFFFF)
    static let onDarkPrimary = UIColor(argb: 0xFFFFFFFF)
    static let onDarkSecondary = UIColor(argb: 0xB8FFFFFF)
    static let countdownTrack = UIColor(argb: 0x3DFFFFFF)
    static let ctaDockSurface = UIColor(argb: 0xEB111318)
    static let ctaDockBorder = UIColor(argb: 0x29FFFFFF)
    static let ctaButtonBg = UIColor(argb: 0xFFFFFFFF)
    static let ctaButtonBgPressed = UIColor(argb: 0xFFE2E8F0)
    static let ctaButtonText = UIColor(argb: 0xFF0B0D12)
    static let errorSurface = UIColor(argb: 0xFF181B22)
    static let affiliateCardSurface = UIColor(argb: 0xE611141B)
    static let affiliateCardBorder = UIColor(argb: 0x2EFFFFFF)
    static let affiliateGlassSurface = UIColor(argb: 0xCC10131A)
    static let affiliateSheetSurface = UIColor(argb: 0xEB0E1117)
    static let affiliateChipBg = UIColor(argb: 0x1FFFFFFF)
    static let affiliateOverlayPill = UIColor(argb: 0xB80B0D12)
    static let affiliateFrameBorder = UIColor(argb: 0x3DFFFFFF)
    static let ambientTint = UIColor(argb: 0xBF0B0D12)

    static let shopeeAccent = UIColor(argb: 0xFFEE4D2D)
    static let shopeeAccentEnd = UIColor(argb: 0xFFFF7337)
    static let shopeePressed = UIColor(argb: 0xFFD73211)
    static let shopeeTint = UIColor(argb: 0x33EE4D2D)
    static let shopeeHeroStart = UIColor(argb: 0xFF24100D)
    static let shopeeHeroEnd = UIColor(argb: 0xFF5A1D12)

    static let tiktokAccent = UIColor(argb: 0xFFFE2C55)
    static let tiktokAccentEnd = UIColor(argb: 0xFFFF5C7C)
    static let tiktokPressed = UIColor(argb: 0xFFE01B43)
    static let tiktokTint = UIColor(argb: 0x33FE2C55)
    static let tiktokHeroStart = UIColor(argb: 0xFF111520)
    static let tiktokHeroEnd = UIColor(argb: 0xFF3B1525)
    static let tiktokCyan = UIColor(argb: 0xFF25F4EE)

    static let tokopediaAccent = UIColor(argb: 0xFF02852F)
    static let tokopediaAccentEnd = UIColor(argb: 0xFF00AA5B)
    static let tokopediaPressed = UIColor(argb: 0xFF026B26)
    static let tokopediaTint = UIColor(argb: 0x3300AA5B)
    static let tokopediaHeroStart = UIColor(argb: 0xFF07190F)
    static let tokopediaHeroEnd = UIColor(argb: 0xFF0F4527)

    static let playstoreAccent = UIColor(argb: 0xFF01875F)
    static let playstoreAccentEnd = UIColor(argb: 0xFF00B27A)
    static let playstorePressed = UIColor(argb: 0xFF016E4D)
    static let playstoreTint = UIColor(argb: 0x3301875F)
    static let playstoreHeroStart = UIColor(argb: 0xFF081C15)
    static let playstoreHeroEnd = UIColor(argb: 0xFF124534)

    static let youtubeAccent = UIColor(argb: 0xFFFF0033)
    static let youtubeAccentEnd = UIColor(argb: 0xFFFF3B5C)
    static let youtubePressed = UIColor(argb: 0xFFCC0029)
    static let youtubeTint = UIColor(argb: 0x38FF0033)
    static let youtubeHeroStart = UIColor(argb: 0xFF1C080C)
    static let youtubeHeroEnd = UIColor(argb: 0xFF4A101B)

    static let instagramAccent = UIColor(argb: 0xFFE1306C)
    static let instagramAccentEnd = UIColor(argb: 0xFFF77737)
    static let instagramPurple = UIColor(argb: 0xFF833AB4)
    static let instagramPressed = UIColor(argb: 0xFFC12058)
    static let instagramTint = UIColor(argb: 0x38E1306C)
    static let instagramHeroStart = UIColor(argb: 0xFF1A0B1E)
    static let instagramHeroEnd = UIColor(argb: 0xFF4A153B)

    static let xAccent = UIColor(argb: 0xFFFFFFFF)
    static let xAccentEnd = UIColor(argb: 0xFFE5E9F0)
    static let xPressed = UIColor(argb: 0xFFD0D7E2)
    static let xTint = UIColor(argb: 0x28FFFFFF)
    static let xHeroStart = UIColor(argb: 0xFF090B0E)
    static let xHeroEnd = UIColor(argb: 0xFF1D222B)

    static let lynkidAccent = UIColor(argb: 0xFF059669)
    static let lynkidAccentEnd = UIColor(argb: 0xFF34D399)
    static let lynkidPressed = UIColor(argb: 0xFF047857)
    static let lynkidTint = UIColor(argb: 0x3810B981)
    static let lynkidHeroStart = UIColor(argb: 0xFF071A15)
    static let lynkidHeroEnd = UIColor(argb: 0xFF103F31)

    static let otherHeroStart = UIColor(argb: 0xFF151B26)
    static let otherHeroEnd = UIColor(argb: 0xFF293548)
}

internal extension UIColor {
    convenience init(argb: UInt32) {
        let a = CGFloat((argb >> 24) & 0xFF) / 255.0
        let r = CGFloat((argb >> 16) & 0xFF) / 255.0
        let g = CGFloat((argb >> 8) & 0xFF) / 255.0
        let b = CGFloat(argb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: a)
    }
}
#endif

/// Default UI strings matching `urlads_strings.xml` from `frogo-url-ads-android`.
internal enum UrlAdsStrings {
    static let badgeLabel = "Ad"
    static let loadingMessage = "Loading ad…"
    static let errorTitle = "Ad content unavailable"
    static let errorSubtitle = "This ad could not be displayed right now."
    static let actionClose = "Close"
    static let cdCloseAd = "Close ad"
    static let cdAdBadge = "Advertisement"

    static func cdCountdownSeconds(_ seconds: Int) -> String {
        seconds == 1
            ? "Ad can be closed in 1 second"
            : "Ad can be closed in \(seconds) seconds"
    }

    static func affiliateSoldFormat(_ sold: String) -> String { "Terjual \(sold)" }
    static func affiliateCtaFormat(_ cta: String) -> String { "\(cta)  →" }
    static func affiliateMetaBulletFormat(_ first: String, _ second: String) -> String { "\(first) • \(second)" }
    static let affiliateDefaultTitle = "Rekomendasi Produk Pilihan"
    static let affiliateLoadingMedia = "Memuat tampilan…"
    static let tiktokVideoCta = "Tonton di TikTok"
    static let socialYoutubeChannelCta = "Subscribe di YouTube"
    static let socialYoutubeVideoTag = "VIDEO YOUTUBE"
    static let socialYoutubeChannelTag = "CHANNEL YOUTUBE"
    static let socialTiktokTag = "AKUN TIKTOK"
    static let socialInstagramTag = "AKUN INSTAGRAM"
    static let socialXTag = "AKUN X"
    static let socialLynkidTag = "LYNK.ID"
    static let socialDefaultBioYoutube = "Tonton video dan update terbaru langsung di YouTube"
    static let socialDefaultBioTiktok = "Lihat video pendek dan konten terbaru langsung di TikTok"
    static let socialDefaultBioTokopediaStore = "Lihat semua produk dan promo toko ini di Tokopedia"
    static let socialDefaultBioInstagram = "Ikuti postingan, Reels, dan update terbaru di Instagram"
    static let socialDefaultBioX = "Ikuti update, thread, dan berita terbaru langsung di X"
    static let socialDefaultBioLynkid = "Temukan semua tautan, produk digital, dan penawaran pilihan"

    static let playableScratchPrompt = "Gosok layar untuk lihat produk!"
    static func playableScratchProgress(_ pct: Int) -> String { "Terbuka \(pct)% — lanjut gosok!" }
    static let playableScratchUnlocked = "✨ Produk terbuka!"
    static let playableScratchRevealAll = "Buka Semua"
    static let playableGiftPrompt = "Ketuk 1 kotak untuk lihat produk!"
    static let playableGiftUnlocked = "🎉 Produk terbuka!"
    static let playableGiftBoxLabel = "Pilih"
    static func playableRhythmPrompt(_ score: Int, _ goal: Int) -> String { "Ketuk ubin menyala! Skor \(score)/\(goal)" }
    static let playableRhythmWin = "🎉 Skor sempurna! Lanjut main versi penuh"
    static let playableRhythmTap = "TAP!"
    static func playableDeckHint(_ current: Int, _ total: Int) -> String { "Geser / ketuk kartu untuk preview (\(current)/\(total))" }
    static func playableLikePrompt(_ count: Int, _ goal: Int) -> String { "Ketuk layar untuk dukung! \(count)/\(goal)" }
    static let playableLikeDone = "✨ Terima kasih! Kunjungi sekarang"
    static let playablePollQuestion = "Tertarik dengan konten ini?"
    static let playablePollOptA = "🔥 Suka Banget!"
    static let playablePollOptB = "👀 Penasaran!"
    static let playablePollThanks = "Terima kasih!"
}
