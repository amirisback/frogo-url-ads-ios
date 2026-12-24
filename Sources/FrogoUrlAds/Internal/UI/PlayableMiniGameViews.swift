#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Interactive finger-scratch foil overlay for Shopee playable ad #1 (`playableScratchReveal`).
internal final class ScratchRevealOverlayView: UIView {
    private var startColor: UIColor = UrlAdsColors.shopeeHeroEnd
    private var endColor: UIColor = UrlAdsColors.shopeeHeroStart
    private var onProgress: (Int) -> Void = { _ in }
    private var onUnlocked: () -> Void = {}

    private var foilImage: UIImage?
    private let gridCols = 12
    private let gridRows = 16
    private var touchedCells: [Bool]
    private var touchedCount = 0
    private var unlocked = false
    private var lastPoint: CGPoint?

    override init(frame: CGRect) {
        self.touchedCells = Array(repeating: false, count: gridCols * gridRows)
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(
        startColor: UIColor,
        endColor: UIColor,
        onProgress: @escaping (Int) -> Void,
        onUnlocked: @escaping () -> Void
    ) {
        self.startColor = startColor
        self.endColor = endColor
        self.onProgress = onProgress
        self.onUnlocked = onUnlocked
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !unlocked, bounds.width > 0, bounds.height > 0, foilImage == nil else { return }
        buildFoilImage(size: bounds.size)
        setNeedsDisplay()
    }

    private func buildFoilImage(size: CGSize) {
        let renderer = UIGraphicsImageRenderer(size: size)
        foilImage = renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [startColor.cgColor, endColor.cgColor, startColor.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1]) {
                cg.drawLinearGradient(
                    gradient,
                    start: .zero,
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }
            cg.setStrokeColor(UIColor(argb: 0x1AFFFFFF).cgColor)
            cg.setLineWidth(14)
            var offset: CGFloat = -size.height
            while offset < size.width + size.height {
                cg.move(to: CGPoint(x: offset, y: 0))
                cg.addLine(to: CGPoint(x: offset + size.height, y: size.height))
                offset += 56
            }
            cg.strokePath()

            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 44),
                .foregroundColor: UIColor(argb: 0xCCFFFFFF)
            ]
            let cue = "✨" as NSString
            let cueSize = cue.size(withAttributes: attrs)
            cue.draw(at: CGPoint(x: (size.width - cueSize.width) * 0.5, y: size.height * 0.40), withAttributes: attrs)
        }
    }

    override func draw(_ rect: CGRect) {
        foilImage?.draw(in: bounds)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !unlocked, let point = touches.first?.location(in: self) else { return }
        lastPoint = point
        erase(from: point, to: point)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !unlocked, let point = touches.first?.location(in: self) else { return }
        let start = lastPoint ?? point
        erase(from: start, to: point)
        lastPoint = point
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        lastPoint = nil
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        lastPoint = nil
    }

    private func erase(from start: CGPoint, to end: CGPoint) {
        guard let current = foilImage, bounds.width > 0, bounds.height > 0 else { return }
        let renderer = UIGraphicsImageRenderer(size: bounds.size)
        foilImage = renderer.image { ctx in
            current.draw(at: .zero)
            let cg = ctx.cgContext
            cg.setBlendMode(.clear)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            cg.setLineWidth(46)
            cg.move(to: start)
            cg.addLine(to: end)
            cg.strokePath()
        }
        markCells(at: end)
        setNeedsDisplay()
    }

    private func markCells(at point: CGPoint) {
        guard bounds.width > 0, bounds.height > 0, !unlocked else { return }
        let col = min(max(Int((point.x / bounds.width) * CGFloat(gridCols)), 0), gridCols - 1)
        let row = min(max(Int((point.y / bounds.height) * CGFloat(gridRows)), 0), gridRows - 1)
        for r in max(0, row - 1)...min(gridRows - 1, row + 1) {
            for c in max(0, col - 1)...min(gridCols - 1, col + 1) {
                let idx = r * gridCols + c
                if !touchedCells[idx] {
                    touchedCells[idx] = true
                    touchedCount += 1
                }
            }
        }
        let pct = min(max((touchedCount * 100) / touchedCells.count, 0), 100)
        onProgress(pct)
        if pct >= 36 {
            revealImmediately()
        }
    }

    func revealImmediately() {
        guard !unlocked else { return }
        unlocked = true
        onProgress(100)
        UIView.animate(withDuration: 0.26, animations: {
            self.alpha = 0
        }, completion: { _ in
            self.isHidden = true
            self.foilImage = nil
        })
        onUnlocked()
    }

    func release() {
        layer.removeAllAnimations()
        foilImage = nil
    }
}

/// Interactive 3-lane arcade tap mini-game for Play Store playable ad #1 (`playableTapRhythm`).
internal final class MiniRhythmTilesView: UIStackView {
    private var accentColor: UIColor = UrlAdsColors.playstoreAccent
    private var accentEndColor: UIColor = UrlAdsColors.playstoreAccentEnd
    private var targetGoal = 5
    private var onScoreChanged: (Int, Int) -> Void = { _, _ in }
    private var onCompleted: () -> Void = {}
    private var laneButtons: [UIButton] = []
    private var activeLane = 1
    private var score = 0
    private var completed = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .horizontal
        distribution = .fillEqually
        spacing = 10
        translatesAutoresizingMaskIntoConstraints = false

        for lane in 0..<3 {
            let button = UIButton(type: .custom)
            button.tag = lane
            button.layer.cornerRadius = 18
            button.layer.masksToBounds = true
            button.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
            button.setTitleColor(UrlAdsColors.onDarkPrimary, for: .normal)
            button.heightAnchor.constraint(equalToConstant: 112).isActive = true
            button.addTarget(self, action: #selector(handleLaneTap(_:)), for: .touchUpInside)
            laneButtons.append(button)
            addArrangedSubview(button)
        }
        renderLanes()
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(
        accentColor: UIColor,
        accentEndColor: UIColor,
        targetGoal: Int = 5,
        onScoreChanged: @escaping (Int, Int) -> Void,
        onCompleted: @escaping () -> Void
    ) {
        self.accentColor = accentColor
        self.accentEndColor = accentEndColor
        self.targetGoal = targetGoal
        self.onScoreChanged = onScoreChanged
        self.onCompleted = onCompleted
        renderLanes()
    }

    @objc private func handleLaneTap(_ sender: UIButton) {
        let lane = sender.tag
        guard !completed, lane == activeLane else { return }
        score += 1
        sender.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        UIView.animate(withDuration: 0.18) { sender.transform = .identity }

        onScoreChanged(score, targetGoal)
        if score >= targetGoal {
            completed = true
            renderLanes()
            onCompleted()
            return
        }
        let candidates = (0..<3).filter { $0 != activeLane }
        activeLane = candidates.randomElement() ?? 0
        renderLanes()
    }

    private func renderLanes() {
        for (idx, button) in laneButtons.enumerated() {
            let isLit = completed || idx == activeLane
            button.backgroundColor = isLit ? accentColor : UrlAdsColors.affiliateGlassSurface
            button.layer.borderWidth = isLit ? 2 : 1
            button.layer.borderColor = (isLit ? UrlAdsColors.onDarkPrimary : UrlAdsColors.affiliateCardBorder).cgColor
            button.setTitle(isLit ? (completed ? "★" : UrlAdsStrings.playableRhythmTap) : "", for: .normal)
        }
    }

    func release() {
        laneButtons.forEach { $0.layer.removeAllAnimations() }
    }
}

/// Interactive swipe/tap card stack for Play Store playable ad #2 (`playableTrySlider`).
internal final class InteractiveSwipeDeckView: UIView {
    private var onIndexChanged: (Int, Int) -> Void = { _, _ in }
    private var images: [UIImage] = []
    private var currentIndex = 0

    private let backCard = UIView()
    private let frontCard = UIView()
    private let frontImage = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false

        backCard.translatesAutoresizingMaskIntoConstraints = false
        backCard.backgroundColor = UrlAdsColors.affiliateCardSurface
        backCard.layer.cornerRadius = 20
        backCard.layer.borderWidth = 1
        backCard.layer.borderColor = UrlAdsColors.affiliateFrameBorder.cgColor
        backCard.alpha = 0.55
        backCard.transform = CGAffineTransform(scaleX: 0.93, y: 0.93).translatedBy(x: 0, y: 12)
        addSubview(backCard)

        frontCard.translatesAutoresizingMaskIntoConstraints = false
        frontCard.backgroundColor = UrlAdsColors.affiliateCardSurface
        frontCard.layer.cornerRadius = 20
        frontCard.layer.borderWidth = 1.5
        frontCard.layer.borderColor = UrlAdsColors.playstoreAccentEnd.cgColor
        frontCard.layer.masksToBounds = true
        addSubview(frontCard)

        frontImage.translatesAutoresizingMaskIntoConstraints = false
        frontImage.contentMode = .scaleAspectFill
        frontImage.clipsToBounds = true
        frontCard.addSubview(frontImage)

        NSLayoutConstraint.activate([
            backCard.topAnchor.constraint(equalTo: topAnchor),
            backCard.bottomAnchor.constraint(equalTo: bottomAnchor),
            backCard.leadingAnchor.constraint(equalTo: leadingAnchor),
            backCard.trailingAnchor.constraint(equalTo: trailingAnchor),
            frontCard.topAnchor.constraint(equalTo: topAnchor),
            frontCard.bottomAnchor.constraint(equalTo: bottomAnchor),
            frontCard.leadingAnchor.constraint(equalTo: leadingAnchor),
            frontCard.trailingAnchor.constraint(equalTo: trailingAnchor),
            frontImage.topAnchor.constraint(equalTo: frontCard.topAnchor),
            frontImage.bottomAnchor.constraint(equalTo: frontCard.bottomAnchor),
            frontImage.leadingAnchor.constraint(equalTo: frontCard.leadingAnchor),
            frontImage.trailingAnchor.constraint(equalTo: frontCard.trailingAnchor)
        ])

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        frontCard.addGestureRecognizer(pan)
        frontCard.addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(accentColor: UIColor, onIndexChanged: @escaping (Int, Int) -> Void) {
        frontCard.layer.borderColor = accentColor.cgColor
        self.onIndexChanged = onIndexChanged
    }

    func setScreenshots(_ newImages: [UIImage]) {
        images = newImages
        currentIndex = 0
        if let first = images.first {
            frontImage.image = first
            onIndexChanged(1, images.count)
        }
    }

    @objc private func handleTap() {
        advanceNext(direction: 1)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let tx = gesture.translation(in: self).x
        switch gesture.state {
        case .changed:
            let clamped = min(max(tx, -180), 180)
            frontCard.transform = CGAffineTransform(translationX: clamped * 0.65, y: 0)
                .rotated(by: clamped * 0.0006)
        case .ended, .cancelled:
            UIView.animate(withDuration: 0.14) { self.frontCard.transform = .identity }
            if abs(tx) > 36 {
                advanceNext(direction: tx < 0 ? 1 : -1)
            }
        default:
            break
        }
    }

    private func advanceNext(direction: Int) {
        guard images.count > 1 else {
            UIView.animate(withDuration: 0.1, animations: {
                self.frontCard.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
            }, completion: { _ in
                UIView.animate(withDuration: 0.14) { self.frontCard.transform = .identity }
            })
            return
        }
        currentIndex = (currentIndex + direction + images.count) % images.count
        let slideOut: CGFloat = direction >= 0 ? -bounds.width * 0.22 : bounds.width * 0.22
        UIView.animate(withDuration: 0.13, animations: {
            self.frontCard.transform = CGAffineTransform(translationX: slideOut, y: 0)
                .rotated(by: direction >= 0 ? -0.07 : 0.07)
            self.frontCard.alpha = 0.35
        }, completion: { _ in
            self.frontImage.image = self.images[self.currentIndex]
            self.frontCard.transform = CGAffineTransform(translationX: -slideOut * 0.5, y: 0)
            UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut]) {
                self.frontCard.transform = .identity
                self.frontCard.alpha = 1
            }
        })
        onIndexChanged(currentIndex + 1, images.count)
    }

    func release() {
        frontCard.layer.removeAllAnimations()
        frontImage.image = nil
        images.removeAll()
    }
}

/// Interactive tap-to-burst particle canvas for Social playable ad #1 (`playableLikeBurst`).
internal final class ReactionBurstCanvasView: UIView {
    private struct Particle {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var alpha: CGFloat
        var scale: CGFloat
        let symbol: String
    }

    private static let maxParticles = 60
    private var symbols: [String] = ["❤️", "🔥", "✨"]
    private var goal: Int = 5
    private var onTapCount: (Int, Int) -> Void = { _, _ in }
    private var particles: [Particle] = []
    private var tapCount = 0
    private var displayLink: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(symbols: [String], goal: Int = 5, onTapCount: @escaping (Int, Int) -> Void) {
        self.symbols = symbols.isEmpty ? ["❤️", "🔥", "✨"] : symbols
        self.goal = goal
        self.onTapCount = onTapCount
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        spawnBurst(at: point)
        tapCount += 1
        onTapCount(tapCount, goal)
    }

    private func spawnBurst(at point: CGPoint) {
        let count = 5
        let overflow = (particles.count + count) - Self.maxParticles
        if overflow > 0 {
            particles.removeFirst(min(overflow, particles.count))
        }
        for _ in 0..<count {
            particles.append(
                Particle(
                    x: point.x + CGFloat.random(in: -18...18),
                    y: point.y + CGFloat.random(in: -10...10),
                    vx: CGFloat.random(in: -3...3),
                    vy: -CGFloat.random(in: 4...8),
                    alpha: 1.0,
                    scale: CGFloat.random(in: 0.85...1.4),
                    symbol: symbols.randomElement() ?? "✨"
                )
            )
        }
        if displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(step))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
    }

    @objc private func step() {
        particles = particles.compactMap { p in
            var next = p
            next.x += next.vx
            next.y += next.vy
            next.vy *= 0.985
            next.alpha -= 0.022
            return next.alpha > 0 ? next : nil
        }
        setNeedsDisplay()
        if particles.isEmpty {
            displayLink?.invalidate()
            displayLink = nil
        }
    }

    override func draw(_ rect: CGRect) {
        for p in particles {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 28 * p.scale),
                .foregroundColor: UIColor.white.withAlphaComponent(max(0, min(1, p.alpha)))
            ]
            let s = p.symbol as NSString
            let size = s.size(withAttributes: attrs)
            s.draw(at: CGPoint(x: p.x - size.width * 0.5, y: p.y - size.height * 0.5), withAttributes: attrs)
        }
    }

    func release() {
        displayLink?.invalidate()
        displayLink = nil
        particles.removeAll()
    }
}
#endif
