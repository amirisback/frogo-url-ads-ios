import Foundation
#if canImport(os)
import os
#endif

internal enum UrlAdsLogger {
    private static let lock = NSLock()
    private static var _enabled: Bool = false

    static var enabled: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _enabled
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            _enabled = newValue
        }
    }

    #if canImport(os)
    @available(iOS 14.0, macOS 11.0, *)
    private static let logger = Logger(subsystem: "com.frogobox.urlads", category: "UrlAdsSdk")
    #endif

    static func d(_ message: String) {
        guard enabled else { return }
        #if canImport(os)
        if #available(iOS 14.0, macOS 11.0, *) {
            logger.debug("\(message, privacy: .public)")
            return
        }
        #endif
        NSLog("[UrlAdsSdk] DEBUG: %@", message)
    }

    static func w(_ message: String, error: Error? = nil) {
        guard enabled else { return }
        let fullMessage = error.map { "\(message) | error=\($0.localizedDescription)" } ?? message
        #if canImport(os)
        if #available(iOS 14.0, macOS 11.0, *) {
            logger.warning("\(fullMessage, privacy: .public)")
            return
        }
        #endif
        NSLog("[UrlAdsSdk] WARN: %@", fullMessage)
    }
}
