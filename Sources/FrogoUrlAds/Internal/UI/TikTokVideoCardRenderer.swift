#if canImport(UIKit) && canImport(WebKit) && !os(watchOS)
import UIKit
import WebKit

/// Card for ads with a TikTok video. The official Embed Player and the product details sit
/// next to each other so nothing covers TikTok's player.
internal enum TikTokVideoCardRenderer {
    static func render(
        in container: UIView,
        data: AffiliateBindData,
        videoId: String,
        config: UrlAdsConfig
    ) -> RenderedVariantHandles {
        let rootStack = UIStackView()
        rootStack.axis = .vertical
        rootStack.alignment = .fill
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        rootStack.backgroundColor = UrlAdsColors.backdropCanvas

        let stage = UIView()
        stage.translatesAutoresizingMaskIntoConstraints = false

        let (placeholder, loadingRow) = AffiliateUiPrimitives.buildPlaceholder(platform: data.platform, palette: data.palette)
        placeholder.tag = AffiliateCardView.placeholderTag
        loadingRow.tag = AffiliateCardView.loadingRowTag
        stage.addSubview(placeholder)

        let fallbackImage = UIImageView()
        fallbackImage.translatesAutoresizingMaskIntoConstraints = false
        fallbackImage.contentMode = .scaleAspectFit
        fallbackImage.alpha = 0
        stage.addSubview(fallbackImage)

        let created = TikTokEmbedPlayer.createView(videoId: videoId, config: config, onLinkTapped: data.onCtaClicked)
        let playerWebView = created.webView
        // Retain weak navigationDelegate for the lifetime of the card.
        let retainedDelegate: TikTokEmbedPlayer.PlayerNavigationDelegate? = created.delegate
        playerWebView.translatesAutoresizingMaskIntoConstraints = false
        stage.addSubview(playerWebView)

        NSLayoutConstraint.activate([
            placeholder.centerXAnchor.constraint(equalTo: stage.centerXAnchor),
            placeholder.centerYAnchor.constraint(equalTo: stage.centerYAnchor),
            fallbackImage.topAnchor.constraint(equalTo: stage.topAnchor),
            fallbackImage.bottomAnchor.constraint(equalTo: stage.bottomAnchor),
            fallbackImage.leadingAnchor.constraint(equalTo: stage.leadingAnchor),
            fallbackImage.trailingAnchor.constraint(equalTo: stage.trailingAnchor),
            playerWebView.topAnchor.constraint(equalTo: stage.topAnchor),
            playerWebView.bottomAnchor.constraint(equalTo: stage.bottomAnchor),
            playerWebView.leadingAnchor.constraint(equalTo: stage.leadingAnchor),
            playerWebView.trailingAnchor.constraint(equalTo: stage.trailingAnchor)
        ])

        let detailsWrapper = UIView()
        detailsWrapper.translatesAutoresizingMaskIntoConstraints = false

        let details = UIStackView()
        details.axis = .vertical
        details.spacing = 6
        details.translatesAutoresizingMaskIntoConstraints = false

        let titleView = AffiliateUiPrimitives.buildTitleLabel(
            text: data.initialTitle ?? UrlAdsStrings.affiliateDefaultTitle,
            fontSize: 17.5,
            maxLines: 2,
            shadow: false
        )
        details.addArrangedSubview(titleView)

        if let price = data.formattedPrice {
            details.addArrangedSubview(
                AffiliateUiPrimitives.buildPriceLabel(
                    text: price,
                    color: data.palette.accentEndColor,
                    fontSize: 24,
                    shadow: false
                )
            )
        }

        let metaParts = [data.soldText.map { UrlAdsStrings.affiliateSoldFormat($0) }, data.shopText].compactMap { $0 }
        if !metaParts.isEmpty {
            let metaLabel = AffiliateUiPrimitives.buildSubtitleLabel(fontSize: 12.5, maxLines: 1, shadow: false)
            metaLabel.text = metaParts.joined(separator: "  •  ")
            metaLabel.isHidden = false
            details.addArrangedSubview(metaLabel)
        }

        let cta = GradientButton(
            title: data.ctaLabel,
            startColor: data.palette.accentColor,
            endColor: data.palette.accentEndColor,
            pressedColor: data.palette.accentPressedColor,
            textColor: data.palette.ctaTextColor,
            minHeight: 52,
            onTap: { data.onCtaClicked(data.destinationUrl) }
        )
        details.addArrangedSubview(cta)
        details.setCustomSpacing(14, after: details.arrangedSubviews[details.arrangedSubviews.count - 2])

        detailsWrapper.addSubview(details)
        let detailsBottom = details.bottomAnchor.constraint(equalTo: detailsWrapper.bottomAnchor, constant: -20)
        NSLayoutConstraint.activate([
            details.topAnchor.constraint(greaterThanOrEqualTo: detailsWrapper.topAnchor, constant: 14),
            details.centerYAnchor.constraint(equalTo: detailsWrapper.centerYAnchor).withPriority(.defaultLow),
            details.leadingAnchor.constraint(equalTo: detailsWrapper.leadingAnchor, constant: 20),
            details.trailingAnchor.constraint(equalTo: detailsWrapper.trailingAnchor, constant: -20),
            detailsBottom
        ])

        rootStack.addArrangedSubview(stage)
        rootStack.addArrangedSubview(detailsWrapper)
        container.addSubview(rootStack)

        let topC = rootStack.topAnchor.constraint(equalTo: container.topAnchor, constant: 68)
        let bottomC = rootStack.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        let leadC = rootStack.leadingAnchor.constraint(equalTo: container.leadingAnchor)
        let trailC = rootStack.trailingAnchor.constraint(equalTo: container.trailingAnchor)
        NSLayoutConstraint.activate([topC, bottomC, leadC, trailC])

        return RenderedVariantHandles(
            productImageView: fallbackImage,
            titleView: titleView,
            placeholderView: placeholder,
            onRelease: {
                _ = retainedDelegate
                TikTokEmbedPlayer.release(playerWebView)
            },
            applyInsets: { insets, compact in
                rootStack.axis = compact ? .horizontal : .vertical
                rootStack.distribution = compact ? .fillEqually : .fill
                topC.constant = insets.top + (compact ? 56 : 68)
                bottomC.constant = -insets.bottom
                leadC.constant = insets.left
                trailC.constant = -insets.right
                detailsBottom.constant = -(compact ? 12 : 20)
            }
        )
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}
#endif
