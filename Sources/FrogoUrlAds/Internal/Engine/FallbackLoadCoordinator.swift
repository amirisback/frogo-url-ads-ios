import Foundation

internal struct PreparedAd: Equatable, Sendable {
    let adItem: UrlAdItem
    let resolvedUrl: String
    let resolvedContentType: AdContentType
}

internal enum LoadOutcome: Equatable {
    case loaded(PreparedAd)
    case failed(UrlAdError)
    case cancelled
}

/// Coordinator pairing `AdRotationEngine` with `UrlPreflightProber` and `HostResolver`
/// to perform non-repeating fallback retries up to `UrlAdsConfig.maxFallbackAttempts`.
internal final class FallbackLoadCoordinator {
    private let rotationEngine: AdRotationEngine
    private let prober: UrlPreflightProber
    private let hostResolver: HostResolver

    init(
        rotationEngine: AdRotationEngine,
        prober: UrlPreflightProber,
        hostResolver: HostResolver
    ) {
        self.rotationEngine = rotationEngine
        self.prober = prober
        self.hostResolver = hostResolver
    }

    func executeLoad(
        pool: [UrlAdItem],
        config: UrlAdsConfig,
        isCancelled: () -> Bool = { false }
    ) -> LoadOutcome {
        guard !pool.isEmpty else {
            return .failed(
                UrlAdError(
                    code: .emptyOrInvalidSources,
                    message: "No valid ad URLs available in the source pool"
                )
            )
        }

        let maxAttempts = 1 + config.maxFallbackAttempts
        var triedIds = Set<String>()
        var failures: [(code: UrlAdErrorCode, message: String, error: Error?)] = []

        for attempt in 1...maxAttempts {
            if isCancelled() { return .cancelled }

            guard let candidate = rotationEngine.selectNext(
                items: pool,
                strategy: config.rotationStrategy,
                excludeIds: triedIds
            ) else {
                break
            }

            triedIds.insert(candidate.id)

            let shouldRenderAsAffiliateCard = candidate.contentType == .affiliateCard ||
                (candidate.contentType == .auto &&
                    (candidate.affiliate != nil || AffiliatePlatform.detect(candidate.url) != .other))

            if shouldRenderAsAffiliateCard {
                switch UrlSanitizer.validate(candidate.url, config: config) {
                case let .valid(normalizedUrl, _, host):
                    // Cards are drawn natively and never probed, so confirm the device can resolve the host
                    let reachable = hostResolver.canResolve(host: host)
                    if isCancelled() { return .cancelled }
                    guard reachable else {
                        failures.append((.networkUnavailable, "Unable to resolve ad host", nil))
                        continue
                    }
                    return .loaded(
                        PreparedAd(
                            adItem: candidate,
                            resolvedUrl: normalizedUrl,
                            resolvedContentType: .affiliateCard
                        )
                    )
                case let .invalid(reason):
                    failures.append((.emptyOrInvalidSources, reason, nil))
                    continue
                }
            }

            UrlAdsLogger.d(
                "Attempt \(attempt)/\(maxAttempts) probing id=\(candidate.id) " +
                    "url=\(UrlSanitizer.redactForLogging(candidate.url))"
            )

            switch prober.probe(url: candidate.url, config: config) {
            case let .success(resolvedUrl, _, httpContentType):
                if isCancelled() { return .cancelled }
                let resolvedType = resolveContentType(
                    declaredType: candidate.contentType,
                    resolvedUrl: resolvedUrl,
                    httpContentType: httpContentType,
                    hasAffiliateMetadata: candidate.affiliate != nil
                )
                return .loaded(
                    PreparedAd(
                        adItem: candidate,
                        resolvedUrl: resolvedUrl,
                        resolvedContentType: resolvedType
                    )
                )

            case let .failure(errorCode, message, cause):
                if isCancelled() { return .cancelled }
                UrlAdsLogger.w(
                    "Attempt \(attempt) failed for id=\(candidate.id): [\(errorCode.rawValue)] \(message)",
                    error: cause
                )
                failures.append((errorCode, message, cause))
            }
        }

        if isCancelled() { return .cancelled }

        guard let lastFailure = failures.last else {
            return .failed(
                UrlAdError(
                    code: .emptyOrInvalidSources,
                    message: "No eligible ad candidates available"
                )
            )
        }

        let finalCode: UrlAdErrorCode
        if failures.count == 1 && lastFailure.code == .loadTimeout {
            finalCode = .loadTimeout
        } else if failures.allSatisfy({ $0.code == .networkUnavailable }) {
            finalCode = .networkUnavailable
        } else if failures.count > 1 || config.maxFallbackAttempts > 0 {
            finalCode = .allFallbacksFailed
        } else {
            finalCode = lastFailure.code
        }

        return .failed(
            UrlAdError(
                code: finalCode,
                message: "Failed to load ad after \(failures.count) attempt(s): \(lastFailure.message)",
                underlyingError: lastFailure.error
            )
        )
    }

    internal func resolveContentType(
        declaredType: AdContentType,
        resolvedUrl: String,
        httpContentType: String?,
        hasAffiliateMetadata: Bool = false
    ) -> AdContentType {
        switch declaredType {
        case .image: return .image
        case .webPage: return .webPage
        case .affiliateCard: return .affiliateCard
        case .video: return .video
        case .auto:
            if hasAffiliateMetadata { return .affiliateCard }
            if UrlSanitizer.isImageContentType(httpContentType) ||
                UrlSanitizer.isLikelyImageUrl(resolvedUrl) {
                return .image
            }
            return .webPage
        }
    }
}
