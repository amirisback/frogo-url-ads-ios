import Foundation
#if canImport(UIKit)
import UIKit
#endif

internal enum ExternalLaunchResult {
    case launched(normalizedUrl: String)
    case failed(error: UrlAdError)
}

/// Safely launches validated URLs in an external browser while blocking
/// prohibited executable/archive/profile download URLs.
internal enum ExternalUrlLauncher {
    static func validateLaunchTarget(_ targetUrl: String, config: UrlAdsConfig) -> UrlValidationResult {
        let validation = UrlSanitizer.validate(targetUrl, config: config)
        guard case let .valid(normalizedUrl, _, _) = validation else {
            return validation
        }
        if UrlSanitizer.isBlockedDownload(url: normalizedUrl, mimeType: nil) {
            return .invalid(reason: "Prohibited executable/archive download URL")
        }
        return validation
    }

    #if canImport(UIKit) && !os(watchOS)
    static func launch(
        targetUrl: String,
        config: UrlAdsConfig,
        completion: ((ExternalLaunchResult) -> Void)? = nil
    ) {
        let validation = validateLaunchTarget(targetUrl, config: config)
        guard case let .valid(normalizedUrl, _, _) = validation else {
            let reason: String
            if case let .invalid(msg) = validation {
                reason = msg
            } else {
                reason = "Invalid URL"
            }
            let result = ExternalLaunchResult.failed(
                error: UrlAdError(
                    code: .webRenderError,
                    message: "Blocked unsafe click URL: \(reason)"
                )
            )
            completion?(result)
            return
        }

        guard let url = URL(string: normalizedUrl) else {
            completion?(.failed(error: UrlAdError(
                code: .webRenderError,
                message: "Unable to parse validated URL"
            )))
            return
        }

        MainThreadDispatcher.post {
            UIApplication.shared.open(url, options: [:]) { success in
                if success {
                    completion?(.launched(normalizedUrl: normalizedUrl))
                } else {
                    completion?(.failed(error: UrlAdError(
                        code: .webRenderError,
                        message: "No external browser or app available to open ad URL"
                    )))
                }
            }
        }
    }
    #endif
}
