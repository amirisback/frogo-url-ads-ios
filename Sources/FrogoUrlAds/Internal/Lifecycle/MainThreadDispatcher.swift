import Foundation

/// Dispatches all SDK callbacks onto the main queue to guarantee thread safety
/// and prevent re-entrant state corruption.
internal enum MainThreadDispatcher {
    static var executeSynchronouslyForTesting: Bool = false

    static func post(_ action: @escaping () -> Void) {
        if executeSynchronouslyForTesting {
            action()
            return
        }
        DispatchQueue.main.async(execute: action)
    }
}
