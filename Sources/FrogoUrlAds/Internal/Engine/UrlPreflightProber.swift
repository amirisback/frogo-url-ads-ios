import Foundation

internal enum ProbeResult: Equatable {
    case success(resolvedUrl: String, statusCode: Int, contentType: String?)
    case failure(errorCode: UrlAdErrorCode, message: String, underlyingError: Error? = nil)

    static func == (lhs: ProbeResult, rhs: ProbeResult) -> Bool {
        switch (lhs, rhs) {
        case let (.success(lUrl, lCode, lType), .success(rUrl, rCode, rType)):
            return lUrl == rUrl && lCode == rCode && lType == rType
        case let (.failure(lCode, lMsg, _), .failure(rCode, rMsg, _)):
            return lCode == rCode && lMsg == rMsg
        default:
            return false
        }
    }
}

/// Abstraction for preflight URL verification prior to interstitial presentation.
internal protocol UrlPreflightProber: Sendable {
    func probe(url: String, config: UrlAdsConfig) -> ProbeResult
}
