import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Zero-dependency HTTP preflight prober backed by `URLSession`.
///
/// Security guarantees:
/// - Disables automatic redirects via `NoRedirectDelegate` and manually validates every redirect hop
///   (up to `UrlSanitizer.maxRedirectHops`) against `UrlSanitizer`.
/// - Uses lightweight `HEAD` requests with a single `GET Range: bytes=0-0` fallback for servers
///   that reject `HEAD` with HTTP 403, 405, or 501.
internal final class HttpPreflightProber: UrlPreflightProber, @unchecked Sendable {
    private static let redirectStatusCodes: Set<Int> = [301, 302, 303, 307, 308]

    private let clock: UrlAdsClock
    private let session: URLSession

    init(clock: UrlAdsClock = SystemElapsedClock.shared) {
        self.clock = clock
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: configuration, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }

    func probe(url: String, config: UrlAdsConfig) -> ProbeResult {
        let initialCheck = UrlSanitizer.validate(url, config: config)
        guard case let .valid(normalizedInitial, _, _) = initialCheck else {
            let reason: String
            if case let .invalid(msg) = initialCheck { reason = msg } else { reason = "Invalid URL" }
            return .failure(errorCode: .emptyOrInvalidSources, message: reason)
        }

        if UrlSanitizer.isBlockedDownload(url: normalizedInitial, mimeType: nil) {
            UrlAdsLogger.w("Blocked preflight download URL: \(UrlSanitizer.redactForLogging(normalizedInitial))")
            return .failure(errorCode: .webRenderError, message: "Blocked prohibited executable/archive download URL")
        }

        let deadlineMs = clock.elapsedRealtimeMillis() + config.loadTimeoutMillis
        var currentUrl = normalizedInitial

        for hop in 0...UrlSanitizer.maxRedirectHops {
            let remainingMs = deadlineMs - clock.elapsedRealtimeMillis()
            if remainingMs <= 0 {
                return .failure(
                    errorCode: .loadTimeout,
                    message: "Preflight probe timed out after \(config.loadTimeoutMillis)ms"
                )
            }

            let headOutcome = executeSingleRequest(urlString: currentUrl, timeoutMs: remainingMs, useGetRange: false)
            let resolvedStep: HopOutcome
            if case .retryWithGet = headOutcome {
                let retryRemainingMs = deadlineMs - clock.elapsedRealtimeMillis()
                if retryRemainingMs <= 0 {
                    return .failure(errorCode: .loadTimeout, message: "Preflight fallback GET timed out")
                }
                resolvedStep = executeSingleRequest(urlString: currentUrl, timeoutMs: retryRemainingMs, useGetRange: true)
            } else {
                resolvedStep = headOutcome
            }

            switch resolvedStep {
            case let .success(statusCode, contentType):
                if UrlSanitizer.isBlockedDownload(url: currentUrl, mimeType: contentType) {
                    UrlAdsLogger.w(
                        "Blocked preflight download response (mime=\(contentType ?? "")): " +
                            UrlSanitizer.redactForLogging(currentUrl)
                    )
                    return .failure(
                        errorCode: .webRenderError,
                        message: "Blocked prohibited download Content-Type: \(contentType ?? "")"
                    )
                }
                return .success(resolvedUrl: currentUrl, statusCode: statusCode, contentType: contentType)

            case let .redirect(location):
                if hop >= UrlSanitizer.maxRedirectHops {
                    return .failure(
                        errorCode: .webRenderError,
                        message: "Redirect limit (\(UrlSanitizer.maxRedirectHops)) exceeded"
                    )
                }
                switch resolveAndValidateRedirect(currentUrl: currentUrl, locationHeader: location, config: config) {
                case let .valid(nextUrl):
                    currentUrl = nextUrl
                case let .invalid(failure):
                    return failure
                }

            case .retryWithGet:
                return .failure(errorCode: .webRenderError, message: "HTTP 405/501 returned on GET probe")

            case let .error(failure):
                return failure
            }
        }

        return .failure(
            errorCode: .webRenderError,
            message: "Redirect limit (\(UrlSanitizer.maxRedirectHops)) exceeded"
        )
    }

    private func resolveAndValidateRedirect(
        currentUrl: String,
        locationHeader: String?,
        config: UrlAdsConfig
    ) -> RedirectStep {
        guard let location = locationHeader?.trimmingCharacters(in: .whitespacesAndNewlines),
              !location.isEmpty else {
            return .invalid(.failure(errorCode: .webRenderError, message: "Redirect response missing Location header"))
        }
        guard let base = URL(string: currentUrl),
              let resolved = URL(string: location, relativeTo: base)?.absoluteURL.absoluteString else {
            return .invalid(.failure(errorCode: .webRenderError, message: "Malformed redirect Location header"))
        }

        switch UrlSanitizer.validate(resolved, config: config) {
        case let .valid(normalizedUrl, _, _):
            if UrlSanitizer.isBlockedDownload(url: normalizedUrl, mimeType: nil) {
                UrlAdsLogger.w(
                    "Blocked preflight redirect to executable/archive URL: " +
                        UrlSanitizer.redactForLogging(normalizedUrl)
                )
                return .invalid(
                    .failure(
                        errorCode: .webRenderError,
                        message: "Redirect rejected: prohibited executable/archive download URL"
                    )
                )
            }
            return .valid(normalizedUrl)
        case let .invalid(reason):
            UrlAdsLogger.w(
                "Blocked preflight redirect to \(UrlSanitizer.redactForLogging(resolved)): \(reason)"
            )
            return .invalid(
                .failure(errorCode: .webRenderError, message: "Redirect rejected by security policy: \(reason)")
            )
        }
    }

    private func executeSingleRequest(
        urlString: String,
        timeoutMs: Int64,
        useGetRange: Bool
    ) -> HopOutcome {
        guard let url = URL(string: urlString) else {
            return .error(.failure(errorCode: .webRenderError, message: "Malformed URL during preflight"))
        }

        let timeoutSeconds = max(0.05, Double(timeoutMs) / 1_000.0)
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeoutSeconds)
        request.httpMethod = useGetRange ? "GET" : "HEAD"
        if useGetRange {
            request.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        }
        request.setValue("text/html,image/*;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")

        let semaphore = DispatchSemaphore(value: 0)
        var capturedResponse: URLResponse?
        var capturedError: Error?

        let task = session.dataTask(with: request) { _, response, error in
            capturedResponse = response
            capturedError = error
            semaphore.signal()
        }
        task.resume()

        let waitResult = semaphore.wait(timeout: .now() + timeoutSeconds + 0.25)
        if waitResult == .timedOut {
            task.cancel()
            return .error(.failure(errorCode: .loadTimeout, message: "Preflight timed out after \(timeoutMs)ms"))
        }

        if let error = capturedError as? URLError {
            switch error.code {
            case .timedOut:
                return .error(.failure(errorCode: .loadTimeout, message: "Preflight timed out after \(timeoutMs)ms", underlyingError: error))
            case .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid,
                 .serverCertificateHasUnknownRoot, .secureConnectionFailed, .clientCertificateRejected:
                return .error(.failure(errorCode: .webRenderError, message: "TLS/SSL verification failed during preflight", underlyingError: error))
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                return .error(.failure(errorCode: .networkUnavailable, message: "Network unavailable during preflight", underlyingError: error))
            default:
                return .error(.failure(errorCode: .webRenderError, message: "I/O error during preflight: \(error.localizedDescription)", underlyingError: error))
            }
        } else if let error = capturedError {
            return .error(.failure(errorCode: .webRenderError, message: "Error during preflight: \(error.localizedDescription)", underlyingError: error))
        }

        guard let httpResponse = capturedResponse as? HTTPURLResponse else {
            return .error(.failure(errorCode: .webRenderError, message: "Unsupported URL response type"))
        }

        let statusCode = httpResponse.statusCode
        let contentType = httpResponse.value(forHTTPHeaderField: "Content-Type")
        let location = httpResponse.value(forHTTPHeaderField: "Location")

        if (200...299).contains(statusCode) {
            return .success(statusCode: statusCode, contentType: contentType)
        }
        if Self.redirectStatusCodes.contains(statusCode) {
            return .redirect(location: location)
        }
        if !useGetRange && (statusCode == 405 || statusCode == 501 || statusCode == 403) {
            return .retryWithGet
        }
        return .error(
            .failure(
                errorCode: .webRenderError,
                message: "HTTP \(statusCode) while probing \(UrlSanitizer.redactForLogging(urlString))"
            )
        )
    }

    private enum RedirectStep {
        case valid(String)
        case invalid(ProbeResult)
    }

    private enum HopOutcome {
        case success(statusCode: Int, contentType: String?)
        case redirect(location: String?)
        case retryWithGet
        case error(ProbeResult)
    }
}

internal final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
