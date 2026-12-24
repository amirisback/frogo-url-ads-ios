#if canImport(UIKit) && !os(watchOS)
import UIKit

internal enum ViewControllerStateGuard {
    static func isUsable(_ viewController: UIViewController?) -> Bool {
        guard let vc = viewController else { return false }
        guard !vc.isBeingDismissed, !vc.isMovingFromParent else { return false }
        guard vc.presentedViewController == nil else { return false }
        return vc.viewIfLoaded?.window != nil
    }
}
#endif
