import Foundation

/// 5 full-screen UI variations for Shopee / marketplace affiliate interstitial ads:
/// 3 curated editorial layouts + 2 interactive playable mini-games.
internal enum ShopeeCardVariant: CaseIterable {
    case fullbleedScrim
    case floatingGlassCard
    case splitDockCompact
    case playableScratchReveal
    case playableGiftPicker
}

/// 5 full-screen UI variations for Google Play Store interstitial ads:
/// 3 curated editorial layouts + 2 interactive playable mini-games.
internal enum PlayStoreCardVariant: CaseIterable {
    case ambientCenterIcon
    case playStoreListing
    case emeraldAccentCard
    case playableTapRhythm
    case playableTrySlider
}

/// 5 full-screen UI variations for YouTube (video & channel), TikTok account,
/// Instagram account, X account, Lynk.id, and Tokopedia Store promo ads:
/// 3 editorial layouts + 2 interactive playable mini-games.
internal enum SocialCardVariant: CaseIterable {
    case spotlightCreatorHero
    case floatingCreatorCard
    case creatorShowcaseSheet
    case playableLikeBurst
    case playableQuizPoll
}

/// Thread-safe random variant picker that prevents showing the same UI variation twice in a row.
internal enum AffiliateVariantRandomizer {
    private static let lock = NSLock()
    private static var lastShopeeIndex: Int = -1
    private static var lastPlayStoreIndex: Int = -1
    private static var lastSocialIndex: Int = -1

    internal static var forcedShopeeVariantForTesting: ShopeeCardVariant?
    internal static var forcedPlayStoreVariantForTesting: PlayStoreCardVariant?
    internal static var forcedSocialVariantForTesting: SocialCardVariant?

    static func nextShopeeVariant(randomInt: (Int) -> Int = { Int.random(in: 0..<$0) }) -> ShopeeCardVariant {
        if let forced = forcedShopeeVariantForTesting { return forced }
        let values = ShopeeCardVariant.allCases
        lock.lock()
        defer { lock.unlock() }
        let nextIndex = pickNonRepeatingIndex(size: values.count, lastIndex: lastShopeeIndex, randomInt: randomInt)
        lastShopeeIndex = nextIndex
        return values[nextIndex]
    }

    static func nextPlayStoreVariant(randomInt: (Int) -> Int = { Int.random(in: 0..<$0) }) -> PlayStoreCardVariant {
        if let forced = forcedPlayStoreVariantForTesting { return forced }
        let values = PlayStoreCardVariant.allCases
        lock.lock()
        defer { lock.unlock() }
        let nextIndex = pickNonRepeatingIndex(size: values.count, lastIndex: lastPlayStoreIndex, randomInt: randomInt)
        lastPlayStoreIndex = nextIndex
        return values[nextIndex]
    }

    static func nextSocialVariant(randomInt: (Int) -> Int = { Int.random(in: 0..<$0) }) -> SocialCardVariant {
        if let forced = forcedSocialVariantForTesting { return forced }
        let values = SocialCardVariant.allCases
        lock.lock()
        defer { lock.unlock() }
        let nextIndex = pickNonRepeatingIndex(size: values.count, lastIndex: lastSocialIndex, randomInt: randomInt)
        lastSocialIndex = nextIndex
        return values[nextIndex]
    }

    internal static func resetForTesting() {
        lock.lock()
        defer { lock.unlock() }
        forcedShopeeVariantForTesting = nil
        forcedPlayStoreVariantForTesting = nil
        forcedSocialVariantForTesting = nil
        lastShopeeIndex = -1
        lastPlayStoreIndex = -1
        lastSocialIndex = -1
    }

    private static func pickNonRepeatingIndex(size: Int, lastIndex: Int, randomInt: (Int) -> Int) -> Int {
        guard size > 1 else { return 0 }
        guard lastIndex >= 0 && lastIndex < size else {
            return randomInt(size)
        }
        let offset = 1 + randomInt(size - 1)
        return (lastIndex + offset) % size
    }
}
