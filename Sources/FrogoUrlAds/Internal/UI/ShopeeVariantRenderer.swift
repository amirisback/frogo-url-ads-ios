#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Renders 5 curated full-screen edge-to-edge UI variations for Shopee / marketplace ads
/// (3 editorial + 2 playable).
internal enum ShopeeVariantRenderer {
    static func render(
        in container: UIView,
        variant: ShopeeCardVariant,
        data: AffiliateBindData
    ) -> RenderedVariantHandles {
        let halo = AffiliateUiPrimitives.buildRadialHalo(diameter: 340, color: data.palette.badgeBgColor)
        container.addSubview(halo)
        NSLayoutConstraint.activate([
            halo.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            halo.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])

        let (placeholder, loadingRow) = AffiliateUiPrimitives.buildPlaceholder(platform: data.platform, palette: data.palette)
        placeholder.tag = AffiliateCardView.placeholderTag
        loadingRow.tag = AffiliateCardView.loadingRowTag
        container.addSubview(placeholder)

        let fullScreenImage = UIImageView()
        fullScreenImage.translatesAutoresizingMaskIntoConstraints = false
        fullScreenImage.contentMode = .scaleAspectFill
        fullScreenImage.clipsToBounds = true
        fullScreenImage.isHidden = true
        fullScreenImage.alpha = 0
        container.addSubview(fullScreenImage)

        let videoContainer = UIView()
        videoContainer.translatesAutoresizingMaskIntoConstraints = false
        videoContainer.isHidden = true
        videoContainer.alpha = 0
        container.addSubview(videoContainer)

        NSLayoutConstraint.activate([
            placeholder.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            placeholder.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -40),
            fullScreenImage.topAnchor.constraint(equalTo: container.topAnchor),
            fullScreenImage.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            fullScreenImage.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            fullScreenImage.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            videoContainer.topAnchor.constraint(equalTo: container.topAnchor),
            videoContainer.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            videoContainer.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            videoContainer.trailingAnchor.constraint(equalTo: container.trailingAnchor)
        ])

        let resolvedTitle = data.initialTitle ?? UrlAdsStrings.affiliateDefaultTitle
        let priceColor = data.platform == .other ? UrlAdsColors.onDarkPrimary : data.palette.accentEndColor

        switch variant {
        case .fullbleedScrim:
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

            if let sold = data.soldText {
                let soldRow = UIStackView()
                soldRow.axis = .horizontal
                soldRow.addArrangedSubview(
                    AffiliateUiPrimitives.buildPill(
                        text: UrlAdsStrings.affiliateSoldFormat(sold),
                        bgColor: UrlAdsColors.affiliateOverlayPill,
                        textColor: UrlAdsColors.onDarkPrimary,
                        borderColor: UrlAdsColors.pillBorder
                    )
                )
                soldRow.addArrangedSubview(UIView())
                overlay.addArrangedSubview(soldRow)
            }

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 19, maxLines: 3)
            overlay.addArrangedSubview(titleView)

            if let priceRow = buildPriceShopRow(data: data, priceColor: priceColor, priceSize: 28) {
                overlay.addArrangedSubview(priceRow)
            }

            let cta = buildCta(data: data, cornerRadius: 999)
            overlay.addArrangedSubview(cta)
            overlay.setCustomSpacing(18, after: overlay.arrangedSubviews[overlay.arrangedSubviews.count - 2])
            container.addSubview(overlay)

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([bottomC, leadC, trailC])

            return RenderedVariantHandles(
                productImageView: fullScreenImage,
                videoContainerView: videoContainer,
                titleView: titleView,
                placeholderView: placeholder,
                applyInsets: { insets, compact in
                    scrimHeight.constant = insets.bottom + (compact ? 250 : 420)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )

        case .floatingGlassCard:
            let scrim = AffiliateUiPrimitives.buildBottomScrim(colors: [
                UIColor(argb: 0x000B0D12),
                UIColor(argb: 0x660B0D12),
                UIColor(argb: 0xB80B0D12)
            ])
            container.addSubview(scrim)
            let scrimHeight = scrim.heightAnchor.constraint(equalToConstant: 340)
            NSLayoutConstraint.activate([
                scrim.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrim.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrim.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                scrimHeight
            ])

            let glassCard = AffiliateUiPrimitives.buildRoundedCard(
                cornerRadius: 24,
                bgColor: UrlAdsColors.affiliateGlassSurface,
                borderColor: UrlAdsColors.affiliateCardBorder,
                borderWidth: 1
            )
            container.addSubview(glassCard)

            let stack = UIStackView()
            stack.axis = .vertical
            stack.spacing = 8
            stack.translatesAutoresizingMaskIntoConstraints = false
            glassCard.addSubview(stack)

            if data.formattedPrice != nil || data.soldText != nil {
                let topRow = UIStackView()
                topRow.axis = .horizontal
                topRow.alignment = .center
                topRow.spacing = 8
                if let price = data.formattedPrice {
                    let priceLabel = AffiliateUiPrimitives.buildPriceLabel(text: price, color: priceColor, fontSize: 26, shadow: false)
                    topRow.addArrangedSubview(priceLabel)
                }
                if let sold = data.soldText {
                    topRow.addArrangedSubview(
                        AffiliateUiPrimitives.buildPill(
                            text: UrlAdsStrings.affiliateSoldFormat(sold),
                            bgColor: data.palette.badgeBgColor,
                            textColor: UrlAdsColors.onDarkPrimary,
                            borderColor: data.palette.accentColor
                        )
                    )
                }
                stack.addArrangedSubview(topRow)
            }

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 17.5, maxLines: 2, shadow: false)
            stack.addArrangedSubview(titleView)

            if let shop = data.shopText {
                let shopLabel = UILabel()
                shopLabel.text = shop
                shopLabel.textColor = UrlAdsColors.onDarkSecondary
                shopLabel.font = .systemFont(ofSize: 12.5)
                shopLabel.numberOfLines = 1
                stack.addArrangedSubview(shopLabel)
            }

            let cta = buildCta(data: data, cornerRadius: 16, minHeight: 52)
            stack.addArrangedSubview(cta)
            stack.setCustomSpacing(14, after: stack.arrangedSubviews[stack.arrangedSubviews.count - 2])

            let bottomC = glassCard.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -20)
            let leadC = glassCard.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16)
            let trailC = glassCard.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16)
            NSLayoutConstraint.activate([
                bottomC, leadC, trailC,
                stack.topAnchor.constraint(equalTo: glassCard.topAnchor, constant: 18),
                stack.bottomAnchor.constraint(equalTo: glassCard.bottomAnchor, constant: -18),
                stack.leadingAnchor.constraint(equalTo: glassCard.leadingAnchor, constant: 18),
                stack.trailingAnchor.constraint(equalTo: glassCard.trailingAnchor, constant: -18)
            ])

            return RenderedVariantHandles(
                productImageView: fullScreenImage,
                videoContainerView: videoContainer,
                titleView: titleView,
                placeholderView: placeholder,
                applyInsets: { insets, compact in
                    scrimHeight.constant = insets.bottom + (compact ? 220 : 340)
                    bottomC.constant = -(insets.bottom + (compact ? 14 : 20))
                    leadC.constant = insets.left + 16
                    trailC.constant = -(insets.right + 16)
                }
            )

        case .splitDockCompact:
            let scrim = AffiliateUiPrimitives.buildBottomScrim(colors: [
                UIColor(argb: 0x000B0D12),
                UIColor(argb: 0x800B0D12),
                UIColor(argb: 0xE60B0D12),
                UIColor(argb: 0xFA0B0D12)
            ])
            container.addSubview(scrim)
            let scrimHeight = scrim.heightAnchor.constraint(equalToConstant: 300)
            NSLayoutConstraint.activate([
                scrim.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrim.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrim.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                scrimHeight
            ])

            let overlay = UIStackView()
            overlay.axis = .vertical
            overlay.spacing = 6
            overlay.translatesAutoresizingMaskIntoConstraints = false

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 17, maxLines: 2)
            overlay.addArrangedSubview(titleView)

            let metaParts = [data.soldText.map { UrlAdsStrings.affiliateSoldFormat($0) }, data.shopText].compactMap { $0 }
            if !metaParts.isEmpty {
                let metaLabel = UILabel()
                metaLabel.text = metaParts.joined(separator: " • ")
                metaLabel.textColor = UrlAdsColors.onDarkSecondary
                metaLabel.font = .systemFont(ofSize: 12.5)
                overlay.addArrangedSubview(metaLabel)
            }

            let actionRow = UIStackView()
            actionRow.axis = .horizontal
            actionRow.alignment = .center
            actionRow.spacing = 14
            if let price = data.formattedPrice {
                let priceLabel = AffiliateUiPrimitives.buildPriceLabel(text: price, color: priceColor, fontSize: 26)
                priceLabel.setContentHuggingPriority(.required, for: .horizontal)
                actionRow.addArrangedSubview(priceLabel)
            }
            let cta = buildCta(data: data, cornerRadius: 999, minHeight: 50)
            actionRow.addArrangedSubview(cta)
            overlay.addArrangedSubview(actionRow)
            overlay.setCustomSpacing(14, after: overlay.arrangedSubviews[overlay.arrangedSubviews.count - 2])

            container.addSubview(overlay)
            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([bottomC, leadC, trailC])

            return RenderedVariantHandles(
                productImageView: fullScreenImage,
                videoContainerView: videoContainer,
                titleView: titleView,
                placeholderView: placeholder,
                applyInsets: { insets, compact in
                    scrimHeight.constant = insets.bottom + (compact ? 210 : 300)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )

        case .playableScratchReveal:
            let scrim = AffiliateUiPrimitives.buildBottomScrim()
            container.addSubview(scrim)
            let scrimHeight = scrim.heightAnchor.constraint(equalToConstant: 420)
            NSLayoutConstraint.activate([
                scrim.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scrim.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                scrim.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                scrimHeight
            ])

            let scratchOverlay = ScratchRevealOverlayView()
            scratchOverlay.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(scratchOverlay)
            NSLayoutConstraint.activate([
                scratchOverlay.topAnchor.constraint(equalTo: container.topAnchor),
                scratchOverlay.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                scratchOverlay.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                scratchOverlay.trailingAnchor.constraint(equalTo: container.trailingAnchor)
            ])

            let promptRow = UIStackView()
            promptRow.axis = .horizontal
            promptRow.alignment = .center
            promptRow.spacing = 8
            promptRow.translatesAutoresizingMaskIntoConstraints = false

            let promptPill = AffiliateUiPrimitives.buildPill(
                text: UrlAdsStrings.playableScratchPrompt,
                bgColor: UrlAdsColors.affiliateOverlayPill,
                textColor: UrlAdsColors.onDarkPrimary,
                borderColor: data.palette.accentEndColor,
                fontSize: 12,
                bold: true
            )
            let revealAllBtn = UIButton(type: .system)
            var revealConfig = UIButton.Configuration.filled()
            revealConfig.title = UrlAdsStrings.playableScratchRevealAll
            revealConfig.baseBackgroundColor = data.palette.accentColor
            revealConfig.baseForegroundColor = UrlAdsColors.onDarkPrimary
            revealConfig.cornerStyle = .capsule
            revealConfig.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 11, bottom: 5, trailing: 11)
            revealConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = .systemFont(ofSize: 11.5, weight: .bold)
                return outgoing
            }
            revealAllBtn.configuration = revealConfig

            promptRow.addArrangedSubview(promptPill)
            promptRow.addArrangedSubview(revealAllBtn)
            container.addSubview(promptRow)

            let promptTopC = promptRow.topAnchor.constraint(equalTo: container.topAnchor, constant: 70)
            NSLayoutConstraint.activate([
                promptTopC,
                promptRow.centerXAnchor.constraint(equalTo: container.centerXAnchor)
            ])

            let overlay = UIStackView()
            overlay.axis = .vertical
            overlay.spacing = 8
            overlay.translatesAutoresizingMaskIntoConstraints = false

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 18.5, maxLines: 2)
            overlay.addArrangedSubview(titleView)
            if let priceRow = buildPriceShopRow(data: data, priceColor: priceColor, priceSize: 28) {
                overlay.addArrangedSubview(priceRow)
            }
            let cta = buildCta(data: data, cornerRadius: 999)
            overlay.addArrangedSubview(cta)
            overlay.setCustomSpacing(16, after: overlay.arrangedSubviews[overlay.arrangedSubviews.count - 2])
            container.addSubview(overlay)

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([bottomC, leadC, trailC])

            scratchOverlay.configure(
                startColor: data.palette.heroEndColor,
                endColor: data.palette.heroStartColor,
                onProgress: { pct in
                    if (1...99).contains(pct) {
                        promptPill.text = UrlAdsStrings.playableScratchProgress(pct)
                    }
                },
                onUnlocked: {
                    promptPill.text = UrlAdsStrings.playableScratchUnlocked
                    revealAllBtn.isHidden = true
                    cta.pulseHighlight()
                }
            )
            revealAllBtn.addAction(UIAction { _ in scratchOverlay.revealImmediately() }, for: .touchUpInside)

            return RenderedVariantHandles(
                productImageView: fullScreenImage,
                videoContainerView: videoContainer,
                titleView: titleView,
                placeholderView: placeholder,
                isPlayable: true,
                onRelease: { scratchOverlay.release() },
                applyInsets: { insets, compact in
                    promptTopC.constant = insets.top + (compact ? 52 : 70)
                    scrimHeight.constant = insets.bottom + (compact ? 250 : 420)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )

        case .playableGiftPicker:
            let veil = UIView()
            veil.translatesAutoresizingMaskIntoConstraints = false
            veil.backgroundColor = UIColor(argb: 0x990B0D12)
            container.addSubview(veil)
            NSLayoutConstraint.activate([
                veil.topAnchor.constraint(equalTo: container.topAnchor),
                veil.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                veil.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                veil.trailingAnchor.constraint(equalTo: container.trailingAnchor)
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

            let stage = UIStackView()
            stage.axis = .vertical
            stage.alignment = .center
            stage.spacing = 18
            stage.translatesAutoresizingMaskIntoConstraints = false

            let promptPill = AffiliateUiPrimitives.buildPill(
                text: UrlAdsStrings.playableGiftPrompt,
                bgColor: UrlAdsColors.affiliateOverlayPill,
                textColor: UrlAdsColors.onDarkPrimary,
                borderColor: data.palette.accentEndColor,
                fontSize: 12.5,
                bold: true
            )
            stage.addArrangedSubview(promptPill)

            let boxesRow = UIStackView()
            boxesRow.axis = .horizontal
            boxesRow.distribution = .fillEqually
            boxesRow.spacing = 10
            boxesRow.translatesAutoresizingMaskIntoConstraints = false

            let overlay = UIStackView()
            overlay.axis = .vertical
            overlay.spacing = 8
            overlay.translatesAutoresizingMaskIntoConstraints = false

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 18.5, maxLines: 2)
            overlay.addArrangedSubview(titleView)
            if let priceRow = buildPriceShopRow(data: data, priceColor: priceColor, priceSize: 28) {
                overlay.addArrangedSubview(priceRow)
            }
            let cta = buildCta(data: data, cornerRadius: 999)
            overlay.addArrangedSubview(cta)
            overlay.setCustomSpacing(16, after: overlay.arrangedSubviews[overlay.arrangedSubviews.count - 2])

            var picked = false
            var boxButtons: [UIButton] = []
            let emojis = ["🎁", "🛍️", "✨"]
            for i in 0..<3 {
                let box = UIButton(type: .custom)
                box.backgroundColor = UrlAdsColors.affiliateGlassSurface
                box.layer.cornerRadius = 20
                box.layer.borderWidth = 1.5
                box.layer.borderColor = data.palette.accentEndColor.cgColor
                box.setTitle("\(emojis[i])\n\(UrlAdsStrings.playableGiftBoxLabel)", for: .normal)
                box.setTitleColor(UrlAdsColors.onDarkPrimary, for: .normal)
                box.titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
                box.titleLabel?.numberOfLines = 2
                box.titleLabel?.textAlignment = .center
                box.heightAnchor.constraint(equalToConstant: 112).isActive = true
                box.addAction(UIAction { _ in
                    guard !picked else { return }
                    picked = true
                    promptPill.text = UrlAdsStrings.playableGiftUnlocked
                    UIView.animate(withDuration: 0.3) { veil.alpha = 0.15 }
                    for (idx, other) in boxButtons.enumerated() {
                        if idx == i {
                            UIView.animate(withDuration: 0.18, animations: {
                                other.transform = CGAffineTransform(scaleX: 1.12, y: 1.12)
                            }, completion: { _ in
                                UIView.animate(withDuration: 0.24, animations: {
                                    other.alpha = 0
                                    other.transform = CGAffineTransform(scaleX: 1.25, y: 1.25)
                                }, completion: { _ in
                                    boxesRow.isHidden = true
                                })
                            })
                        } else {
                            UIView.animate(withDuration: 0.22) {
                                other.alpha = 0
                                other.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
                            }
                        }
                    }
                    cta.pulseHighlight()
                }, for: .touchUpInside)
                boxButtons.append(box)
                boxesRow.addArrangedSubview(box)
            }
            stage.addArrangedSubview(boxesRow)

            container.addSubview(stage)
            container.addSubview(overlay)

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([
                stage.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -40),
                stage.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
                stage.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
                boxesRow.widthAnchor.constraint(equalTo: stage.widthAnchor),
                bottomC, leadC, trailC
            ])

            return RenderedVariantHandles(
                productImageView: fullScreenImage,
                videoContainerView: videoContainer,
                titleView: titleView,
                placeholderView: placeholder,
                isPlayable: true,
                onRelease: {
                    veil.layer.removeAllAnimations()
                    boxButtons.forEach { $0.layer.removeAllAnimations() }
                },
                applyInsets: { insets, compact in
                    scrimHeight.constant = insets.bottom + (compact ? 250 : 420)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )
        }
    }

    private static func buildCta(
        data: AffiliateBindData,
        cornerRadius: CGFloat,
        minHeight: CGFloat = 54
    ) -> GradientButton {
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

    private static func buildPriceShopRow(
        data: AffiliateBindData,
        priceColor: UIColor,
        priceSize: CGFloat
    ) -> UIStackView? {
        guard data.formattedPrice != nil || data.shopText != nil else { return nil }
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 10
        if let price = data.formattedPrice {
            let label = AffiliateUiPrimitives.buildPriceLabel(text: price, color: priceColor, fontSize: priceSize)
            row.addArrangedSubview(label)
        }
        if let shop = data.shopText {
            let pill = AffiliateUiPrimitives.buildPill(
                text: shop,
                bgColor: UrlAdsColors.affiliateOverlayPill,
                textColor: UrlAdsColors.onDarkPrimary,
                borderColor: UrlAdsColors.pillBorder,
                fontSize: 12
            )
            pill.setContentHuggingPriority(.required, for: .horizontal)
            row.addArrangedSubview(pill)
        }
        return row
    }
}
#endif
