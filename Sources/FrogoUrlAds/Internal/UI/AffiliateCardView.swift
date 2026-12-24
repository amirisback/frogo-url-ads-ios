#if canImport(UIKit) && !os(watchOS)
import UIKit
import AVFoundation

/// Pure UIKit view coordinator rendering full-screen, edge-to-edge native promo surfaces
/// for Shopee, Tokopedia, TikTok Shop, Google Play Store, and Social/Creator interstitial ads.
internal final class AffiliateCardView: UIView {
    static let placeholderTag = 9101
    static let loadingRowTag = 9102

    private let rootGradient = GradientView(
        colors: [UrlAdsColors.otherHeroStart, UrlAdsColors.otherHeroEnd],
        startPoint: CGPoint(x: 0, y: 0),
        endPoint: CGPoint(x: 1, y: 1)
    )
    private let ambientBackdropView = UIImageView()
    private let ambientScrimView = GradientView(
        colors: [UrlAdsColors.ambientTint, UrlAdsColors.backdropCanvas]
    )
    private let contentLayer = UIView()

    private var activeHandles: RenderedVariantHandles?
    private var mediaOperation: Operation?
    private var avPlayer: AVPlayer?
    private var avPlayerLayer: AVPlayerLayer?
    private var playerLooperObserver: NSObjectProtocol?
    private let lock = NSLock()
    private var released = false
    private var bindGeneration = 0
    private var lastInsets: UIEdgeInsets = .zero
    private var lastLandscapeCompact = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UrlAdsColors.backdropCanvas

        rootGradient.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rootGradient)

        ambientBackdropView.translatesAutoresizingMaskIntoConstraints = false
        ambientBackdropView.contentMode = .scaleAspectFill
        ambientBackdropView.clipsToBounds = true
        ambientBackdropView.alpha = 0
        ambientBackdropView.isHidden = true
        addSubview(ambientBackdropView)

        ambientScrimView.translatesAutoresizingMaskIntoConstraints = false
        ambientScrimView.alpha = 0
        ambientScrimView.isHidden = true
        addSubview(ambientScrimView)

        contentLayer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentLayer)

        for view in [rootGradient, ambientBackdropView, ambientScrimView, contentLayer] {
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: topAnchor),
                view.bottomAnchor.constraint(equalTo: bottomAnchor),
                view.leadingAnchor.constraint(equalTo: leadingAnchor),
                view.trailingAnchor.constraint(equalTo: trailingAnchor)
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func bind(
        adItem: UrlAdItem,
        config: UrlAdsConfig,
        resolvedUrl: String,
        onCtaClicked: @escaping (String) -> Void
    ) {
        release()
        lock.lock()
        bindGeneration += 1
        let generation = bindGeneration
        released = false
        lock.unlock()

        contentLayer.subviews.forEach { $0.removeFromSuperview() }
        activeHandles = nil

        let affiliate = adItem.affiliate
        let platform = affiliate?.platform ?? AffiliatePlatform.detect(resolvedUrl)
        let palette = AffiliateUiPrimitives.resolvePalette(for: platform)
        let destinationUrl = adItem.clickUrl ?? resolvedUrl
        let isPlayStore = platform == .playStore
        let tikTokVideoId = TikTokEmbedPlayer.resolveVideoId(affiliate: affiliate, resolvedUrl: resolvedUrl, config: config)
        let isSocialOrCreator = platform.isSocialOrCreator && tikTokVideoId == nil
        let isYouTubeVideo = platform == .youtube && AffiliatePlatform.extractYouTubeVideoId(resolvedUrl) != nil

        rootGradient.updateColors([palette.heroStartColor, palette.heroEndColor])

        let opensTikTokVideo = AffiliatePlatform.extractTikTokVideoId(destinationUrl) != nil
        let defaultPlatformCta: String
        if platform == .youtube && AffiliatePlatform.isYouTubeChannelUrl(resolvedUrl) {
            defaultPlatformCta = UrlAdsStrings.socialYoutubeChannelCta
        } else if opensTikTokVideo {
            defaultPlatformCta = UrlAdsStrings.tiktokVideoCta
        } else {
            defaultPlatformCta = platform.defaultCtaText
        }
        let rawCta = adItem.ctaText?.nonBlank ?? defaultPlatformCta
        let bindData = AffiliateBindData(
            adItem: adItem,
            platform: platform,
            palette: palette,
            destinationUrl: destinationUrl,
            initialTitle: adItem.title?.nonBlank ?? (opensTikTokVideo ? AffiliatePlatform.extractHandle(destinationUrl) : nil),
            formattedPrice: Self.formatPrice(affiliate?.price),
            soldText: affiliate?.soldCount?.nonBlank.flatMap { $0 == "0" ? nil : $0 },
            shopText: affiliate?.shopName?.nonBlank,
            ctaLabel: UrlAdsStrings.affiliateCtaFormat(rawCta),
            onCtaClicked: onCtaClicked
        )

        let handles: RenderedVariantHandles
        if let tikTokVideoId {
            handles = TikTokVideoCardRenderer.render(in: contentLayer, data: bindData, videoId: tikTokVideoId, config: config)
        } else if isPlayStore {
            let variant = AffiliateVariantRandomizer.nextPlayStoreVariant()
            UrlAdsLogger.d("Rendering Play Store ad variant: \(variant)")
            handles = PlayStoreVariantRenderer.render(in: contentLayer, variant: variant, data: bindData)
        } else if isSocialOrCreator {
            let variant = AffiliateVariantRandomizer.nextSocialVariant()
            UrlAdsLogger.d("Rendering social/creator ad variant: \(variant) (platform=\(platform.rawValue))")
            handles = SocialCreatorVariantRenderer.render(in: contentLayer, variant: variant, data: bindData, resolvedUrl: resolvedUrl)
        } else {
            let variant = AffiliateVariantRandomizer.nextShopeeVariant()
            UrlAdsLogger.d("Rendering marketplace ad variant: \(variant) (platform=\(platform.rawValue))")
            handles = ShopeeVariantRenderer.render(in: contentLayer, variant: variant, data: bindData)
        }
        activeHandles = handles
        applyInsets(lastInsets, landscapeCompact: lastLandscapeCompact)

        let explicitImage = affiliate?.imageUrl?.nonBlank
        let explicitVideo = affiliate?.videoUrl?.nonBlank
        var ogCandidates: [String] = []
        if let pageUrl = affiliate?.productPageUrl?.nonBlank {
            ogCandidates.append(pageUrl)
        }
        ogCandidates.append(resolvedUrl)

        let operation = BlockOperation()
        operation.addExecutionBlock { [weak self, weak operation] in
            guard let self, !self.isStale(generation), !(operation?.isCancelled ?? false) else { return }

            var resolvedImageUrl = explicitImage
            var resolvedAvatarUrl: String? = (isSocialOrCreator && !isYouTubeVideo) ? explicitImage : nil
            var resolvedVideoUrl = explicitVideo
            var fetchedTitle: String?
            var fetchedDescription: String?
            var remoteGalleryUrls: [String] = affiliate?.galleryUrls ?? []

            let needsMetadata = resolvedImageUrl == nil ||
                resolvedVideoUrl == nil ||
                bindData.initialTitle == nil ||
                isPlayStore ||
                isSocialOrCreator ||
                platform == .other

            if needsMetadata, let og = OpenGraphMetadataFetcher.fetchBest(candidateUrls: ogCandidates, config: config),
               !self.isStale(generation) {
                if resolvedImageUrl == nil { resolvedImageUrl = og.imageUrl }
                if resolvedAvatarUrl == nil && !isYouTubeVideo { resolvedAvatarUrl = og.imageUrl }
                if resolvedVideoUrl == nil { resolvedVideoUrl = og.videoUrl }
                if bindData.initialTitle == nil { fetchedTitle = og.title }
                fetchedDescription = og.description
                if remoteGalleryUrls.isEmpty && !og.screenshotUrls.isEmpty {
                    remoteGalleryUrls = og.screenshotUrls
                }
            }

            if fetchedTitle != nil || fetchedDescription != nil {
                MainThreadDispatcher.post { [weak self] in
                    guard let self, !self.isStale(generation) else { return }
                    if let fetchedTitle {
                        handles.titleView.text = fetchedTitle
                    }
                    if let desc = fetchedDescription?.nonBlank, let sub = handles.subtitleView {
                        sub.text = desc
                        sub.isHidden = false
                    }
                }
            }

            let mainImage: UIImage? = (!self.isStale(generation) && resolvedImageUrl != nil)
                ? SafeImageLoader.loadImage(resolvedImageUrl!, config: config)
                : nil

            let avatarImage: UIImage?
            if self.isStale(generation) || !isSocialOrCreator || resolvedAvatarUrl == nil {
                avatarImage = nil
            } else if resolvedAvatarUrl == resolvedImageUrl {
                avatarImage = mainImage
            } else {
                avatarImage = SafeImageLoader.loadImage(resolvedAvatarUrl!, config: config)
            }

            let galleryImages: [UIImage]
            if isSocialOrCreator && !remoteGalleryUrls.isEmpty && !self.isStale(generation) {
                galleryImages = remoteGalleryUrls.prefix(3).compactMap { url in
                    self.isStale(generation) ? nil : SafeImageLoader.loadImage(url, config: config)
                }
            } else {
                galleryImages = []
            }

            let playStoreDeckImages: [UIImage]
            if isPlayStore && handles.onScreenshotsReady != nil && !remoteGalleryUrls.isEmpty && !self.isStale(generation) {
                playStoreDeckImages = remoteGalleryUrls.prefix(4).compactMap { url in
                    self.isStale(generation) ? nil : SafeImageLoader.loadImage(url, config: config)
                }
            } else {
                playStoreDeckImages = []
            }

            let screenshotImage: UIImage?
            if !isPlayStore || self.isStale(generation) {
                screenshotImage = nil
            } else if let first = playStoreDeckImages.first {
                screenshotImage = first
            } else if let randomUrl = remoteGalleryUrls.randomElement() {
                screenshotImage = SafeImageLoader.loadImage(randomUrl, config: config)
            } else {
                screenshotImage = nil
            }

            guard !self.isStale(generation) else { return }

            if mainImage != nil || avatarImage != nil || screenshotImage != nil || !galleryImages.isEmpty {
                let useCrispPostBackdrop = isSocialOrCreator && !galleryImages.isEmpty
                let ambientSource: UIImage?
                if isPlayStore && screenshotImage != nil {
                    ambientSource = nil
                } else if useCrispPostBackdrop {
                    ambientSource = nil
                } else if isPlayStore || isSocialOrCreator {
                    ambientSource = mainImage ?? avatarImage
                } else {
                    ambientSource = nil
                }

                MainThreadDispatcher.post { [weak self] in
                    guard let self, !self.isStale(generation) else { return }
                    if let placeholder = handles.placeholderView {
                        UIView.animate(withDuration: 0.2, animations: {
                            placeholder.alpha = 0
                        }, completion: { _ in
                            placeholder.isHidden = true
                        })
                    }

                    if isPlayStore {
                        if let shot = screenshotImage {
                            self.applyBackdrop(image: shot, crisp: true)
                        } else if let ambientSource {
                            self.applyBackdrop(image: ambientSource, crisp: false)
                        }
                        if !playStoreDeckImages.isEmpty {
                            handles.onScreenshotsReady?(playStoreDeckImages)
                        } else if let mainImage {
                            handles.onScreenshotsReady?([mainImage])
                        }
                        if let mainImage {
                            handles.appIconImageView?.image = mainImage
                            if let reveal = handles.iconRevealView {
                                reveal.isHidden = false
                                UIView.animate(withDuration: 0.28) {
                                    reveal.alpha = 1
                                    reveal.transform = .identity
                                }
                            }
                        }
                    } else if isSocialOrCreator {
                        if useCrispPostBackdrop, let firstPost = galleryImages.first {
                            self.applyBackdrop(image: firstPost, crisp: true)
                        } else if let ambientSource {
                            self.applyBackdrop(image: ambientSource, crisp: false)
                        }
                        if isYouTubeVideo, let mainImage {
                            handles.productImageView?.image = mainImage
                            if let reveal = handles.iconRevealView {
                                reveal.isHidden = false
                                UIView.animate(withDuration: 0.28) {
                                    reveal.alpha = 1
                                    reveal.transform = .identity
                                }
                            }
                        }
                        if let avatarImage, let avatarView = handles.appIconImageView {
                            avatarView.image = avatarImage
                            avatarView.isHidden = false
                            UIView.animate(withDuration: 0.28) { avatarView.alpha = 1 }
                        }
                        if !galleryImages.isEmpty && !handles.galleryImageViews.isEmpty {
                            for (idx, imgView) in handles.galleryImageViews.enumerated() {
                                if idx < galleryImages.count {
                                    imgView.image = galleryImages[idx]
                                    imgView.superview?.isHidden = false
                                } else {
                                    imgView.superview?.isHidden = true
                                }
                            }
                            if let row = handles.galleryContainer {
                                row.isHidden = false
                                UIView.animate(withDuration: 0.28) { row.alpha = 1 }
                            }
                        }
                    } else if let mainImage, let productView = handles.productImageView {
                        productView.image = mainImage
                        productView.isHidden = false
                        UIView.animate(withDuration: 0.28) { productView.alpha = 1 }
                    }
                }
            } else {
                MainThreadDispatcher.post { [weak self] in
                    guard let self, !self.isStale(generation) else { return }
                    handles.placeholderView?.viewWithTag(Self.loadingRowTag)?.isHidden = true
                }
            }

            if let candidateVideo = resolvedVideoUrl,
               case let .valid(safeVideoUrl, _, _) = UrlSanitizer.validate(candidateVideo, config: config),
               UrlSanitizer.isLikelyDirectVideoUrl(safeVideoUrl),
               let videoContainer = handles.videoContainerView,
               !self.isStale(generation) {
                MainThreadDispatcher.post { [weak self] in
                    guard let self, !self.isStale(generation) else { return }
                    handles.placeholderView?.isHidden = true
                    self.startMutedLoopingVideo(in: videoContainer, urlString: safeVideoUrl)
                }
            }
        }

        mediaOperation = operation
        UrlAdsRuntime.mediaQueue.addOperation(operation)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        avPlayerLayer?.frame = bounds
    }

    func applyInsets(_ insets: UIEdgeInsets, landscapeCompact: Bool) {
        lastInsets = insets
        lastLandscapeCompact = landscapeCompact
        activeHandles?.applyInsets(insets, landscapeCompact)
    }

    func onHostResume() {
        avPlayer?.play()
        activeHandles?.onHostResume?()
    }

    func onHostPause() {
        avPlayer?.pause()
        activeHandles?.onHostPause?()
    }

    func release() {
        lock.lock()
        bindGeneration += 1
        let shouldRelease = !released
        released = true
        lock.unlock()

        guard shouldRelease else { return }
        mediaOperation?.cancel()
        mediaOperation = nil

        if let observer = playerLooperObserver {
            NotificationCenter.default.removeObserver(observer)
            playerLooperObserver = nil
        }
        avPlayer?.pause()
        avPlayer = nil
        avPlayerLayer?.removeFromSuperlayer()
        avPlayerLayer = nil

        ambientBackdropView.image = nil
        ambientBackdropView.isHidden = true
        ambientBackdropView.alpha = 0
        ambientScrimView.isHidden = true
        ambientScrimView.alpha = 0

        activeHandles?.onRelease?()
        activeHandles = nil
    }

    deinit {
        release()
    }

    private func isStale(_ generation: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return released || bindGeneration != generation
    }

    private func applyBackdrop(image: UIImage, crisp: Bool) {
        ambientScrimView.updateColors(crisp
            ? [
                UIColor(argb: 0x590B0D12),
                UIColor(argb: 0x730B0D12),
                UIColor(argb: 0xCC0B0D12),
                UIColor(argb: 0xF20B0D12)
            ]
            : [UrlAdsColors.ambientTint, UrlAdsColors.backdropCanvas]
        )
        ambientBackdropView.image = image
        ambientBackdropView.isHidden = false
        ambientScrimView.isHidden = false
        UIView.animate(withDuration: 0.32) {
            self.ambientBackdropView.alpha = crisp ? 1.0 : 0.65
            self.ambientScrimView.alpha = 1.0
        }
    }

    private func startMutedLoopingVideo(in container: UIView, urlString: String) {
        guard let url = URL(string: urlString) else { return }
        let player = AVPlayer(url: url)
        player.isMuted = true
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        layer.frame = container.bounds
        container.layer.addSublayer(layer)
        container.isHidden = false
        UIView.animate(withDuration: 0.26) { container.alpha = 1 }

        playerLooperObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak player] _ in
            player?.seek(to: .zero)
            player?.play()
        }
        avPlayer = player
        avPlayerLayer = layer
        player.play()
    }

    internal static func formatPrice(_ rawPrice: String?) -> String? {
        guard let trimmed = rawPrice?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("rp") || trimmed.hasPrefix("$") || lower == "gratis" || lower == "free" {
            return trimmed
        }
        return "Rp\(trimmed)"
    }
}
#endif
