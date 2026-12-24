#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Renders 5 distinct full-screen UI variations (3 editorial + 2 playable) for YouTube,
/// TikTok accounts, Instagram accounts, X accounts, Lynk.id, and Tokopedia Store promos.
internal enum SocialCreatorVariantRenderer {
    static func render(
        in container: UIView,
        variant: SocialCardVariant,
        data: AffiliateBindData,
        resolvedUrl: String
    ) -> RenderedVariantHandles {
        let platform = data.platform
        let isYouTubeVideo = platform == .youtube && AffiliatePlatform.extractYouTubeVideoId(resolvedUrl) != nil
        let isVideoPlatform = platform == .youtube || platform == .tiktokAccount
        let isStore = platform == .tokopediaStore
        let handle = AffiliatePlatform.extractHandle(resolvedUrl, platform: platform)
            ?? data.shopText.map { (isStore || $0.hasPrefix("@")) ? $0 : "@\($0)" }

        let ringColors = resolveRingColors(platform: platform, palette: data.palette)
        let monogram = AffiliateUiPrimitives.platformMonogram(for: platform)
        let monogramBg = resolveMonogramBg(platform: platform, palette: data.palette)
        let tagLabel = resolveTagLabel(platform: platform, isYouTubeVideo: isYouTubeVideo)
        let defaultBio = resolveDefaultBio(platform: platform)
        let resolvedTitle = data.initialTitle ?? (isStore ? data.shopText : nil) ?? handle ?? platform.displayName

        let halo1 = AffiliateUiPrimitives.buildRadialHalo(diameter: 380, color: data.palette.badgeBgColor)
        let halo2 = AffiliateUiPrimitives.buildRadialHalo(diameter: 240, color: ringColors[0], alpha: 0.22)
        container.addSubview(halo1)
        container.addSubview(halo2)
        NSLayoutConstraint.activate([
            halo1.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            halo1.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            halo2.topAnchor.constraint(equalTo: container.topAnchor),
            halo2.trailingAnchor.constraint(equalTo: container.trailingAnchor)
        ])

        switch variant {
        case .spotlightCreatorHero:
            let centerStack = UIStackView()
            centerStack.axis = .vertical
            centerStack.alignment = .center
            centerStack.spacing = 14
            centerStack.translatesAutoresizingMaskIntoConstraints = false

            var thumbImage: UIImageView?
            var thumbCard: UIView?
            var avatarSizes: [NSLayoutConstraint] = []
            var avatarImage: UIImageView?

            if isYouTubeVideo {
                let built = buildYouTubeThumbCard(data: data, height: 204)
                thumbCard = built.card
                thumbImage = built.imageView
                centerStack.addArrangedSubview(built.card)
                built.card.widthAnchor.constraint(equalTo: centerStack.widthAnchor).isActive = true
            } else {
                let built = AffiliateUiPrimitives.buildCircularAvatarRing(
                    size: 132,
                    ringColors: ringColors,
                    monogram: monogram,
                    monogramBgColors: monogramBg
                )
                avatarSizes = built.sizeConstraints
                avatarImage = built.avatarImage
                centerStack.addArrangedSubview(built.ring)
                if let handle, handle.caseInsensitiveCompare(resolvedTitle) != .orderedSame {
                    centerStack.addArrangedSubview(
                        AffiliateUiPrimitives.buildPill(
                            text: handle,
                            bgColor: UrlAdsColors.affiliateChipBg,
                            textColor: UrlAdsColors.onDarkPrimary,
                            borderColor: UrlAdsColors.pillBorder,
                            fontSize: 13,
                            bold: true
                        )
                    )
                }
            }
            container.addSubview(centerStack)

            let scrim = AffiliateUiPrimitives.buildBottomScrim()
            container.addSubview(scrim)
            let scrimHeight = scrim.heightAnchor.constraint(equalToConstant: 450)
            NSLayoutConstraint.activate([
                scrim.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrim.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrim.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                scrimHeight
            ])

            let overlay = UIStackView()
            overlay.axis = .vertical
            overlay.spacing = 10
            overlay.translatesAutoresizingMaskIntoConstraints = false

            var authorView: UILabel?
            if isYouTubeVideo {
                let authorRow = UIStackView()
                authorRow.axis = .horizontal
                authorRow.alignment = .center
                authorRow.spacing = 10
                let mini = AffiliateUiPrimitives.buildCircularAvatarRing(
                    size: 40,
                    ringColors: ringColors,
                    monogram: monogram,
                    monogramBgColors: monogramBg
                )
                avatarImage = mini.avatarImage
                let authorLabel = UILabel()
                authorLabel.text = tagLabel
                authorLabel.textColor = UrlAdsColors.onDarkPrimary
                authorLabel.font = .systemFont(ofSize: 13.5, weight: .bold)
                authorView = authorLabel
                authorRow.addArrangedSubview(mini.ring)
                authorRow.addArrangedSubview(authorLabel)
                authorRow.addArrangedSubview(UIView())
                overlay.addArrangedSubview(authorRow)
            } else {
                overlay.addArrangedSubview(buildTagRow(data: data, tagLabel: tagLabel))
            }

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 21, maxLines: 2)
            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 13, maxLines: 2)
            subtitleView.text = defaultBio
            subtitleView.isHidden = false

            let (galleryRow, galleryImgs) = AffiliateUiPrimitives.buildMediaGalleryStrip(
                tileCount: 3, tileHeight: 66, showPlayBadge: isVideoPlatform, accentColor: data.palette.accentEndColor
            )
            let cta = buildCta(data: data, cornerRadius: 999)

            overlay.addArrangedSubview(titleView)
            overlay.addArrangedSubview(subtitleView)
            overlay.addArrangedSubview(galleryRow)
            overlay.addArrangedSubview(cta)
            overlay.setCustomSpacing(16, after: galleryRow)
            container.addSubview(overlay)

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([
                centerStack.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -80),
                centerStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
                centerStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
                bottomC, leadC, trailC
            ])

            return RenderedVariantHandles(
                productImageView: thumbImage,
                appIconImageView: avatarImage,
                titleView: titleView,
                subtitleView: subtitleView,
                authorView: authorView,
                iconRevealView: thumbCard ?? avatarImage,
                galleryContainer: galleryRow,
                galleryImageViews: galleryImgs,
                applyInsets: { insets, compact in
                    avatarSizes.forEach { $0.constant = compact ? 86 : 132 }
                    scrimHeight.constant = insets.bottom + (compact ? 260 : 450)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )

        case .floatingCreatorCard:
            let card = AffiliateUiPrimitives.buildRoundedCard(
                cornerRadius: 28,
                bgColor: UrlAdsColors.affiliateGlassSurface,
                borderColor: UrlAdsColors.affiliateCardBorder,
                borderWidth: 1
            )
            container.addSubview(card)

            let stack = UIStackView()
            stack.axis = .vertical
            stack.alignment = .center
            stack.spacing = 12
            stack.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(stack)

            var thumbImage: UIImageView?
            var thumbCard: UIView?
            if isYouTubeVideo {
                let built = buildYouTubeThumbCard(data: data, height: 176)
                thumbCard = built.card
                thumbImage = built.imageView
                stack.addArrangedSubview(built.card)
                built.card.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            }

            let avatarBuilt = AffiliateUiPrimitives.buildCircularAvatarRing(
                size: isYouTubeVideo ? 64 : 104,
                ringColors: ringColors,
                monogram: monogram,
                monogramBgColors: monogramBg
            )
            stack.addArrangedSubview(avatarBuilt.ring)

            let badge = AffiliateUiPrimitives.buildPill(
                text: (!isYouTubeVideo ? handle : nil) ?? tagLabel,
                bgColor: data.palette.badgeBgColor,
                textColor: UrlAdsColors.onDarkPrimary,
                borderColor: data.palette.accentColor,
                fontSize: 11,
                bold: true
            )
            stack.addArrangedSubview(badge)

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 20, maxLines: 2, alignment: .center, shadow: false)
            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 13, maxLines: 2, alignment: .center, shadow: false)
            subtitleView.text = defaultBio
            subtitleView.isHidden = false
            let (galleryRow, galleryImgs) = AffiliateUiPrimitives.buildMediaGalleryStrip(
                tileCount: 3, tileHeight: 64, showPlayBadge: isVideoPlatform, accentColor: data.palette.accentEndColor
            )
            let cta = buildCta(data: data, cornerRadius: 999, minHeight: 50)

            stack.addArrangedSubview(titleView)
            stack.addArrangedSubview(subtitleView)
            stack.addArrangedSubview(galleryRow)
            stack.addArrangedSubview(cta)
            NSLayoutConstraint.activate([
                titleView.widthAnchor.constraint(equalTo: stack.widthAnchor),
                subtitleView.widthAnchor.constraint(equalTo: stack.widthAnchor),
                galleryRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
                cta.widthAnchor.constraint(equalTo: stack.widthAnchor)
            ])

            let leadC = card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18)
            let trailC = card.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18)
            NSLayoutConstraint.activate([
                card.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                leadC, trailC,
                stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
            ])

            return RenderedVariantHandles(
                productImageView: thumbImage,
                appIconImageView: avatarBuilt.avatarImage,
                titleView: titleView,
                subtitleView: subtitleView,
                authorView: isYouTubeVideo ? badge : nil,
                iconRevealView: thumbCard ?? avatarBuilt.avatarImage,
                galleryContainer: galleryRow,
                galleryImageViews: galleryImgs,
                applyInsets: { insets, compact in
                    avatarBuilt.sizeConstraints.forEach { $0.constant = isYouTubeVideo ? 54 : (compact ? 72 : 104) }
                    leadC.constant = insets.left + 18
                    trailC.constant = -(insets.right + 18)
                }
            )

        case .creatorShowcaseSheet:
            var thumbImage: UIImageView?
            var thumbCard: UIView?
            if isYouTubeVideo {
                let built = buildYouTubeThumbCard(data: data, height: 200)
                thumbCard = built.card
                thumbImage = built.imageView
                container.addSubview(built.card)
                NSLayoutConstraint.activate([
                    built.card.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -120),
                    built.card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
                    built.card.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
                ])
            } else {
                let emblem = UILabel()
                emblem.text = monogram
                emblem.textColor = UrlAdsColors.onDarkPrimary
                emblem.alpha = 0.09
                emblem.font = .systemFont(ofSize: 148, weight: .bold)
                emblem.textAlignment = .center
                emblem.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(emblem)
                NSLayoutConstraint.activate([
                    emblem.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                    emblem.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -120)
                ])
            }

            let card = AffiliateUiPrimitives.buildRoundedCard(
                cornerRadius: 24,
                bgColor: UrlAdsColors.affiliateSheetSurface,
                borderColor: data.palette.accentColor
            )
            container.addSubview(card)

            let accentBar = GradientView(colors: ringColors, startPoint: CGPoint(x: 0, y: 0.5), endPoint: CGPoint(x: 1, y: 0.5))
            accentBar.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(accentBar)

            let body = UIStackView()
            body.axis = .vertical
            body.spacing = 12
            body.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(body)

            let headRow = UIStackView()
            headRow.axis = .horizontal
            headRow.alignment = .center
            headRow.spacing = 14
            let avatarBuilt = AffiliateUiPrimitives.buildCircularAvatarRing(
                size: 74, ringColors: ringColors, monogram: monogram, monogramBgColors: monogramBg
            )
            let col = UIStackView()
            col.axis = .vertical
            col.spacing = 3
            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 19, maxLines: 2, shadow: false)
            let authorLabel = UILabel()
            authorLabel.text = handle.flatMap { $0.caseInsensitiveCompare(resolvedTitle) == .orderedSame ? nil : $0 } ?? tagLabel
            authorLabel.textColor = data.palette.accentEndColor
            authorLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
            col.addArrangedSubview(titleView)
            col.addArrangedSubview(authorLabel)
            headRow.addArrangedSubview(avatarBuilt.ring)
            headRow.addArrangedSubview(col)
            body.addArrangedSubview(headRow)

            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 13, maxLines: 2, shadow: false)
            subtitleView.text = defaultBio
            subtitleView.isHidden = false
            let (galleryRow, galleryImgs) = AffiliateUiPrimitives.buildMediaGalleryStrip(
                tileCount: 3, tileHeight: 64, showPlayBadge: isVideoPlatform, accentColor: data.palette.accentEndColor
            )
            let cta = buildCta(data: data, cornerRadius: 14, minHeight: 50)
            body.addArrangedSubview(subtitleView)
            body.addArrangedSubview(galleryRow)
            body.addArrangedSubview(cta)

            let bottomC = card.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -22)
            let leadC = card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16)
            let trailC = card.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16)
            NSLayoutConstraint.activate([
                bottomC, leadC, trailC,
                accentBar.topAnchor.constraint(equalTo: card.topAnchor),
                accentBar.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                accentBar.trailingAnchor.constraint(equalTo: card.trailingAnchor),
                accentBar.heightAnchor.constraint(equalToConstant: 4),
                body.topAnchor.constraint(equalTo: accentBar.bottomAnchor, constant: 16),
                body.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
                body.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
                body.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18)
            ])

            return RenderedVariantHandles(
                productImageView: thumbImage,
                appIconImageView: avatarBuilt.avatarImage,
                titleView: titleView,
                subtitleView: subtitleView,
                authorView: authorLabel,
                iconRevealView: thumbCard ?? avatarBuilt.avatarImage,
                galleryContainer: galleryRow,
                galleryImageViews: galleryImgs,
                applyInsets: { insets, compact in
                    avatarBuilt.sizeConstraints.forEach { $0.constant = compact ? 58 : 74 }
                    bottomC.constant = -(insets.bottom + (compact ? 14 : 22))
                    leadC.constant = insets.left + 16
                    trailC.constant = -(insets.right + 16)
                }
            )

        case .playableLikeBurst:
            let centerStack = UIStackView()
            centerStack.axis = .vertical
            centerStack.alignment = .center
            centerStack.spacing = 16
            centerStack.translatesAutoresizingMaskIntoConstraints = false

            let statusPill = AffiliateUiPrimitives.buildPill(
                text: UrlAdsStrings.playableLikePrompt(0, 5),
                bgColor: UrlAdsColors.affiliateOverlayPill,
                textColor: UrlAdsColors.onDarkPrimary,
                borderColor: data.palette.accentEndColor,
                fontSize: 12.5,
                bold: true
            )
            centerStack.addArrangedSubview(statusPill)

            var thumbImage: UIImageView?
            var thumbCard: UIView?
            var avatarImage: UIImageView?
            var avatarRing: UIView?
            var avatarSizes: [NSLayoutConstraint] = []

            if isYouTubeVideo {
                let built = buildYouTubeThumbCard(data: data, height: 192)
                thumbCard = built.card
                thumbImage = built.imageView
                centerStack.addArrangedSubview(built.card)
                built.card.widthAnchor.constraint(equalTo: centerStack.widthAnchor).isActive = true
            } else {
                let built = AffiliateUiPrimitives.buildCircularAvatarRing(
                    size: 126, ringColors: ringColors, monogram: monogram, monogramBgColors: monogramBg
                )
                avatarRing = built.ring
                avatarImage = built.avatarImage
                avatarSizes = built.sizeConstraints
                centerStack.addArrangedSubview(built.ring)
            }
            container.addSubview(centerStack)

            let burstCanvas = ReactionBurstCanvasView()
            burstCanvas.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(burstCanvas)
            NSLayoutConstraint.activate([
                burstCanvas.topAnchor.constraint(equalTo: container.topAnchor),
                burstCanvas.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                burstCanvas.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                burstCanvas.trailingAnchor.constraint(equalTo: container.trailingAnchor)
            ])

            let scrim = AffiliateUiPrimitives.buildBottomScrim()
            container.addSubview(scrim)
            let scrimHeight = scrim.heightAnchor.constraint(equalToConstant: 420)
            NSLayoutConstraint.activate([
                scrim.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrim.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrim.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                scrimHeight
            ])

            let overlay = UIStackView()
            overlay.axis = .vertical
            overlay.spacing = 10
            overlay.translatesAutoresizingMaskIntoConstraints = false
            overlay.addArrangedSubview(buildTagRow(data: data, tagLabel: tagLabel))

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 21, maxLines: 2)
            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 13, maxLines: 2)
            subtitleView.text = defaultBio
            subtitleView.isHidden = false
            let (galleryRow, galleryImgs) = AffiliateUiPrimitives.buildMediaGalleryStrip(
                tileCount: 3, tileHeight: 62, showPlayBadge: isVideoPlatform, accentColor: data.palette.accentEndColor
            )
            let cta = buildCta(data: data, cornerRadius: 999)
            overlay.addArrangedSubview(titleView)
            overlay.addArrangedSubview(subtitleView)
            overlay.addArrangedSubview(galleryRow)
            overlay.addArrangedSubview(cta)
            overlay.setCustomSpacing(16, after: galleryRow)
            container.addSubview(overlay)

            let burstSymbols: [String]
            switch platform {
            case .youtube: burstSymbols = ["▶", "❤️", "🔥", "⭐"]
            case .tiktokAccount: burstSymbols = ["♪", "❤️", "🔥", "✨"]
            case .instagram: burstSymbols = ["❤️", "🔥", "😍", "✨"]
            case .x: burstSymbols = ["⚡", "❤️", "🔁", "✨"]
            default: burstSymbols = ["✨", "⭐", "❤️", "🔥"]
            }

            burstCanvas.configure(symbols: burstSymbols, goal: 5) { count, goal in
                if let target = avatarRing ?? thumbCard {
                    UIView.animate(withDuration: 0.09, animations: {
                        target.transform = CGAffineTransform(scaleX: 1.08, y: 1.08)
                    }, completion: { _ in
                        UIView.animate(withDuration: 0.12) { target.transform = .identity }
                    })
                }
                if count >= goal {
                    statusPill.text = UrlAdsStrings.playableLikeDone
                    cta.pulseHighlight()
                } else {
                    statusPill.text = UrlAdsStrings.playableLikePrompt(count, goal)
                }
            }

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([
                centerStack.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -85),
                centerStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
                centerStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
                bottomC, leadC, trailC
            ])

            return RenderedVariantHandles(
                productImageView: thumbImage,
                appIconImageView: avatarImage,
                titleView: titleView,
                subtitleView: subtitleView,
                iconRevealView: thumbCard ?? avatarImage,
                galleryContainer: galleryRow,
                galleryImageViews: galleryImgs,
                isPlayable: true,
                onRelease: { burstCanvas.release() },
                applyInsets: { insets, compact in
                    avatarSizes.forEach { $0.constant = compact ? 84 : 126 }
                    scrimHeight.constant = insets.bottom + (compact ? 250 : 420)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )

        case .playableQuizPoll:
            let card = AffiliateUiPrimitives.buildRoundedCard(
                cornerRadius: 26,
                bgColor: UrlAdsColors.affiliateSheetSurface,
                borderColor: data.palette.accentColor
            )
            container.addSubview(card)

            let stack = UIStackView()
            stack.axis = .vertical
            stack.spacing = 10
            stack.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(stack)

            var thumbImage: UIImageView?
            var thumbCard: UIView?
            if isYouTubeVideo {
                let built = buildYouTubeThumbCard(data: data, height: 160)
                thumbCard = built.card
                thumbImage = built.imageView
                stack.addArrangedSubview(built.card)
            }

            let headRow = UIStackView()
            headRow.axis = .horizontal
            headRow.alignment = .center
            headRow.spacing = 12
            let avatarBuilt = AffiliateUiPrimitives.buildCircularAvatarRing(
                size: 64, ringColors: ringColors, monogram: monogram, monogramBgColors: monogramBg
            )
            let col = UIStackView()
            col.axis = .vertical
            col.spacing = 2
            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 18.5, maxLines: 2, shadow: false)
            let authorLabel = UILabel()
            authorLabel.text = handle.flatMap { $0.caseInsensitiveCompare(resolvedTitle) == .orderedSame ? nil : $0 } ?? tagLabel
            authorLabel.textColor = data.palette.accentEndColor
            authorLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
            col.addArrangedSubview(titleView)
            col.addArrangedSubview(authorLabel)
            headRow.addArrangedSubview(avatarBuilt.ring)
            headRow.addArrangedSubview(col)
            stack.addArrangedSubview(headRow)

            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 12.5, maxLines: 2, shadow: false)
            subtitleView.text = defaultBio
            subtitleView.isHidden = false
            stack.addArrangedSubview(subtitleView)

            let questionLabel = UILabel()
            questionLabel.text = UrlAdsStrings.playablePollQuestion
            questionLabel.textColor = UrlAdsColors.onDarkPrimary
            questionLabel.font = .systemFont(ofSize: 14, weight: .bold)
            stack.addArrangedSubview(questionLabel)

            let optA = buildPollOption(title: UrlAdsStrings.playablePollOptA)
            let optB = buildPollOption(title: UrlAdsStrings.playablePollOptB)
            let cta = buildCta(data: data, cornerRadius: 999, minHeight: 50)
            var voted = false
            func vote(selected: UIButton) {
                guard !voted else { return }
                voted = true
                questionLabel.text = UrlAdsStrings.playablePollThanks
                selected.backgroundColor = data.palette.badgeBgColor
                selected.layer.borderColor = data.palette.accentEndColor.cgColor
                selected.layer.borderWidth = 1.5
                cta.pulseHighlight()
            }
            optA.addAction(UIAction { _ in vote(selected: optA) }, for: .touchUpInside)
            optB.addAction(UIAction { _ in vote(selected: optB) }, for: .touchUpInside)
            stack.addArrangedSubview(optA)
            stack.addArrangedSubview(optB)

            let (galleryRow, galleryImgs) = AffiliateUiPrimitives.buildMediaGalleryStrip(
                tileCount: 3, tileHeight: 60, showPlayBadge: isVideoPlatform, accentColor: data.palette.accentEndColor
            )
            stack.addArrangedSubview(galleryRow)
            stack.addArrangedSubview(cta)
            stack.setCustomSpacing(16, after: galleryRow)

            let leadC = card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18)
            let trailC = card.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18)
            NSLayoutConstraint.activate([
                card.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                leadC, trailC,
                stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
            ])

            return RenderedVariantHandles(
                productImageView: thumbImage,
                appIconImageView: avatarBuilt.avatarImage,
                titleView: titleView,
                subtitleView: subtitleView,
                authorView: authorLabel,
                iconRevealView: thumbCard ?? avatarBuilt.avatarImage,
                galleryContainer: galleryRow,
                galleryImageViews: galleryImgs,
                isPlayable: true,
                applyInsets: { insets, compact in
                    avatarBuilt.sizeConstraints.forEach { $0.constant = compact ? 52 : 64 }
                    leadC.constant = insets.left + 18
                    trailC.constant = -(insets.right + 18)
                }
            )
        }
    }

    private static func buildPollOption(title: String) -> UIButton {
        let btn = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.title = title
        config.baseForegroundColor = UrlAdsColors.onDarkPrimary
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .systemFont(ofSize: 13.5, weight: .medium)
            return outgoing
        }
        btn.configuration = config
        btn.contentHorizontalAlignment = .leading
        btn.backgroundColor = UrlAdsColors.affiliateChipBg
        btn.layer.cornerRadius = 12
        btn.layer.borderWidth = 1
        btn.layer.borderColor = UrlAdsColors.pillBorder.cgColor
        btn.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        return btn
    }

    private static func buildYouTubeThumbCard(data: AffiliateBindData, height: CGFloat) -> (card: UIView, imageView: UIImageView) {
        let card = AffiliateUiPrimitives.buildRoundedCard(
            cornerRadius: 18,
            bgColor: UrlAdsColors.affiliateGlassSurface,
            borderColor: UrlAdsColors.affiliateFrameBorder,
            borderWidth: 1
        )
        card.isHidden = true
        card.alpha = 0
        card.heightAnchor.constraint(equalToConstant: height).isActive = true

        let img = UIImageView()
        img.translatesAutoresizingMaskIntoConstraints = false
        img.contentMode = .scaleAspectFill
        img.clipsToBounds = true
        card.addSubview(img)

        let play = UILabel()
        play.text = "▶"
        play.textColor = UrlAdsColors.onDarkPrimary
        play.font = .systemFont(ofSize: 20, weight: .bold)
        play.textAlignment = .center
        play.backgroundColor = data.palette.accentColor
        play.layer.cornerRadius = 12
        play.layer.masksToBounds = true
        play.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(play)

        NSLayoutConstraint.activate([
            img.topAnchor.constraint(equalTo: card.topAnchor),
            img.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            img.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            img.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            play.widthAnchor.constraint(equalToConstant: 58),
            play.heightAnchor.constraint(equalToConstant: 40),
            play.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            play.centerYAnchor.constraint(equalTo: card.centerYAnchor)
        ])
        return (card, img)
    }

    private static func buildTagRow(data: AffiliateBindData, tagLabel: String) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.addArrangedSubview(
            AffiliateUiPrimitives.buildDotBadge(
                text: tagLabel,
                dotColor: data.palette.accentEndColor,
                bgColor: data.palette.badgeBgColor,
                borderColor: data.palette.accentColor
            )
        )
        if let price = data.formattedPrice {
            row.addArrangedSubview(
                AffiliateUiPrimitives.buildPill(
                    text: price,
                    bgColor: data.palette.accentColor,
                    textColor: UrlAdsColors.onDarkPrimary,
                    fontSize: 11,
                    bold: true
                )
            )
        }
        row.addArrangedSubview(UIView())
        return row
    }

    private static func buildCta(data: AffiliateBindData, cornerRadius: CGFloat, minHeight: CGFloat = 54) -> GradientButton {
        GradientButton(
            title: data.ctaLabel,
            startColor: data.palette.accentColor,
            endColor: data.palette.accentEndColor,
            pressedColor: data.palette.accentPressedColor,
            textColor: data.palette.ctaTextColor,
            cornerRadius: cornerRadius,
            minHeight: minHeight,
            onTap: { data.onCtaClicked(data.destinationUrl) }
        )
    }

    private static func resolveRingColors(platform: AffiliatePlatform, palette: PlatformPalette) -> [UIColor] {
        switch platform {
        case .instagram:
            return [UrlAdsColors.instagramAccentEnd, UrlAdsColors.instagramAccent, UrlAdsColors.instagramPurple]
        case .tiktokAccount:
            return [UrlAdsColors.tiktokCyan, palette.accentColor]
        case .x:
            return [UrlAdsColors.onDarkPrimary, UrlAdsColors.pillBorder]
        default:
            return [palette.accentColor, palette.accentEndColor]
        }
    }

    private static func resolveMonogramBg(platform: AffiliatePlatform, palette: PlatformPalette) -> [UIColor] {
        switch platform {
        case .x:
            return [UrlAdsColors.xHeroEnd, UrlAdsColors.xHeroStart]
        case .instagram:
            return [UrlAdsColors.instagramPurple, UrlAdsColors.instagramAccent]
        default:
            return [palette.accentColor, palette.accentEndColor]
        }
    }

    private static func resolveTagLabel(platform: AffiliatePlatform, isYouTubeVideo: Bool) -> String {
        switch platform {
        case .youtube:
            return isYouTubeVideo ? UrlAdsStrings.socialYoutubeVideoTag : UrlAdsStrings.socialYoutubeChannelTag
        case .tiktokAccount:
            return UrlAdsStrings.socialTiktokTag
        case .instagram:
            return UrlAdsStrings.socialInstagramTag
        case .x:
            return UrlAdsStrings.socialXTag
        case .lynkId:
            return UrlAdsStrings.socialLynkidTag
        default:
            return platform.badgeLabel
        }
    }

    private static func resolveDefaultBio(platform: AffiliatePlatform) -> String {
        switch platform {
        case .youtube: return UrlAdsStrings.socialDefaultBioYoutube
        case .tiktokAccount: return UrlAdsStrings.socialDefaultBioTiktok
        case .instagram: return UrlAdsStrings.socialDefaultBioInstagram
        case .x: return UrlAdsStrings.socialDefaultBioX
        case .lynkId: return UrlAdsStrings.socialDefaultBioLynkid
        case .tokopediaStore: return UrlAdsStrings.socialDefaultBioTokopediaStore
        default: return UrlAdsStrings.affiliateDefaultTitle
        }
    }
}
#endif
