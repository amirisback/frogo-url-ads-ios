#if canImport(SwiftUI) && canImport(UIKit) && !os(watchOS)
import SwiftUI
import UIKit

/// SwiftUI-friendly state holder wrapping `UrlInterstitialAd`.
@MainActor
public final class UrlInterstitialAdController: ObservableObject {
    @Published public private(set) var isReady: Bool = false
    @Published public private(set) var isLoading: Bool = false
    @Published public private(set) var lastError: UrlAdError?

    private let interstitial = UrlInterstitialAd()

    public init() {}

    public func load(onLoaded: ((UrlAdItem) -> Void)? = nil, onFailed: ((UrlAdError) -> Void)? = nil) {
        isLoading = true
        lastError = nil
        interstitial.load(
            onLoaded: { [weak self] item in
                guard let self else { return }
                self.isLoading = false
                self.isReady = self.interstitial.isReady
                onLoaded?(item)
            },
            onFailed: { [weak self] error in
                guard let self else { return }
                self.isLoading = false
                self.isReady = false
                self.lastError = error
                onFailed?(error)
            }
        )
    }

    public func show(
        onShowed: ((UrlAdItem) -> Void)? = nil,
        onClicked: ((UrlAdItem, String) -> Void)? = nil,
        onDismissed: ((UrlAdItem) -> Void)? = nil,
        onError: ((UrlAdItem?, UrlAdError) -> Void)? = nil
    ) {
        guard let topVC = Self.topViewController() else {
            let err = UrlAdError(code: .invalidActivityState, message: "No active UIViewController found for presentation")
            lastError = err
            onError?(nil, err)
            return
        }
        isReady = false
        interstitial.show(
            from: topVC,
            onShowed: { onShowed?($0) },
            onClicked: { onClicked?($0, $1) },
            onDismissed: { [weak self] item in
                self?.isReady = self?.interstitial.isReady ?? false
                onDismissed?(item)
            },
            onError: { [weak self] item, error in
                self?.lastError = error
                self?.isReady = self?.interstitial.isReady ?? false
                onError?(item, error)
            }
        )
    }

    public func destroy() {
        interstitial.destroy()
        isReady = false
        isLoading = false
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        let root = scenes
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
        var current = root
        while let presented = current?.presentedViewController {
            current = presented
        }
        return current
    }
}
#endif
