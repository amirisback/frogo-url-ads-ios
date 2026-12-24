#if canImport(UIKit) && !os(watchOS)
import UIKit
import AVFoundation

internal struct PlatformPalette {
    let accentColor: UIColor
    let accentEndColor: UIColor
    let accentPressedColor: UIColor
    let badgeBgColor: UIColor
    let ctaTextColor: UIColor
    let heroStartColor: UIColor
    let heroEndColor: UIColor
}

internal struct AffiliateBindData {
    let adItem: UrlAdItem
    let platform: AffiliatePlatform
    let palette: PlatformPalette
    let destinationUrl: String
    let initialTitle: String?
    let formattedPrice: String?
    let soldText: String?
    let shopText: String?
    let ctaLabel: String
    let onCtaClicked: (String) -> Void
}

internal struct RenderedVariantHandles {
    var productImageView: UIImageView? = nil
    var appIconImageView: UIImageView? = nil
    var videoContainerView: UIView? = nil
    var titleView: UILabel
    var subtitleView: UILabel? = nil
    var authorView: UILabel? = nil
    var placeholderView: UIView? = nil
    var iconRevealView: UIView? = nil
    var galleryContainer: UIView? = nil
    var galleryImageViews: [UIImageView] = []
    var isPlayable: Bool = false
    var onScreenshotsReady: (([UIImage]) -> Void)? = nil
    var onHostResume: (() -> Void)? = nil
    var onHostPause: (() -> Void)? = nil
    var onRelease: (() -> Void)? = nil
    var applyInsets: (_ insets: UIEdgeInsets, _ landscapeCompact: Bool) -> Void
}

/// Reusable UIKit gradient view that automatically sizes its `CAGradientLayer`.
internal final class GradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    var gradientLayer: CAGradientLayer { layer as! CAGradientLayer }

    init(colors: [UIColor], startPoint: CGPoint = CGPoint(x: 0.5, y: 0), endPoint: CGPoint = CGPoint(x: 0.5, y: 1)) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        gradientLayer.colors = colors.map(\.cgColor)
        gradientLayer.startPoint = startPoint
        gradientLayer.endPoint = endPoint
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func updateColors(_ colors: [UIColor]) {
        gradientLayer.colors = colors.map(\.cgColor)
    }
}

/// Gradient button enforcing pill/rounded styling and highlight feedback.
internal final class GradientButton: UIButton {
    private let gradientLayer = CAGradientLayer()
    private let cornerRadiusValue: CGFloat
    private let isPill: Bool
    private let normalColors: [CGColor]
    private let pressedColors: [CGColor]
    private var tapHandler: (() -> Void)?

    init(
        title: String,
        startColor: UIColor,
        endColor: UIColor,
        pressedColor: UIColor,
        textColor: UIColor,
        cornerRadius: CGFloat = 999,
        minHeight: CGFloat = 54,
        horizontalPadding: CGFloat = 20,
        onTap: @escaping () -> Void
    ) {
        self.cornerRadiusValue = cornerRadius
        self.isPill = cornerRadius >= 900
        self.normalColors = [startColor.cgColor, endColor.cgColor]
        self.pressedColors = [pressedColor.cgColor, pressedColor.cgColor]
        self.tapHandler = onTap
        super.init(frame: .zero)

        gradientLayer.colors = normalColors
        gradientLayer.startPoint = CGPoint(x: 0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1, y: 0.5)
        layer.insertSublayer(gradientLayer, at: 0)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 4)

        var config = UIButton.Configuration.plain()
        config.title = title
        config.baseForegroundColor = textColor
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: horizontalPadding, bottom: 0, trailing: horizontalPadding)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .systemFont(ofSize: 16, weight: .bold)
            return outgoing
        }
        config.titleLineBreakMode = .byTruncatingTail
        configuration = config
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(greaterThanOrEqualToConstant: minHeight).isActive = true

        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet {
            gradientLayer.colors = isHighlighted ? pressedColors : normalColors
            alpha = isHighlighted ? 0.94 : 1.0
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        let radius = isPill ? bounds.height * 0.5 : cornerRadiusValue
        gradientLayer.cornerRadius = radius
        layer.cornerRadius = radius
    }

    func pulseHighlight() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        UIView.animate(withDuration: 0.18, animations: {
            self.transform = CGAffineTransform(scaleX: 1.05, y: 1.05)
        }, completion: { _ in
            UIView.animate(withDuration: 0.18) {
                self.transform = .identity
            }
        })
    }

    @objc private func handleTap() {
        tapHandler?()
    }
}

/// Padded pill label for badges, sold counts, and prices.
internal final class PaddedLabel: UILabel {
    var contentInsets: UIEdgeInsets

    init(insets: UIEdgeInsets = UIEdgeInsets(top: 4.5, left: 11, bottom: 4.5, right: 11)) {
        self.contentInsets = insets
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: contentInsets))
    }

    override var intrinsicContentSize: CGSize {
        let base = super.intrinsicContentSize
        return CGSize(
            width: base.width + contentInsets.left + contentInsets.right,
            height: base.height + contentInsets.top + contentInsets.bottom
        )
    }
}

internal enum AffiliateUiPrimitives {
    static func resolvePalette(for platform: AffiliatePlatform) -> PlatformPalette {
        switch platform {
        case .shopee:
            return PlatformPalette(
                accentColor: UrlAdsColors.shopeeAccent,
                accentEndColor: UrlAdsColors.shopeeAccentEnd,
                accentPressedColor: UrlAdsColors.shopeePressed,
                badgeBgColor: UrlAdsColors.shopeeTint,
                ctaTextColor: UrlAdsColors.onDarkPrimary,
                heroStartColor: UrlAdsColors.shopeeHeroStart,
                heroEndColor: UrlAdsColors.shopeeHeroEnd
            )
        case .tiktok, .tiktokProduct, .tiktokAccount:
            return PlatformPalette(
                accentColor: UrlAdsColors.tiktokAccent,
                accentEndColor: UrlAdsColors.tiktokAccentEnd,
                accentPressedColor: UrlAdsColors.tiktokPressed,
                badgeBgColor: UrlAdsColors.tiktokTint,
                ctaTextColor: UrlAdsColors.onDarkPrimary,
                heroStartColor: UrlAdsColors.tiktokHeroStart,
                heroEndColor: UrlAdsColors.tiktokHeroEnd
            )
        case .playStore:
            return PlatformPalette(
                accentColor: UrlAdsColors.playstoreAccent,
                accentEndColor: UrlAdsColors.playstoreAccentEnd,
                accentPressedColor: UrlAdsColors.playstorePressed,
                badgeBgColor: UrlAdsColors.playstoreTint,
                ctaTextColor: UrlAdsColors.onDarkPrimary,
                heroStartColor: UrlAdsColors.playstoreHeroStart,
                heroEndColor: UrlAdsColors.playstoreHeroEnd
            )
        case .youtube:
            return PlatformPalette(
                accentColor: UrlAdsColors.youtubeAccent,
                accentEndColor: UrlAdsColors.youtubeAccentEnd,
                accentPressedColor: UrlAdsColors.youtubePressed,
                badgeBgColor: UrlAdsColors.youtubeTint,
                ctaTextColor: UrlAdsColors.onDarkPrimary,
                heroStartColor: UrlAdsColors.youtubeHeroStart,
                heroEndColor: UrlAdsColors.youtubeHeroEnd
            )
        case .instagram:
            return PlatformPalette(
                accentColor: UrlAdsColors.instagramAccent,
                accentEndColor: UrlAdsColors.instagramAccentEnd,
                accentPressedColor: UrlAdsColors.instagramPressed,
                badgeBgColor: UrlAdsColors.instagramTint,
                ctaTextColor: UrlAdsColors.onDarkPrimary,
                heroStartColor: UrlAdsColors.instagramHeroStart,
                heroEndColor: UrlAdsColors.instagramHeroEnd
            )
        case .x:
            return PlatformPalette(
                accentColor: UrlAdsColors.xAccent,
                accentEndColor: UrlAdsColors.xAccentEnd,
                accentPressedColor: UrlAdsColors.xPressed,
                badgeBgColor: UrlAdsColors.xTint,
                ctaTextColor: UrlAdsColors.ctaButtonText,
                heroStartColor: UrlAdsColors.xHeroStart,
                heroEndColor: UrlAdsColors.xHeroEnd
            )
        case .lynkId:
            return PlatformPalette(
                accentColor: UrlAdsColors.lynkidAccent,
                accentEndColor: UrlAdsColors.lynkidAccentEnd,
                accentPressedColor: UrlAdsColors.lynkidPressed,
                badgeBgColor: UrlAdsColors.lynkidTint,
                ctaTextColor: UrlAdsColors.onDarkPrimary,
                heroStartColor: UrlAdsColors.lynkidHeroStart,
                heroEndColor: UrlAdsColors.lynkidHeroEnd
            )
        case .tokopedia, .tokopediaStore:
            return PlatformPalette(
                accentColor: UrlAdsColors.tokopediaAccent,
                accentEndColor: UrlAdsColors.tokopediaAccentEnd,
                accentPressedColor: UrlAdsColors.tokopediaPressed,
                badgeBgColor: UrlAdsColors.tokopediaTint,
                ctaTextColor: UrlAdsColors.onDarkPrimary,
                heroStartColor: UrlAdsColors.tokopediaHeroStart,
                heroEndColor: UrlAdsColors.tokopediaHeroEnd
            )
        case .other:
            return PlatformPalette(
                accentColor: UrlAdsColors.ctaButtonBg,
                accentEndColor: UrlAdsColors.ctaButtonBgPressed,
                accentPressedColor: UrlAdsColors.ctaButtonBgPressed,
                badgeBgColor: UrlAdsColors.affiliateChipBg,
                ctaTextColor: UrlAdsColors.ctaButtonText,
                heroStartColor: UrlAdsColors.otherHeroStart,
                heroEndColor: UrlAdsColors.otherHeroEnd
            )
        }
    }

    static func buildRadialHalo(diameter: CGFloat, color: UIColor, alpha: CGFloat = 0.85) -> UIView {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isUserInteractionEnabled = false
        view.alpha = alpha
        let gradient = CAGradientLayer()
        gradient.type = .radial
        gradient.colors = [color.cgColor, color.withAlphaComponent(0).cgColor]
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.frame = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        view.layer.addSublayer(gradient)
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: diameter),
            view.heightAnchor.constraint(equalToConstant: diameter)
        ])
        return view
    }

    static func buildBottomScrim(colors: [UIColor]? = nil) -> GradientView {
        let defaultColors = [
            UIColor(argb: 0x000B0D12),
            UIColor(argb: 0x800B0D12),
            UIColor(argb: 0xD90B0D12),
            UIColor(argb: 0xF50B0D12)
        ]
        let view = GradientView(colors: colors ?? defaultColors)
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }

    static func platformMonogram(for platform: AffiliatePlatform) -> String {
        switch platform {
        case .shopee: return "S"
        case .tiktok, .tiktokProduct, .tiktokAccount: return "♪"
        case .playStore, .youtube: return "▶"
        case .instagram: return "IG"
        case .x: return "𝕏"
        case .lynkId: return "L"
        case .tokopedia, .tokopediaStore: return "T"
        case .other: return "★"
        }
    }

    static func buildPlaceholder(platform: AffiliatePlatform, palette: PlatformPalette) -> (container: UIView, loadingRow: UIView) {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isUserInteractionEnabled = false

        let tileContainer = GradientView(
            colors: [palette.accentColor, palette.accentEndColor],
            startPoint: CGPoint(x: 0, y: 0),
            endPoint: CGPoint(x: 1, y: 1)
        )
        tileContainer.translatesAutoresizingMaskIntoConstraints = false
        tileContainer.layer.cornerRadius = 24
        tileContainer.layer.masksToBounds = true
        tileContainer.layer.borderWidth = 2
        tileContainer.layer.borderColor = UrlAdsColors.affiliateFrameBorder.cgColor

        let monogramLabel = UILabel()
        monogramLabel.text = platformMonogram(for: platform)
        monogramLabel.textColor = UrlAdsColors.onDarkPrimary
        monogramLabel.font = .systemFont(ofSize: 40, weight: .bold)
        monogramLabel.textAlignment = .center
        monogramLabel.translatesAutoresizingMaskIntoConstraints = false
        tileContainer.addSubview(monogramLabel)
        NSLayoutConstraint.activate([
            tileContainer.widthAnchor.constraint(equalToConstant: 92),
            tileContainer.heightAnchor.constraint(equalToConstant: 92),
            monogramLabel.centerXAnchor.constraint(equalTo: tileContainer.centerXAnchor),
            monogramLabel.centerYAnchor.constraint(equalTo: tileContainer.centerYAnchor)
        ])

        let loadingRow = UIStackView()
        loadingRow.axis = .horizontal
        loadingRow.alignment = .center
        loadingRow.spacing = 8

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.color = UrlAdsColors.onDarkSecondary
        spinner.startAnimating()

        let loadingLabel = UILabel()
        loadingLabel.text = UrlAdsStrings.affiliateLoadingMedia
        loadingLabel.textColor = UrlAdsColors.onDarkSecondary
        loadingLabel.font = .systemFont(ofSize: 12.5)

        loadingRow.addArrangedSubview(spinner)
        loadingRow.addArrangedSubview(loadingLabel)

        stack.addArrangedSubview(tileContainer)
        stack.addArrangedSubview(loadingRow)
        return (stack, loadingRow)
    }

    static func buildRoundedCard(
        cornerRadius: CGFloat,
        bgColor: UIColor,
        borderColor: UIColor,
        borderWidth: CGFloat = 1.2
    ) -> UIView {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = bgColor
        view.layer.cornerRadius = cornerRadius
        view.layer.borderWidth = borderWidth
        view.layer.borderColor = borderColor.cgColor
        view.layer.masksToBounds = true
        return view
    }

    static func buildRoundedIconCard(size: CGFloat, cornerRadius: CGFloat = 28) -> (container: UIView, imageView: UIImageView, sizeConstraints: [NSLayoutConstraint]) {
        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = UrlAdsColors.affiliateCardSurface
        card.layer.cornerRadius = cornerRadius
        card.layer.borderWidth = 1.5
        card.layer.borderColor = UrlAdsColors.affiliateFrameBorder.cgColor
        card.layer.masksToBounds = true

        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        card.addSubview(imageView)

        let wConstraint = card.widthAnchor.constraint(equalToConstant: size)
        let hConstraint = card.heightAnchor.constraint(equalToConstant: size)
        NSLayoutConstraint.activate([
            wConstraint, hConstraint,
            imageView.topAnchor.constraint(equalTo: card.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: card.trailingAnchor)
        ])
        return (card, imageView, [wConstraint, hConstraint])
    }

    static func buildCircularAvatarRing(
        size: CGFloat,
        ringColors: [UIColor],
        monogram: String,
        monogramBgColors: [UIColor]
    ) -> (ring: UIView, avatarImage: UIImageView, sizeConstraints: [NSLayoutConstraint]) {
        let ring = GradientView(colors: ringColors, startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 1, y: 1))
        ring.translatesAutoresizingMaskIntoConstraints = false
        ring.layer.cornerRadius = size * 0.5
        ring.layer.masksToBounds = true

        let hole = UIView()
        hole.translatesAutoresizingMaskIntoConstraints = false
        hole.backgroundColor = UrlAdsColors.backdropCanvas
        hole.layer.cornerRadius = (size - 8) * 0.5
        hole.layer.masksToBounds = true

        let inner = GradientView(colors: monogramBgColors, startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 1, y: 1))
        inner.translatesAutoresizingMaskIntoConstraints = false
        inner.layer.cornerRadius = (size - 14) * 0.5
        inner.layer.masksToBounds = true

        let label = UILabel()
        label.text = monogram
        label.textColor = UrlAdsColors.onDarkPrimary
        label.font = .systemFont(ofSize: size < 90 ? 26 : 42, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false

        let avatar = UIImageView()
        avatar.translatesAutoresizingMaskIntoConstraints = false
        avatar.contentMode = .scaleAspectFill
        avatar.clipsToBounds = true
        avatar.alpha = 0
        avatar.isHidden = true

        inner.addSubview(label)
        inner.addSubview(avatar)
        hole.addSubview(inner)
        ring.addSubview(hole)

        let wC = ring.widthAnchor.constraint(equalToConstant: size)
        let hC = ring.heightAnchor.constraint(equalToConstant: size)
        NSLayoutConstraint.activate([
            wC, hC,
            hole.topAnchor.constraint(equalTo: ring.topAnchor, constant: 4),
            hole.bottomAnchor.constraint(equalTo: ring.bottomAnchor, constant: -4),
            hole.leadingAnchor.constraint(equalTo: ring.leadingAnchor, constant: 4),
            hole.trailingAnchor.constraint(equalTo: ring.trailingAnchor, constant: -4),
            inner.topAnchor.constraint(equalTo: hole.topAnchor, constant: 3),
            inner.bottomAnchor.constraint(equalTo: hole.bottomAnchor, constant: -3),
            inner.leadingAnchor.constraint(equalTo: hole.leadingAnchor, constant: 3),
            inner.trailingAnchor.constraint(equalTo: hole.trailingAnchor, constant: -3),
            label.centerXAnchor.constraint(equalTo: inner.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: inner.centerYAnchor),
            avatar.topAnchor.constraint(equalTo: inner.topAnchor),
            avatar.bottomAnchor.constraint(equalTo: inner.bottomAnchor),
            avatar.leadingAnchor.constraint(equalTo: inner.leadingAnchor),
            avatar.trailingAnchor.constraint(equalTo: inner.trailingAnchor)
        ])
        return (ring, avatar, [wC, hC])
    }

    static func buildMediaGalleryStrip(
        tileCount: Int = 3,
        tileHeight: CGFloat = 64,
        showPlayBadge: Bool = false,
        accentColor: UIColor = UrlAdsColors.affiliateFrameBorder
    ) -> (row: UIStackView, imageViews: [UIImageView]) {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        row.isHidden = true
        row.alpha = 0

        var images: [UIImageView] = []
        for _ in 0..<tileCount {
            let tile = UIView()
            tile.backgroundColor = UrlAdsColors.affiliateCardSurface
            tile.layer.cornerRadius = 12
            tile.layer.borderWidth = 1
            tile.layer.borderColor = UrlAdsColors.affiliateFrameBorder.cgColor
            tile.layer.masksToBounds = true
            tile.heightAnchor.constraint(equalToConstant: tileHeight).isActive = true

            let img = UIImageView()
            img.translatesAutoresizingMaskIntoConstraints = false
            img.contentMode = .scaleAspectFill
            img.clipsToBounds = true
            tile.addSubview(img)
            NSLayoutConstraint.activate([
                img.topAnchor.constraint(equalTo: tile.topAnchor),
                img.bottomAnchor.constraint(equalTo: tile.bottomAnchor),
                img.leadingAnchor.constraint(equalTo: tile.leadingAnchor),
                img.trailingAnchor.constraint(equalTo: tile.trailingAnchor)
            ])

            if showPlayBadge {
                let play = UILabel()
                play.text = "▶"
                play.textColor = UrlAdsColors.onDarkPrimary
                play.font = .systemFont(ofSize: 10, weight: .bold)
                play.textAlignment = .center
                play.backgroundColor = UIColor(argb: 0xA6000000)
                play.layer.cornerRadius = 12
                play.layer.borderWidth = 1
                play.layer.borderColor = accentColor.cgColor
                play.layer.masksToBounds = true
                play.translatesAutoresizingMaskIntoConstraints = false
                tile.addSubview(play)
                NSLayoutConstraint.activate([
                    play.widthAnchor.constraint(equalToConstant: 24),
                    play.heightAnchor.constraint(equalToConstant: 24),
                    play.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
                    play.centerYAnchor.constraint(equalTo: tile.centerYAnchor)
                ])
            }
            row.addArrangedSubview(tile)
            images.append(img)
        }
        return (row, images)
    }

    static func buildPill(
        text: String,
        bgColor: UIColor,
        textColor: UIColor,
        borderColor: UIColor? = nil,
        fontSize: CGFloat = 11.5,
        bold: Bool = false,
        cornerRadius: CGFloat = 12,
        insets: UIEdgeInsets = UIEdgeInsets(top: 4.5, left: 11, bottom: 4.5, right: 11)
    ) -> PaddedLabel {
        let label = PaddedLabel(insets: insets)
        label.text = text
        label.textColor = textColor
        label.font = .systemFont(ofSize: fontSize, weight: bold ? .bold : .medium)
        label.backgroundColor = bgColor
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.layer.cornerRadius = cornerRadius
        label.layer.masksToBounds = true
        if let borderColor {
            label.layer.borderWidth = 1
            label.layer.borderColor = borderColor.cgColor
        }
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }

    static func buildDotBadge(
        text: String,
        dotColor: UIColor,
        bgColor: UIColor,
        borderColor: UIColor
    ) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.backgroundColor = bgColor
        container.layer.cornerRadius = 12
        container.layer.borderWidth = 1
        container.layer.borderColor = borderColor.cgColor

        let dot = UIView()
        dot.backgroundColor = dotColor
        dot.layer.cornerRadius = 3
        dot.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = text
        label.textColor = UrlAdsColors.onDarkPrimary
        label.font = .systemFont(ofSize: 10.5, weight: .bold)
        label.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(dot)
        container.addSubview(label)
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 6),
            dot.heightAnchor.constraint(equalToConstant: 6),
            dot.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 10),
            dot.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 5),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -5)
        ])
        return container
    }

    static func buildTitleLabel(
        text: String,
        fontSize: CGFloat = 19,
        maxLines: Int = 3,
        alignment: NSTextAlignment = .left,
        shadow: Bool = true
    ) -> UILabel {
        let label = UILabel()
        label.text = text
        label.textColor = UrlAdsColors.onDarkPrimary
        label.font = .systemFont(ofSize: fontSize, weight: .bold)
        label.numberOfLines = maxLines
        label.lineBreakMode = .byTruncatingTail
        label.textAlignment = alignment
        label.translatesAutoresizingMaskIntoConstraints = false
        if shadow {
            label.layer.shadowColor = UIColor.black.cgColor
            label.layer.shadowOpacity = 0.65
            label.layer.shadowRadius = 4
            label.layer.shadowOffset = CGSize(width: 0, height: 1)
        }
        return label
    }

    static func buildSubtitleLabel(
        fontSize: CGFloat = 13.5,
        maxLines: Int = 2,
        alignment: NSTextAlignment = .left,
        shadow: Bool = true
    ) -> UILabel {
        let label = UILabel()
        label.isHidden = true
        label.textColor = UrlAdsColors.onDarkSecondary
        label.font = .systemFont(ofSize: fontSize)
        label.numberOfLines = maxLines
        label.lineBreakMode = .byTruncatingTail
        label.textAlignment = alignment
        label.translatesAutoresizingMaskIntoConstraints = false
        if shadow {
            label.layer.shadowColor = UIColor.black.cgColor
            label.layer.shadowOpacity = 0.6
            label.layer.shadowRadius = 3
            label.layer.shadowOffset = CGSize(width: 0, height: 1)
        }
        return label
    }

    static func buildPriceLabel(
        text: String,
        color: UIColor,
        fontSize: CGFloat = 28,
        shadow: Bool = true
    ) -> UILabel {
        let label = UILabel()
        label.text = text
        label.textColor = color
        label.font = .systemFont(ofSize: fontSize, weight: .bold)
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        if shadow {
            label.layer.shadowColor = UIColor.black.cgColor
            label.layer.shadowOpacity = 0.65
            label.layer.shadowRadius = 4
            label.layer.shadowOffset = CGSize(width: 0, height: 1)
        }
        return label
    }
}
#endif
