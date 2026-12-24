import XCTest
@testable import FrogoUrlAds

final class EngineAndLifecycleTests: XCTestCase {
    private final class FakeClock: UrlAdsClock, @unchecked Sendable {
        var nowMs: Int64 = 1_000
        func elapsedRealtimeMillis() -> Int64 { nowMs }
    }

    private struct FakeProber: UrlPreflightProber {
        let handler: (String, UrlAdsConfig) -> ProbeResult
        func probe(url: String, config: UrlAdsConfig) -> ProbeResult {
            handler(url, config)
        }
    }

    private struct FakeHostResolver: HostResolver {
        let reachable: Bool
        func canResolve(host: String) -> Bool { reachable }
    }

    private final class ManualScheduler: CountdownScheduler {
        var scheduledBlock: (() -> Void)?
        var cancelled = false
        func schedule(afterMillis delayMillis: Int64, block: @escaping () -> Void) {
            cancelled = false
            scheduledBlock = block
        }
        func cancelAll() {
            cancelled = true
            scheduledBlock = nil
        }
        func fire() {
            let block = scheduledBlock
            scheduledBlock = nil
            block?()
        }
    }

    func testConfigClampsCloseDelayTimeoutFallbackAndDomains() {
        let config = UrlAdsConfig.Builder()
            .defaultCloseDelaySeconds(99)
            .loadTimeoutMillis(500)
            .maxFallbackAttempts(20)
            .cooldownSeconds(-5)
            .maxImpressionsPerSession(0)
            .allowedDomains(["*.Example.COM.", "  ads.org  "])
            .build()

        XCTAssertEqual(config.defaultCloseDelaySeconds, 5)
        XCTAssertEqual(config.loadTimeoutMillis, 3_000)
        XCTAssertEqual(config.maxFallbackAttempts, 5)
        XCTAssertEqual(config.cooldownSeconds, 0)
        XCTAssertNil(config.maxImpressionsPerSession)
        XCTAssertEqual(config.allowedDomains, ["example.com", "ads.org"])
    }

    func testRotationSequentialAndNonRepeatingRandom() {
        let engine = AdRotationEngine(randomInt: { _ in 0 })
        let items = [
            UrlAdItem(url: "https://a.example.com", id: "a"),
            UrlAdItem(url: "https://b.example.com", id: "b")
        ]

        XCTAssertEqual(engine.selectNext(items: items, strategy: .sequential)?.id, "a")
        XCTAssertEqual(engine.selectNext(items: items, strategy: .sequential)?.id, "b")
        XCTAssertEqual(engine.selectNext(items: items, strategy: .sequential)?.id, "a")

        engine.reset()
        let first = engine.selectNext(items: items, strategy: .random)?.id
        let second = engine.selectNext(items: items, strategy: .random)?.id
        XCTAssertNotEqual(first, second)
    }

    func testFallbackLoadCoordinatorHandlesFallbackAndOfflineNetworkError() {
        let config = UrlAdsConfig.Builder().maxFallbackAttempts(2).build()
        let pool = [
            UrlAdItem(url: "https://fail.example.com", id: "fail"),
            UrlAdItem(url: "https://ok.example.com", id: "ok")
        ]
        let coordinator = FallbackLoadCoordinator(
            rotationEngine: AdRotationEngine(),
            prober: FakeProber { url, _ in
                if url.contains("fail") {
                    return .failure(errorCode: .webRenderError, message: "HTTP 404")
                }
                return .success(resolvedUrl: url, statusCode: 200, contentType: "text/html")
            },
            hostResolver: FakeHostResolver(reachable: true)
        )

        let outcome = coordinator.executeLoad(pool: pool, config: config)
        guard case let .loaded(prepared) = outcome else {
            return XCTFail("Expected fallback success, got \(outcome)")
        }
        XCTAssertEqual(prepared.adItem.id, "ok")

        let offlineCoordinator = FallbackLoadCoordinator(
            rotationEngine: AdRotationEngine(),
            prober: FakeProber { _, _ in
                .failure(errorCode: .networkUnavailable, message: "offline")
            },
            hostResolver: FakeHostResolver(reachable: false)
        )
        let shopeePool = [UrlAdItem(url: "https://s.shopee.co.id/abc", id: "sp")]
        let offlineOutcome = offlineCoordinator.executeLoad(pool: shopeePool, config: config)
        guard case let .failed(error) = offlineOutcome else {
            return XCTFail("Expected offline failure")
        }
        XCTAssertEqual(error.code, .networkUnavailable)
    }

    func testFrequencyCapManagerUsesMonotonicClock() {
        let clock = FakeClock()
        let cap = FrequencyCapManager(clock: clock)
        let config = UrlAdsConfig.Builder()
            .cooldownSeconds(60)
            .maxImpressionsPerSession(2)
            .build()

        XCTAssertEqual(cap.checkEligibility(config: config), .allowed)
        cap.recordImpression()
        cap.recordDismissal()

        clock.nowMs += 30_000
        if case let .capped(_, remaining) = cap.checkEligibility(config: config) {
            XCTAssertEqual(remaining, 30_000)
        } else {
            XCTFail("Expected cooldown cap")
        }

        clock.nowMs += 31_000
        XCTAssertEqual(cap.checkEligibility(config: config), .allowed)
        cap.recordImpression()
        if case .capped = cap.checkEligibility(config: config) {
            // Expected session impression limit reached
        } else {
            XCTFail("Expected session cap")
        }
    }

    func testCountdownControllerPauseResumeAndImmediateUnlock() {
        let clock = FakeClock()
        let scheduler = ManualScheduler()
        var unlockedCount = 0
        var lastRemaining: Int64 = -1

        let controller = CountdownController(
            onTick: { rem, _ in lastRemaining = rem },
            onUnlocked: { unlockedCount += 1 },
            clock: clock,
            scheduler: scheduler
        )
        controller.start(delaySeconds: 3)
        XCTAssertEqual(lastRemaining, 3_000)
        XCTAssertTrue(controller.isLocked)

        clock.nowMs += 1_200
        controller.pause()
        XCTAssertEqual(controller.remainingMillisSnapshot, 1_800)

        clock.nowMs += 5_000
        controller.resume()
        XCTAssertEqual(controller.remainingMillisSnapshot, 1_800)

        controller.unlockImmediately()
        XCTAssertTrue(controller.isUnlocked)
        XCTAssertEqual(unlockedCount, 1)
    }

    func testSessionRegistrySweepsOrphanedDisplayLock() {
        let clock = FakeClock()
        let registry = InterstitialSessionRegistry(clock: clock, orphanTtlMillis: 60_000)
        XCTAssertTrue(registry.tryAcquireDisplay())
        _ = registry.register(
            adItem: UrlAdItem(url: "https://example.com"),
            resolvedUrl: "https://example.com",
            resolvedContentType: .webPage,
            configSnapshot: UrlAdsConfig.Builder().build(),
            showCallback: nil
        )
        XCTAssertTrue(registry.isShowing)

        clock.nowMs += 60_001
        XCTAssertFalse(registry.isShowing)
        XCTAssertEqual(registry.activeSessionCount(), 0)
    }

    func testAffiliateVariantRandomizerNeverRepeatsConsecutively() {
        AffiliateVariantRandomizer.resetForTesting()
        var prev = AffiliateVariantRandomizer.nextShopeeVariant(randomInt: { _ in 0 })
        for _ in 0..<10 {
            let next = AffiliateVariantRandomizer.nextShopeeVariant(randomInt: { _ in 0 })
            XCTAssertNotEqual(prev, next)
            prev = next
        }
    }
}
