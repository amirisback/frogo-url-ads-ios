import Foundation

/// Minimal scheduler abstraction so `CountdownController` can be verified deterministically
/// in unit tests without a live RunLoop.
internal protocol CountdownScheduler: AnyObject {
    func schedule(afterMillis delayMillis: Int64, block: @escaping () -> Void)
    func cancelAll()
}

internal final class MainQueueCountdownScheduler: CountdownScheduler {
    private var pendingWorkItem: DispatchWorkItem?

    func schedule(afterMillis delayMillis: Int64, block: @escaping () -> Void) {
        cancelAll()
        let workItem = DispatchWorkItem(block: block)
        pendingWorkItem = workItem
        let interval = DispatchTimeInterval.milliseconds(Int(max(0, delayMillis)))
        DispatchQueue.main.asyncAfter(deadline: .now() + interval, execute: workItem)
    }

    func cancelAll() {
        pendingWorkItem?.cancel()
        pendingWorkItem = nil
    }
}

/// Pause/resume-aware countdown timer driven by monotonic `UrlAdsClock`.
/// Preserves remaining duration across pauses and prevents premature unlock before `start`
/// or re-locking after `unlockImmediately`.
internal final class CountdownController {
    static let tickIntervalMillis: Int64 = 50

    private let onTick: (_ remainingMillis: Int64, _ totalMillis: Int64) -> Void
    private let onUnlocked: () -> Void
    private let clock: UrlAdsClock
    private let scheduler: CountdownScheduler

    private var totalMillis: Int64 = 0
    private var remainingMillis: Int64 = 0
    private var lastTickRealtimeMs: Int64 = 0
    private var started: Bool = false
    private var running: Bool = false
    private var unlocked: Bool = false

    var isUnlocked: Bool { unlocked }
    var isStarted: Bool { started }
    var isLocked: Bool { !unlocked }

    var remainingMillisSnapshot: Int64 {
        if unlocked { return 0 }
        if !started { return totalMillis }
        if !running { return remainingMillis }
        let elapsed = max(0, clock.elapsedRealtimeMillis() - lastTickRealtimeMs)
        return max(0, remainingMillis - elapsed)
    }

    var totalMillisSnapshot: Int64 { totalMillis }

    init(
        onTick: @escaping (_ remainingMillis: Int64, _ totalMillis: Int64) -> Void,
        onUnlocked: @escaping () -> Void,
        clock: UrlAdsClock = SystemElapsedClock.shared,
        scheduler: CountdownScheduler = MainQueueCountdownScheduler()
    ) {
        self.onTick = onTick
        self.onUnlocked = onUnlocked
        self.clock = clock
        self.scheduler = scheduler
    }

    func start(delaySeconds: Int) {
        guard !unlocked, !started else { return }

        let clamped = min(max(delaySeconds, UrlAdsConfig.minCloseDelaySeconds), UrlAdsConfig.maxCloseDelaySeconds)
        started = true
        totalMillis = Int64(clamped) * 1_000
        remainingMillis = totalMillis

        if totalMillis <= 0 {
            unlockImmediately()
            return
        }

        running = true
        lastTickRealtimeMs = clock.elapsedRealtimeMillis()
        onTick(remainingMillis, totalMillis)
        scheduleNextTick()
    }

    func pause() {
        guard started, running, !unlocked else { return }
        let now = clock.elapsedRealtimeMillis()
        let elapsed = max(0, now - lastTickRealtimeMs)
        remainingMillis = max(0, remainingMillis - elapsed)
        running = false
        scheduler.cancelAll()
    }

    func resume() {
        guard started, !unlocked, !running else { return }
        if remainingMillis <= 0 {
            unlockImmediately()
            return
        }
        running = true
        lastTickRealtimeMs = clock.elapsedRealtimeMillis()
        onTick(remainingMillis, totalMillis)
        scheduleNextTick()
    }

    func unlockImmediately() {
        guard !unlocked else { return }
        unlocked = true
        running = false
        remainingMillis = 0
        scheduler.cancelAll()
        onUnlocked()
    }

    func restoreState(
        savedRemainingMillis: Int64,
        savedTotalMillis: Int64,
        wasStarted: Bool,
        wasUnlocked: Bool
    ) {
        scheduler.cancelAll()
        running = false
        totalMillis = max(0, savedTotalMillis)
        started = wasStarted

        if wasUnlocked {
            unlocked = true
            remainingMillis = 0
            onUnlocked()
            return
        }

        if wasStarted {
            remainingMillis = min(max(0, savedRemainingMillis), totalMillis)
            if remainingMillis <= 0 {
                unlockImmediately()
            } else {
                unlocked = false
                onTick(remainingMillis, totalMillis)
            }
        }
    }

    func stop() {
        running = false
        scheduler.cancelAll()
    }

    private func scheduleNextTick() {
        scheduler.schedule(afterMillis: Self.tickIntervalMillis) { [weak self] in
            self?.handleTick()
        }
    }

    private func handleTick() {
        guard started, running, !unlocked else { return }
        let now = clock.elapsedRealtimeMillis()
        let elapsed = max(0, now - lastTickRealtimeMs)
        lastTickRealtimeMs = now
        remainingMillis = max(0, remainingMillis - elapsed)

        if remainingMillis <= 0 {
            unlockImmediately()
        } else {
            onTick(remainingMillis, totalMillis)
            scheduleNextTick()
        }
    }
}
