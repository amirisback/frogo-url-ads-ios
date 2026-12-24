#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Renders 5 curated full-screen UI variations for Google Play Store interstitial ads
/// (3 editorial + 2 playable).
internal enum PlayStoreVariantRenderer {
    static func render(
        in container: UIView,
        variant: PlayStoreCardVariant,
        data: AffiliateBindData
    ) -> RenderedVariantHandles {
        let resolvedTitle = data.initialTitle ?? UrlAdsStrings.affiliateDefaultTitle
        let halo = AffiliateUiPrimitives.buildRadialHalo(diameter: 360, color: data.palette.badgeBgColor)
        container.addSubview(halo)
        NSLayoutConstraint.activate([
            halo.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            halo.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])

        let (placeholder, loadingRow) = AffiliateUiPrimitives.buildPlaceholder(platform: data.platform, palette: data.palette)
        placeholder.tag = AffiliateCardView.placeholderTag
        loadingRow.tag = AffiliateCardView.loadingRowTag
        container.addSubview(placeholder)
        NSLayoutConstraint.activate([
            placeholder.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            placeholder.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -40)
        ])

        switch variant {
        case .ambientCenterIcon:
            let (iconCard, iconImage, iconSizes) = AffiliateUiPrimitives.buildRoundedIconCard(size: 136, cornerRadius: 30)
            iconCard.isHidden = true
            iconCard.alpha = 0
            iconCard.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
            container.addSubview(iconCard)
            NSLayoutConstraint.activate([
                iconCard.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                iconCard.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -60)
            ])

            let scrim = AffiliateUiPrimitives.buildBottomScrim()
            container.addSubview(scrim)
            let scrimHeight = scrim.heightAnchor.constraint(equalToConstant: 400)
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
            overlay.addArrangedSubview(buildBadgeRow(data: data))

            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 22, maxLines: 2)
            overlay.addArrangedSubview(titleView)

            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 13.5, maxLines: 2)
            overlay.addArrangedSubview(subtitleView)

            let cta = buildCta(data: data, cornerRadius: 999)
            overlay.addArrangedSubview(cta)
            overlay.setCustomSpacing(18, after: subtitleView)
            container.addSubview(overlay)

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([bottomC, leadC, trailC])

            return RenderedVariantHandles(
                appIconImageView: iconImage,
                titleView: titleView,
                subtitleView: subtitleView,
                placeholderView: placeholder,
                iconRevealView: iconCard,
                applyInsets: { insets, compact in
                    iconSizes.forEach { $0.constant = compact ? 92 : 136 }
                    scrimHeight.constant = insets.bottom + (compact ? 250 : 400)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )

        case .playStoreListing:
            let card = AffiliateUiPrimitives.buildRoundedCard(
                cornerRadius: 24,
                bgColor: UrlAdsColors.affiliateSheetSurface,
                borderColor: UrlAdsColors.affiliateCardBorder,
                borderWidth: 1
            )
            container.addSubview(card)

            let stack = UIStackView()
            stack.axis = .vertical
            stack.spacing = 12
            stack.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(stack)

            let headRow = UIStackView()
            headRow.axis = .horizontal
            headRow.alignment = .center
            headRow.spacing = 14
            let (iconCard, iconImage, iconSizes) = AffiliateUiPrimitives.buildRoundedIconCard(size: 76, cornerRadius: 18)
            iconCard.isHidden = true
            iconCard.alpha = 0
            headRow.addArrangedSubview(iconCard)

            let metaCol = UIStackView()
            metaCol.axis = .vertical
            metaCol.spacing = 3
            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 19, maxLines: 2, shadow: false)
            let platformLabel = UILabel()
            platformLabel.text = data.platform.displayName
            platformLabel.textColor = data.palette.accentEndColor
            platformLabel.font = .systemFont(ofSize: 13, weight: .medium)
            metaCol.addArrangedSubview(titleView)
            metaCol.addArrangedSubview(platformLabel)
            headRow.addArrangedSubview(metaCol)
            stack.addArrangedSubview(headRow)

            if let price = data.formattedPrice {
                let priceRow = UIStackView()
                priceRow.axis = .horizontal
                priceRow.addArrangedSubview(
                    AffiliateUiPrimitives.buildPill(
                        text: price,
                        bgColor: UrlAdsColors.affiliateChipBg,
                        textColor: data.palette.accentEndColor,
                        borderColor: UrlAdsColors.pillBorder,
                        bold: true,
                        cornerRadius: 10
                    )
                )
                priceRow.addArrangedSubview(UIView())
                stack.addArrangedSubview(priceRow)
            }

            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 13, maxLines: 2, shadow: false)
            stack.addArrangedSubview(subtitleView)

            let cta = buildCta(data: data, cornerRadius: 12, minHeight: 50)
            stack.addArrangedSubview(cta)

            let bottomC = card.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -22)
            let leadC = card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16)
            let trailC = card.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16)
            NSLayoutConstraint.activate([
                bottomC, leadC, trailC,
                stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 20),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
            ])

            return RenderedVariantHandles(
                appIconImageView: iconImage,
                titleView: titleView,
                subtitleView: subtitleView,
                placeholderView: placeholder,
                iconRevealView: iconCard,
                applyInsets: { insets, compact in
                    iconSizes.forEach { $0.constant = compact ? 58 : 76 }
                    bottomC.constant = -(insets.bottom + (compact ? 14 : 22))
                    leadC.constant = insets.left + 16
                    trailC.constant = -(insets.right + 16)
                }
            )

        case .emeraldAccentCard:
            let card = AffiliateUiPrimitives.buildRoundedCard(
                cornerRadius: 24,
                bgColor: UrlAdsColors.affiliateSheetSurface,
                borderColor: data.palette.accentColor,
                borderWidth: 1.2
            )
            container.addSubview(card)

            let accentBar = GradientView(
                colors: [data.palette.accentColor, data.palette.accentEndColor],
                startPoint: CGPoint(x: 0, y: 0.5),
                endPoint: CGPoint(x: 1, y: 0.5)
            )
            accentBar.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(accentBar)

            let body = UIStackView()
            body.axis = .vertical
            body.spacing = 12
            body.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(body)

            let topRow = UIStackView()
            topRow.axis = .horizontal
            topRow.alignment = .center
            topRow.spacing = 14
            let (iconCard, iconImage, iconSizes) = AffiliateUiPrimitives.buildRoundedIconCard(size: 80, cornerRadius: 20)
            iconCard.isHidden = true
            iconCard.alpha = 0
            topRow.addArrangedSubview(iconCard)

            let col = UIStackView()
            col.axis = .vertical
            col.spacing = 8
            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 19, maxLines: 2, shadow: false)
            col.addArrangedSubview(titleView)
            col.addArrangedSubview(buildBadgeRow(data: data))
            topRow.addArrangedSubview(col)
            body.addArrangedSubview(topRow)

            let divider = UIView()
            divider.backgroundColor = UrlAdsColors.affiliateCardBorder
            divider.heightAnchor.constraint(equalToConstant: 1).isActive = true
            body.addArrangedSubview(divider)

            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 13, maxLines: 2, shadow: false)
            body.addArrangedSubview(subtitleView)
            body.addArrangedSubview(buildCta(data: data, cornerRadius: 999, minHeight: 50))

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
                appIconImageView: iconImage,
                titleView: titleView,
                subtitleView: subtitleView,
                placeholderView: placeholder,
                iconRevealView: iconCard,
                applyInsets: { insets, compact in
                    iconSizes.forEach { $0.constant = compact ? 60 : 80 }
                    bottomC.constant = -(insets.bottom + (compact ? 14 : 22))
                    leadC.constant = insets.left + 16
                    trailC.constant = -(insets.right + 16)
                }
            )

        case .playableTapRhythm:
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

            let scorePill = AffiliateUiPrimitives.buildPill(
                text: UrlAdsStrings.playableRhythmPrompt(0, 5),
                bgColor: UrlAdsColors.affiliateOverlayPill,
                textColor: UrlAdsColors.onDarkPrimary,
                borderColor: data.palette.accentEndColor,
                fontSize: 12.5,
                bold: true
            )
            let rhythmBoard = MiniRhythmTilesView()
            stage.addArrangedSubview(scorePill)
            stage.addArrangedSubview(rhythmBoard)
            container.addSubview(stage)

            let overlay = UIStackView()
            overlay.axis = .vertical
            overlay.spacing = 16
            overlay.translatesAutoresizingMaskIntoConstraints = false

            let headRow = UIStackView()
            headRow.axis = .horizontal
            headRow.alignment = .center
            headRow.spacing = 12
            let (iconCard, iconImage, iconSizes) = AffiliateUiPrimitives.buildRoundedIconCard(size: 64, cornerRadius: 16)
            iconCard.isHidden = true
            iconCard.alpha = 0
            headRow.addArrangedSubview(iconCard)

            let col = UIStackView()
            col.axis = .vertical
            col.spacing = 3
            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 19, maxLines: 2)
            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 12.5, maxLines: 1)
            col.addArrangedSubview(titleView)
            col.addArrangedSubview(subtitleView)
            headRow.addArrangedSubview(col)
            overlay.addArrangedSubview(headRow)

            let cta = buildCta(data: data, cornerRadius: 999)
            overlay.addArrangedSubview(cta)
            container.addSubview(overlay)

            rhythmBoard.configure(
                accentColor: data.palette.accentColor,
                accentEndColor: data.palette.accentEndColor,
                targetGoal: 5,
                onScoreChanged: { score, goal in
                    scorePill.text = UrlAdsStrings.playableRhythmPrompt(score, goal)
                },
                onCompleted: {
                    scorePill.text = UrlAdsStrings.playableRhythmWin
                    cta.pulseHighlight()
                }
            )

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([
                stage.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -40),
                stage.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
                stage.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
                rhythmBoard.widthAnchor.constraint(equalTo: stage.widthAnchor),
                bottomC, leadC, trailC
            ])

            return RenderedVariantHandles(
                appIconImageView: iconImage,
                titleView: titleView,
                subtitleView: subtitleView,
                placeholderView: placeholder,
                iconRevealView: iconCard,
                isPlayable: true,
                onRelease: { rhythmBoard.release() },
                applyInsets: { insets, compact in
                    iconSizes.forEach { $0.constant = compact ? 48 : 64 }
                    scrimHeight.constant = insets.bottom + (compact ? 250 : 420)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )

        case .playableTrySlider:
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
            stage.spacing = 14
            stage.translatesAutoresizingMaskIntoConstraints = false

            let hintPill = AffiliateUiPrimitives.buildPill(
                text: UrlAdsStrings.playableDeckHint(1, 1),
                bgColor: UrlAdsColors.affiliateOverlayPill,
                textColor: UrlAdsColors.onDarkPrimary,
                borderColor: data.palette.accentEndColor,
                fontSize: 12,
                bold: true
            )
            let deck = InteractiveSwipeDeckView()
            deck.isHidden = true
            deck.alpha = 0
            deck.configure(accentColor: data.palette.accentEndColor) { current, total in
                hintPill.text = UrlAdsStrings.playableDeckHint(current, total)
            }
            stage.addArrangedSubview(hintPill)
            stage.addArrangedSubview(deck)
            container.addSubview(stage)

            let deckW = deck.widthAnchor.constraint(equalToConstant: 240)
            let deckH = deck.heightAnchor.constraint(equalToConstant: 340)

            let overlay = UIStackView()
            overlay.axis = .vertical
            overlay.spacing = 14
            overlay.translatesAutoresizingMaskIntoConstraints = false

            let headRow = UIStackView()
            headRow.axis = .horizontal
            headRow.alignment = .center
            headRow.spacing = 12
            let (iconCard, iconImage, iconSizes) = AffiliateUiPrimitives.buildRoundedIconCard(size: 64, cornerRadius: 16)
            iconCard.isHidden = true
            iconCard.alpha = 0
            headRow.addArrangedSubview(iconCard)

            let col = UIStackView()
            col.axis = .vertical
            col.spacing = 3
            let titleView = AffiliateUiPrimitives.buildTitleLabel(text: resolvedTitle, fontSize: 19, maxLines: 2)
            let subtitleView = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 12.5, maxLines: 1)
            col.addArrangedSubview(titleView)
            col.addArrangedSubview(subtitleView)
            headRow.addArrangedSubview(col)
            overlay.addArrangedSubview(headRow)
            overlay.addArrangedSubview(buildCta(data: data, cornerRadius: 999))
            container.addSubview(overlay)

            let bottomC = overlay.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24)
            let leadC = overlay.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20)
            let trailC = overlay.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
            NSLayoutConstraint.activate([
                stage.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                stage.centerYAnchor.constraint(equalTo: container.centerYAnchor, constant: -50),
                deckW, deckH,
                bottomC, leadC, trailC
            ])

            return RenderedVariantHandles(
                appIconImageView: iconImage,
                titleView: titleView,
                subtitleView: subtitleView,
                placeholderView: placeholder,
                iconRevealView: iconCard,
                isPlayable: true,
                onScreenshotsReady: { shots in
                    guard !shots.isEmpty else { return }
                    deck.setScreenshots(shots)
                    deck.isHidden = false
                    UIView.animate(withDuration: 0.26) { deck.alpha = 1 }
                },
                onRelease: { deck.release() },
                applyInsets: { insets, compact in
                    iconSizes.forEach { $0.constant = compact ? 48 : 64 }
                    deckW.constant = compact ? 160 : 240
                    deckH.constant = compact ? 180 : 340
                    scrimHeight.constant = insets.bottom + (compact ? 240 : 420)
                    bottomC.constant = -(insets.bottom + (compact ? 16 : 24))
                    leadC.constant = insets.left + 20
                    trailC.constant = -(insets.right + 20)
                }
            )
        }
    }

    private static func buildBadgeRow(data: AffiliateBindData) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.addArrangedSubview(
            AffiliateUiPrimitives.buildDotBadge(
                text: data.platform.badgeLabel,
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
                    bold: true,
                    insets: UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
                )
            )
        }
        row.addArrangedSubview(UIView())
        return row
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
}
#endif
