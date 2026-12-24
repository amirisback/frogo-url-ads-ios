import Foundation

/// Structured error codes surfaced by `UrlAdError`.
public enum UrlAdErrorCode: String, CaseIterable, Sendable, Equatable {
    case notInitialized = "NOT_INITIALIZED"
    case emptyOrInvalidSources = "EMPTY_OR_INVALID_SOURCES"
    case networkUnavailable = "NETWORK_UNAVAILABLE"
    case loadTimeout = "LOAD_TIMEOUT"
    case webRenderError = "WEB_RENDER_ERROR"
    case allFallbacksFailed = "ALL_FALLBACKS_FAILED"
    case frequencyCapped = "FREQUENCY_CAPPED"
    case adNotReady = "AD_NOT_READY"
    case invalidActivityState = "INVALID_ACTIVITY_STATE"
    case alreadyShowing = "ALREADY_SHOWING"
}
