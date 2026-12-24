#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Isolated full-screen interstitial host `UIViewController`.
/// Enforces 0–5s Better Ads countdown, safe-area inset handling, iPad modal framing,
/// 3s loading escape hatch, immediate error unlock, and leak-free teardown.
internal final class UrlInterstitialViewController: UIViewController {
    private static let loadingEscapeHatchSeconds: TimeInterval = 3.0

    private let sessionToken: String
    private var session: InterstitialSession?
    private var webViewController: HardenedWebViewController?
    private var affiliateCardView: AffiliateCardView?
    private var countdownController: CountdownController?

    private let stageContainer = UIView()
    private let contentHost = UIView()
    private let topProgressBar = UIProgressView(progressViewStyle: .bar)
    private let topScrimView = GradientView(colors: [
        UrlAdsColors.scrimTopStart,
        UrlAdsColors.scrimTopMid,
        UrlAdsColors.scrimTransparent
    ])
    private let topChromeBar = UIView()
    private let countdownCloseView = CountdownCloseView()
    private let loadingOverlay = UIView()
    private let errorOverlay = UIView()
    private var ctaDock: UIView?

    private var hasRenderedContent = false
    private var hasTriggeredError = false
    private var countdownStarted = false
    private var lastLayoutSize: CGSize = .zero
    private var escapeHatchWorkItem: DispatchWorkItem?
    private var lifecycleObservers: [NSObjectProtocol] = []

    private var stageConstraints: [NSLayoutConstraint] = []
    private var topChromeTopConstraint: NSLayoutConstraint?
    private var topScrimHeightConstraint: NSLayoutConstraint?
    private var ctaDockBottomConstraint: NSLayoutConstraint?

    init(sessionToken: String) {
        self.sessionToken = sessionToken
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var prefersStatusBarHidden: Bool { false }
    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let activeSession = UrlAdsRuntime.sessionRegistry.markAttached(token: sessionToken) else {
            dismiss(animated: false)
            return
        }
        session = activeSession

        buildViewHierarchy(activeSession: activeSession)
        applyAdaptiveFraming()
        setupCountdown(activeSession: activeSession)
        setupLifecycleObservers()
        dispatchShowedOnce(activeSession)

        if activeSession.resolvedContentType == .affiliateCard {
            setupAffiliateCard(activeSession: activeSession)
        } else {
            setupWebView(activeSession: activeSession)
            if countdownController?.isUnlocked != true {
                let workItem = DispatchWorkItem { [weak self] in
                    guard let self, !self.hasRenderedContent else { return }
                    self.countdownController?.unlockImmediately()
                }
                escapeHatchWorkItem = workItem
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.loadingEscapeHatchSeconds, execute: workItem)
            }
            webViewController?.loadContent(
                resolvedUrl: activeSession.resolvedUrl,
                resolvedContentType: activeSession.resolvedContentType
            )
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        affiliateCardView?.onHostResume()
        countdownController?.resume()
    }

    override func viewWillDisappear(_ animated: Bool) {
        countdownController?.pause()
        affiliateCardView?.onHostPause()
        super.viewWillDisappear(animated)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || presentingViewController == nil {
            cleanupAndFinishSession()
        }
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        applyCurrentInsets()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if view.bounds.size != lastLayoutSize {
            lastLayoutSize = view.bounds.size
            applyAdaptiveFraming(for: view.bounds.size)
            applyCurrentInsets()
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: { _ in
            self.applyAdaptiveFraming(for: size)
            self.applyCurrentInsets()
        })
    }

    deinit {
        cleanupAndFinishSession()
    }

    private func buildViewHierarchy(activeSession: InterstitialSession) {
        view.backgroundColor = UrlAdsColors.backdropCanvas

        stageContainer.translatesAutoresizingMaskIntoConstraints = false
        stageContainer.backgroundColor = UrlAdsColors.backdropCanvas
        view.addSubview(stageContainer)

        contentHost.translatesAutoresizingMaskIntoConstraints = false
        contentHost.backgroundColor = UrlAdsColors.backdropCanvas
        stageContainer.addSubview(contentHost)
        pinToEdges(contentHost, in: stageContainer)

        buildLoadingOverlay()
        stageContainer.addSubview(loadingOverlay)
        pinToEdges(loadingOverlay, in: stageContainer)

        buildErrorOverlay()
        errorOverlay.isHidden = true
        stageContainer.addSubview(errorOverlay)
        pinToEdges(errorOverlay, in: stageContainer)

        topScrimView.translatesAutoresizingMaskIntoConstraints = false
        stageContainer.addSubview(topScrimView)
        let scrimH = topScrimView.heightAnchor.constraint(equalToConstant: 72)
        topScrimHeightConstraint = scrimH
        NSLayoutConstraint.activate([
            topScrimView.topAnchor.constraint(equalTo: stageContainer.topAnchor),
            topScrimView.leadingAnchor.constraint(equalTo: stageContainer.leadingAnchor),
            topScrimView.trailingAnchor.constraint(equalTo: stageContainer.trailingAnchor),
            scrimH
        ])

        topProgressBar.translatesAutoresizingMaskIntoConstraints = false
        topProgressBar.progressTintColor = UrlAdsColors.onDarkPrimary
        topProgressBar.trackTintColor = .clear
        topProgressBar.progress = 0.15
        stageContainer.addSubview(topProgressBar)
        NSLayoutConstraint.activate([
            topProgressBar.topAnchor.constraint(equalTo: stageContainer.topAnchor),
            topProgressBar.leadingAnchor.constraint(equalTo: stageContainer.leadingAnchor),
            topProgressBar.trailingAnchor.constraint(equalTo: stageContainer.trailingAnchor),
            topProgressBar.heightAnchor.constraint(equalToConstant: 2.5)
        ])

        if let ctaText = activeSession.adItem.ctaText?.nonBlank,
           activeSession.resolvedContentType != .affiliateCard {
            let dock = buildBottomCtaDock(activeSession: activeSession, ctaText: ctaText)
            ctaDock = dock
            stageContainer.addSubview(dock)
            let dockBottom = dock.bottomAnchor.constraint(equalTo: stageContainer.bottomAnchor, constant: -16)
            ctaDockBottomConstraint = dockBottom
            NSLayoutConstraint.activate([
                dock.leadingAnchor.constraint(equalTo: stageContainer.leadingAnchor, constant: 12),
                dock.trailingAnchor.constraint(equalTo: stageContainer.trailingAnchor, constant: -12),
                dockBottom
            ])
        }

        buildTopChromeBar(activeSession: activeSession)
        stageContainer.addSubview(topChromeBar)
        let topBarC = topChromeBar.topAnchor.constraint(equalTo: stageContainer.topAnchor, constant: 12)
        topChromeTopConstraint = topBarC
        NSLayoutConstraint.activate([
            topBarC,
            topChromeBar.leadingAnchor.constraint(equalTo: stageContainer.leadingAnchor, constant: 12),
            topChromeBar.trailingAnchor.constraint(equalTo: stageContainer.trailingAnchor, constant: -12),
            topChromeBar.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    private func buildTopChromeBar(activeSession: InterstitialSession) {
        topChromeBar.translatesAutoresizingMaskIntoConstraints = false

        let startStack = UIStackView()
        startStack.axis = .horizontal
        startStack.alignment = .center
        startStack.spacing = 6
        startStack.translatesAutoresizingMaskIntoConstraints = false

        let adBadge = AffiliateUiPrimitives.buildPill(
            text: UrlAdsStrings.badgeLabel,
            bgColor: UrlAdsColors.pillSurface,
            textColor: UrlAdsColors.onDarkPrimary,
            borderColor: UrlAdsColors.pillBorder,
            fontSize: 11,
            bold: true,
            cornerRadius: 6,
            insets: UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        )
        adBadge.accessibilityLabel = UrlAdsStrings.cdAdBadge
        startStack.addArrangedSubview(adBadge)

        let metaLabel = activeSession.adItem.title?.nonBlank ?? UrlSanitizer.extractHost(activeSession.resolvedUrl)
        if let metaLabel {
            let hostPill = AffiliateUiPrimitives.buildPill(
                text: metaLabel,
                bgColor: UrlAdsColors.pillSurface,
                textColor: UrlAdsColors.onDarkSecondary,
                borderColor: UrlAdsColors.pillBorder,
                fontSize: 12,
                cornerRadius: 6,
                insets: UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
            )
            hostPill.widthAnchor.constraint(lessThanOrEqualToConstant: 176).isActive = true
            startStack.addArrangedSubview(hostPill)
        }

        countdownCloseView.translatesAutoresizingMaskIntoConstraints = false
        countdownCloseView.onCloseTap = { [weak self] in
            guard let self, self.countdownController?.isLocked == false else { return }
            self.dismissInterstitial()
        }

        topChromeBar.addSubview(startStack)
        topChromeBar.addSubview(countdownCloseView)
        NSLayoutConstraint.activate([
            startStack.leadingAnchor.constraint(equalTo: topChromeBar.leadingAnchor),
            startStack.centerYAnchor.constraint(equalTo: topChromeBar.centerYAnchor),
            startStack.trailingAnchor.constraint(lessThanOrEqualTo: countdownCloseView.leadingAnchor, constant: -8),
            countdownCloseView.trailingAnchor.constraint(equalTo: topChromeBar.trailingAnchor),
            countdownCloseView.centerYAnchor.constraint(equalTo: topChromeBar.centerYAnchor),
            countdownCloseView.widthAnchor.constraint(equalToConstant: 48),
            countdownCloseView.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    private func buildBottomCtaDock(activeSession: InterstitialSession, ctaText: String) -> UIView {
        let dock = AffiliateUiPrimitives.buildRoundedCard(
            cornerRadius: 16,
            bgColor: UrlAdsColors.ctaDockSurface,
            borderColor: UrlAdsColors.ctaDockBorder,
            borderWidth: 1
        )
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false

        let textCol = UIStackView()
        textCol.axis = .vertical
        textCol.spacing = 2
        let destinationUrl = activeSession.adItem.clickUrl ?? activeSession.resolvedUrl
        if let title = activeSession.adItem.title?.nonBlank {
            let label = UILabel()
            label.text = title
            label.textColor = UrlAdsColors.onDarkPrimary
            label.font = .systemFont(ofSize: 14, weight: .bold)
            label.numberOfLines = 1
            textCol.addArrangedSubview(label)
        }
        if let host = UrlSanitizer.extractHost(destinationUrl) {
            let hostLabel = UILabel()
            hostLabel.text = host
            hostLabel.textColor = UrlAdsColors.onDarkSecondary
            hostLabel.font = .systemFont(ofSize: 12)
            hostLabel.numberOfLines = 1
            textCol.addArrangedSubview(hostLabel)
        }

        let button = UIButton(type: .system)
        var btnConfig = UIButton.Configuration.filled()
        btnConfig.title = ctaText
        btnConfig.baseBackgroundColor = UrlAdsColors.ctaButtonBg
        btnConfig.baseForegroundColor = UrlAdsColors.ctaButtonText
        btnConfig.cornerStyle = .capsule
        btnConfig.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 18, bottom: 10, trailing: 18)
        btnConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .systemFont(ofSize: 14, weight: .bold)
            return outgoing
        }
        button.configuration = btnConfig
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.addAction(UIAction { [weak self] _ in
            self?.handleCtaClick(activeSession: activeSession, rawTargetUrl: destinationUrl)
        }, for: .touchUpInside)

        row.addArrangedSubview(textCol)
        row.addArrangedSubview(button)
        dock.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: dock.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: dock.bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: dock.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: dock.trailingAnchor, constant: -12)
        ])
        return dock
    }

    private func buildLoadingOverlay() {
        loadingOverlay.translatesAutoresizingMaskIntoConstraints = false
        loadingOverlay.backgroundColor = UrlAdsColors.backdropCanvas

        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        let spinner = UIActivityIndicatorView(style: .large)
        spinner.color = UrlAdsColors.onDarkPrimary
        spinner.startAnimating()

        let label = UILabel()
        label.text = UrlAdsStrings.loadingMessage
        label.textColor = UrlAdsColors.onDarkSecondary
        label.font = .systemFont(ofSize: 14)

        stack.addArrangedSubview(spinner)
        stack.addArrangedSubview(label)
        loadingOverlay.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: loadingOverlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: loadingOverlay.centerYAnchor)
        ])
    }

    private func buildErrorOverlay() {
        errorOverlay.translatesAutoresizingMaskIntoConstraints = false
        errorOverlay.backgroundColor = UrlAdsColors.backdropCanvas

        let card = AffiliateUiPrimitives.buildRoundedCard(
            cornerRadius: 16,
            bgColor: UrlAdsColors.errorSurface,
            borderColor: UrlAdsColors.pillBorder,
            borderWidth: 1
        )
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        let title = UILabel()
        title.text = UrlAdsStrings.errorTitle
        title.textColor = UrlAdsColors.onDarkPrimary
        title.font = .systemFont(ofSize: 16, weight: .bold)
        title.textAlignment = .center

        let subtitle = UILabel()
        subtitle.text = UrlAdsStrings.errorSubtitle
        subtitle.textColor = UrlAdsColors.onDarkSecondary
        subtitle.font = .systemFont(ofSize: 13)
        subtitle.textAlignment = .center
        subtitle.numberOfLines = 0

        let closeButton = UIButton(type: .system)
        var closeConfig = UIButton.Configuration.filled()
        closeConfig.title = UrlAdsStrings.actionClose
        closeConfig.baseBackgroundColor = UrlAdsColors.ctaButtonBg
        closeConfig.baseForegroundColor = UrlAdsColors.ctaButtonText
        closeConfig.cornerStyle = .capsule
        closeConfig.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 28, bottom: 12, trailing: 28)
        closeConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .systemFont(ofSize: 14, weight: .bold)
            return outgoing
        }
        closeButton.configuration = closeConfig
        closeButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        closeButton.addAction(UIAction { [weak self] _ in self?.dismissInterstitial() }, for: .touchUpInside)

        stack.addArrangedSubview(title)
        stack.addArrangedSubview(subtitle)
        stack.addArrangedSubview(closeButton)
        stack.setCustomSpacing(20, after: subtitle)

        card.addSubview(stack)
        errorOverlay.addSubview(card)
        NSLayoutConstraint.activate([
            card.centerYAnchor.constraint(equalTo: errorOverlay.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: errorOverlay.leadingAnchor, constant: 24),
            card.trailingAnchor.constraint(equalTo: errorOverlay.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -24)
        ])
    }

    private func isTabletFramedMode(for size: CGSize? = nil) -> Bool {
        let s = size ?? view.bounds.size
        return s.width >= 600 && s.height >= 600
    }

    private func isLandscapeCompact(for size: CGSize? = nil) -> Bool {
        let s = size ?? view.bounds.size
        return s.width > s.height && s.height < 480
    }

    private func applyAdaptiveFraming(for size: CGSize? = nil) {
        NSLayoutConstraint.deactivate(stageConstraints)
        stageConstraints.removeAll()

        let s = size ?? view.bounds.size
        if isTabletFramedMode(for: s) {
            view.backgroundColor = UrlAdsColors.tabletDimScrim
            let maxH = min(840, s.height * 0.88)
            stageContainer.layer.cornerRadius = 20
            stageContainer.layer.masksToBounds = true
            stageConstraints = [
                stageContainer.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                stageContainer.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                stageContainer.widthAnchor.constraint(equalToConstant: 600),
                stageContainer.heightAnchor.constraint(equalToConstant: maxH)
            ]
        } else {
            view.backgroundColor = UrlAdsColors.backdropCanvas
            stageContainer.layer.cornerRadius = 0
            stageContainer.layer.masksToBounds = false
            stageConstraints = [
                stageContainer.topAnchor.constraint(equalTo: view.topAnchor),
                stageContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                stageContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                stageContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor)
            ]
        }
        NSLayoutConstraint.activate(stageConstraints)
    }

    private func applyCurrentInsets() {
        let tablet = isTabletFramedMode()
        let compact = isLandscapeCompact()
        let insets = tablet ? .zero : view.safeAreaInsets
        let baseMargin: CGFloat = compact ? 8 : 12

        topChromeTopConstraint?.constant = insets.top + baseMargin
        topScrimHeightConstraint?.constant = insets.top + (compact ? 56 : 72)
        ctaDockBottomConstraint?.constant = -(insets.bottom + baseMargin)
        affiliateCardView?.applyInsets(insets, landscapeCompact: compact)
    }

    private func setupCountdown(activeSession: InterstitialSession) {
        let delaySeconds = activeSession.configSnapshot.resolveCloseDelaySeconds(for: activeSession.adItem)
        countdownCloseView.updateCountdown(
            remainingMillis: Int64(delaySeconds) * 1_000,
            totalMillis: Int64(delaySeconds) * 1_000
        )

        let controller = CountdownController(
            onTick: { [weak self] remaining, total in
                self?.countdownCloseView.updateCountdown(remainingMillis: remaining, totalMillis: total)
            },
            onUnlocked: { [weak self] in
                self?.countdownCloseView.updateCountdown(remainingMillis: 0, totalMillis: 0)
            }
        )
        countdownController = controller
        if delaySeconds == 0 {
            controller.unlockImmediately()
        }
    }

    private func setupAffiliateCard(activeSession: InterstitialSession) {
        let cardView = AffiliateCardView()
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.bind(
            adItem: activeSession.adItem,
            config: activeSession.configSnapshot,
            resolvedUrl: activeSession.resolvedUrl,
            onCtaClicked: { [weak self] targetUrl in
                self?.handleAffiliateCardClick(activeSession: activeSession, rawTargetUrl: targetUrl)
            }
        )
        affiliateCardView = cardView
        contentHost.addSubview(cardView)
        pinToEdges(cardView, in: contentHost)
        applyCurrentInsets()

        hasRenderedContent = true
        escapeHatchWorkItem?.cancel()
        loadingOverlay.isHidden = true
        topProgressBar.isHidden = true
        startCountdownIfNeeded(activeSession: activeSession)
    }

    private func setupWebView(activeSession: InterstitialSession) {
        let controller = HardenedWebViewController(
            adItem: activeSession.adItem,
            config: activeSession.configSnapshot,
            onProgressChanged: { [weak self] pct in
                guard let self else { return }
                self.topProgressBar.setProgress(Float(pct) / 100.0, animated: true)
                self.topProgressBar.isHidden = pct >= 100
            },
            onPageReady: { [weak self] in
                guard let self else { return }
                self.hasRenderedContent = true
                self.escapeHatchWorkItem?.cancel()
                self.loadingOverlay.isHidden = true
                self.topProgressBar.isHidden = true
                self.startCountdownIfNeeded(activeSession: activeSession)
            },
            onUserClick: { targetUrl in
                MainThreadDispatcher.post {
                    activeSession.showCallback?.onAdClicked(adItem: activeSession.adItem, targetUrl: targetUrl)
                }
            },
            onOpenExternal: { [weak self] targetUrl in
                self?.launchExternalBrowser(activeSession: activeSession, targetUrl: targetUrl)
            },
            onRenderError: { [weak self] reason in
                guard let self else { return }
                let code: UrlAdErrorCode = reason.localizedCaseInsensitiveContains("timed out") ? .loadTimeout : .webRenderError
                self.showFatalErrorState(activeSession: activeSession, error: UrlAdError(code: code, message: reason))
            },
            onRenderProcessCrashed: { [weak self] in
                self?.showFatalErrorState(
                    activeSession: activeSession,
                    error: UrlAdError(code: .webRenderError, message: "WKWebView content process terminated unexpectedly")
                )
            }
        )
        webViewController = controller
        if let webView = controller.webView {
            webView.translatesAutoresizingMaskIntoConstraints = false
            contentHost.addSubview(webView)
            pinToEdges(webView, in: contentHost)
        }
    }

    private func handleAffiliateCardClick(activeSession: InterstitialSession, rawTargetUrl: String) {
        guard let targetUrl = validateAndDispatchClick(
            activeSession: activeSession,
            rawTargetUrl: rawTargetUrl,
            blockedMessagePrefix: "Blocked unsafe affiliate click URL"
        ) else {
            return
        }

        let behavior: ClickBehavior
        if let explicit = activeSession.adItem.clickBehavior {
            behavior = explicit
        } else if activeSession.configSnapshot.clickBehavior == .callbackOnly {
            behavior = .callbackOnly
        } else {
            behavior = .externalBrowser
        }

        switch behavior {
        case .externalBrowser:
            launchExternalBrowser(activeSession: activeSession, targetUrl: targetUrl)
        case .inAppWebView:
            if webViewController == nil {
                affiliateCardView?.release()
                affiliateCardView = nil
                contentHost.subviews.forEach { $0.removeFromSuperview() }
                hasRenderedContent = false
                loadingOverlay.isHidden = false
                topProgressBar.progress = 0.15
                topProgressBar.isHidden = false
                setupWebView(activeSession: activeSession)
                webViewController?.loadContent(resolvedUrl: targetUrl, resolvedContentType: .webPage)
            } else {
                webViewController?.navigateInWebView(targetUrl)
            }
        case .callbackOnly:
            break
        }
    }

    private func handleCtaClick(activeSession: InterstitialSession, rawTargetUrl: String) {
        guard let targetUrl = validateAndDispatchClick(
            activeSession: activeSession,
            rawTargetUrl: rawTargetUrl,
            blockedMessagePrefix: "Blocked unsafe CTA click URL"
        ) else {
            return
        }

        switch activeSession.configSnapshot.resolveClickBehavior(for: activeSession.adItem) {
        case .externalBrowser:
            launchExternalBrowser(activeSession: activeSession, targetUrl: targetUrl)
        case .inAppWebView:
            webViewController?.navigateInWebView(targetUrl)
        case .callbackOnly:
            break
        }
    }

    private func validateAndDispatchClick(
        activeSession: InterstitialSession,
        rawTargetUrl: String,
        blockedMessagePrefix: String
    ) -> String? {
        let validation = ExternalUrlLauncher.validateLaunchTarget(rawTargetUrl, config: activeSession.configSnapshot)
        guard case let .valid(normalizedUrl, _, _) = validation else {
            let reason: String
            if case let .invalid(msg) = validation { reason = msg } else { reason = "Invalid URL" }
            MainThreadDispatcher.post {
                activeSession.showCallback?.onAdError(
                    adItem: activeSession.adItem,
                    error: UrlAdError(code: .webRenderError, message: "\(blockedMessagePrefix): \(reason)")
                )
            }
            return nil
        }
        MainThreadDispatcher.post {
            activeSession.showCallback?.onAdClicked(adItem: activeSession.adItem, targetUrl: normalizedUrl)
        }
        return normalizedUrl
    }

    private func launchExternalBrowser(activeSession: InterstitialSession, targetUrl: String) {
        ExternalUrlLauncher.launch(targetUrl: targetUrl, config: activeSession.configSnapshot) { result in
            if case let .failed(error) = result {
                MainThreadDispatcher.post {
                    activeSession.showCallback?.onAdError(adItem: activeSession.adItem, error: error)
                }
            }
        }
    }

    private func startCountdownIfNeeded(activeSession: InterstitialSession) {
        guard let controller = countdownController,
              !countdownStarted, !hasTriggeredError, !controller.isUnlocked, !controller.isStarted else {
            return
        }
        countdownStarted = true
        let delaySeconds = activeSession.configSnapshot.resolveCloseDelaySeconds(for: activeSession.adItem)
        controller.start(delaySeconds: delaySeconds)
    }

    private func showFatalErrorState(activeSession: InterstitialSession, error: UrlAdError) {
        guard !hasTriggeredError else { return }
        hasTriggeredError = true
        escapeHatchWorkItem?.cancel()
        loadingOverlay.isHidden = true
        topProgressBar.isHidden = true
        errorOverlay.isHidden = false
        countdownController?.unlockImmediately()

        MainThreadDispatcher.post {
            activeSession.showCallback?.onAdError(adItem: activeSession.adItem, error: error)
        }
    }

    private func setupLifecycleObservers() {
        let center = NotificationCenter.default
        lifecycleObservers.append(
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                self?.countdownController?.pause()
                self?.affiliateCardView?.onHostPause()
            }
        )
        lifecycleObservers.append(
            center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
                self?.affiliateCardView?.onHostResume()
                self?.countdownController?.resume()
            }
        )
    }

    private func dismissInterstitial() {
        dismiss(animated: true)
    }

    private func cleanupAndFinishSession() {
        escapeHatchWorkItem?.cancel()
        escapeHatchWorkItem = nil

        for observer in lifecycleObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        lifecycleObservers.removeAll()

        countdownController?.stop()
        countdownController = nil
        affiliateCardView?.release()
        affiliateCardView = nil
        webViewController?.teardown()
        webViewController = nil

        if let activeSession = session {
            session = nil
            UrlAdsRuntime.sessionRegistry.remove(token: activeSession.token)
            UrlAdsRuntime.sessionRegistry.releaseDisplay()
            dispatchDismissedOnce(activeSession)
        }
    }

    private func dispatchShowedOnce(_ activeSession: InterstitialSession) {
        if activeSession.tryMarkImpressionDispatched() {
            activeSession.onShowedInternal()
            MainThreadDispatcher.post {
                activeSession.showCallback?.onAdShowed(adItem: activeSession.adItem)
            }
        }
    }

    private func dispatchDismissedOnce(_ activeSession: InterstitialSession) {
        if activeSession.tryMarkDismissedDispatched() {
            if activeSession.impressionDispatched {
                activeSession.onDismissedInternal()
            }
            MainThreadDispatcher.post {
                activeSession.showCallback?.onAdDismissed(adItem: activeSession.adItem)
            }
        }
    }

    private func pinToEdges(_ child: UIView, in parent: UIView) {
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: parent.topAnchor),
            child.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor)
        ])
    }
}
#endif
