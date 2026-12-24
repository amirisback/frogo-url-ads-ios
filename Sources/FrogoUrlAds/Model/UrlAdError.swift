import Foundation

/// Describes a non-fatal error returned via SDK load or show callbacks.
public struct UrlAdError: Error, LocalizedError, Equatable, @unchecked Sendable {
    public let code: UrlAdErrorCode
    public let message: String
    public let underlyingError: Error?

    public init(code: UrlAdErrorCode, message: String, underlyingError: Error? = nil) {
        self.code = code
        self.message = message
        self.underlyingError = underlyingError
    }

    public var errorDescription: String? {
        "[\(code.rawValue)] \(message)"
    }

    public static func == (lhs: UrlAdError, rhs: UrlAdError) -> Bool {
        lhs.code == rhs.code && lhs.message == rhs.message
    }
}
