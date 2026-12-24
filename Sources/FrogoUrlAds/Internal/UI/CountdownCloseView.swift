#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Pure UIKit implementation of the 48pt x 48pt minimum touch target Countdown -> Close (`X`)
/// control with zero layout shift between states and VoiceOver accessibility labels.
internal final class CountdownCloseView: UIControl {
    private let visualDiameter: CGFloat = 36
    private let ringStroke: CGFloat = 2.5
    private let borderStroke: CGFloat = 1.0
    private let closeIconHalfSpan: CGFloat = 6.5
    private let closeIconStroke: CGFloat = 2.0

    private var isCloseReady: Bool = false
    private var progressFraction: CGFloat = 1.0
    private var displayedSeconds: Int = 0

    var onCloseTap: (() -> Void)?

    override var isHighlighted: Bool {
        didSet { setNeedsDisplay() }
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: 48, height: 48)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isAccessibilityElement = true
        accessibilityTraits = .button
        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updateCountdown(remainingMillis: Int64, totalMillis: Int64) {
        let remainingSec: Int
        if remainingMillis <= 0 {
            remainingSec = 0
        } else {
            remainingSec = max(1, Int(ceil(Double(remainingMillis) / 1_000.0)))
        }
        let fraction: CGFloat
        if totalMillis > 0 {
            fraction = CGFloat(min(max(Double(remainingMillis) / Double(totalMillis), 0.0), 1.0))
        } else {
            fraction = 0
        }

        let wasCloseReady = isCloseReady
        let secChanged = remainingSec != displayedSeconds || (remainingSec == 0) != isCloseReady

        isCloseReady = remainingSec == 0
        displayedSeconds = remainingSec
        progressFraction = fraction

        if secChanged {
            accessibilityLabel = isCloseReady
                ? UrlAdsStrings.cdCloseAd
                : UrlAdsStrings.cdCountdownSeconds(remainingSec)
        }

        if !wasCloseReady && isCloseReady && !UIAccessibility.isReduceMotionEnabled {
            transform = CGAffineTransform(scaleX: 0.90, y: 0.90)
            UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut]) {
                self.transform = .identity
            }
        }

        setNeedsDisplay()
    }

    func playLockedFeedback() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.duration = 0.16
        animation.values = [0, -4, 4, -2, 0]
        layer.add(animation, forKey: "lockedShake")
    }

    @objc private func handleTap() {
        guard isCloseReady else { return }
        onCloseTap?()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = min(visualDiameter, min(bounds.width, bounds.height)) * 0.5
        let circleRect = CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        )

        if isCloseReady {
            ctx.setFillColor((isHighlighted ? UrlAdsColors.closeSurfacePressed : UrlAdsColors.closeSurface).cgColor)
            ctx.fillEllipse(in: circleRect)

            ctx.setStrokeColor(UrlAdsColors.closeBorder.cgColor)
            ctx.setLineWidth(borderStroke)
            ctx.strokeEllipse(in: circleRect.insetBy(dx: borderStroke * 0.5, dy: borderStroke * 0.5))

            ctx.setStrokeColor(UrlAdsColors.onDarkPrimary.cgColor)
            ctx.setLineWidth(closeIconStroke)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: center.x - closeIconHalfSpan, y: center.y - closeIconHalfSpan))
            ctx.addLine(to: CGPoint(x: center.x + closeIconHalfSpan, y: center.y + closeIconHalfSpan))
            ctx.move(to: CGPoint(x: center.x + closeIconHalfSpan, y: center.y - closeIconHalfSpan))
            ctx.addLine(to: CGPoint(x: center.x - closeIconHalfSpan, y: center.y + closeIconHalfSpan))
            ctx.strokePath()
        } else {
            ctx.setFillColor(UrlAdsColors.pillSurface.cgColor)
            ctx.fillEllipse(in: circleRect)

            ctx.setStrokeColor(UrlAdsColors.pillBorder.cgColor)
            ctx.setLineWidth(borderStroke)
            ctx.strokeEllipse(in: circleRect.insetBy(dx: borderStroke * 0.5, dy: borderStroke * 0.5))

            let ringRadius = radius - (ringStroke * 0.5 + borderStroke)
            ctx.setStrokeColor(UrlAdsColors.countdownTrack.cgColor)
            ctx.setLineWidth(ringStroke)
            ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            ctx.strokePath()

            let startAngle = -CGFloat.pi / 2
            let endAngle = startAngle + (.pi * 2 * progressFraction)
            ctx.setStrokeColor(UrlAdsColors.onDarkPrimary.cgColor)
            ctx.setLineWidth(ringStroke)
            ctx.setLineCap(.round)
            ctx.addArc(center: center, radius: ringRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
            ctx.strokePath()

            let label = "\(displayedSeconds)"
            let font = UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UrlAdsColors.onDarkPrimary
            ]
            let size = (label as NSString).size(withAttributes: attrs)
            let textOrigin = CGPoint(x: center.x - size.width * 0.5, y: center.y - size.height * 0.5)
            (label as NSString).draw(at: textOrigin, withAttributes: attrs)
        }
    }
}
#endif
