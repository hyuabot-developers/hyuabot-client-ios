//
//  AppSessionCoreTests.swift
//  hyuabot
//

@testable import hyuabot
import XCTest

final class AppSessionCoreTests: XCTestCase {
    private let hour: TimeInterval = 60 * 60

    private final class Harness: @unchecked Sendable, AppSessionPersistence {
        private let lock = NSLock()
        private var stored = AppSessionState()
        private var time = Date(timeIntervalSince1970: 1_800_000_000)
        private var calls = 0
        private var failNext = false

        var now: Date {
            get { lock.withLock { time } }
            set { lock.withLock { time = newValue } }
        }

        var callCount: Int {
            lock.withLock { calls }
        }

        var shouldFail: Bool {
            get { lock.withLock { failNext } }
            set { lock.withLock { failNext = newValue } }
        }

        var state: AppSessionState {
            get { lock.withLock { stored } }
            set { lock.withLock { stored = newValue } }
        }

        func load() -> AppSessionState {
            state
        }

        func save(_ state: AppSessionState) {
            self.state = state
        }

        func obtain() throws -> IssuedAppSession {
            try lock.withLock {
                calls += 1
                if failNext {
                    throw URLError(.notConnectedToInternet)
                }
                return IssuedAppSession(token: "token-\(calls)", expiresAt: time.addingTimeInterval(24 * 60 * 60))
            }
        }

        func makeCore() -> AppSessionCore {
            AppSessionCore(
                persistence: self,
                now: { self.now },
                randomFraction: { 0.5 },
                obtainSession: { try self.obtain() }
            )
        }
    }

    func testNoTokenUntilTheFirstRefresh() async {
        let harness = Harness()
        let core = harness.makeCore()
        XCTAssertNil(core.currentToken())

        await core.refreshIfNeeded()

        XCTAssertEqual(core.currentToken(), "token-1")
        XCTAssertEqual(harness.state.token, "token-1")
    }

    func testRenewsOnlyFromTheRandomRenewPoint() async {
        let harness = Harness()
        let core = harness.makeCore()
        await core.refreshIfNeeded()
        let renewAt = harness.state.renewAt
        // With a random fraction of 0.5, renewal lands 9 hours before a 24-hour expiry.
        XCTAssertEqual(renewAt.timeIntervalSince(harness.now), 15 * hour, accuracy: 1)

        harness.now = renewAt.addingTimeInterval(-1)
        await core.refreshIfNeeded()
        XCTAssertEqual(harness.callCount, 1)

        harness.now = renewAt
        await core.refreshIfNeeded()
        XCTAssertEqual(harness.callCount, 2)
        XCTAssertEqual(core.currentToken(), "token-2")
    }

    func testFailuresBackOffAndKeepTheOldToken() async {
        let harness = Harness()
        let core = harness.makeCore()
        await core.refreshIfNeeded()
        harness.now = harness.state.renewAt
        harness.shouldFail = true

        await core.refreshIfNeeded()
        XCTAssertEqual(core.currentToken(), "token-1")
        XCTAssertEqual(harness.state.consecutiveFailures, 1)

        harness.now = harness.now.addingTimeInterval(4 * 60)
        await core.refreshIfNeeded()
        XCTAssertEqual(harness.callCount, 2)

        harness.now = harness.now.addingTimeInterval(60)
        harness.shouldFail = false
        await core.refreshIfNeeded()
        XCTAssertEqual(core.currentToken(), "token-3")
        XCTAssertEqual(harness.state.consecutiveFailures, 0)
    }

    func testBackoffIsPersistedAcrossLaunches() async {
        let harness = Harness()
        harness.shouldFail = true
        await harness.makeCore().refreshIfNeeded()
        XCTAssertEqual(harness.callCount, 1)

        await harness.makeCore().refreshIfNeeded()
        XCTAssertEqual(harness.callCount, 1)
    }

    func testConcurrentRefreshesShareOneRequest() async {
        let harness = Harness()
        let core = harness.makeCore()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0 ..< 10 {
                group.addTask { await core.refreshIfNeeded() }
            }
        }
        XCTAssertEqual(harness.callCount, 1)
    }

    func testASkewedClockDoesNotAttestOnEveryForeground() async {
        let harness = Harness()
        // The server's expiry is already in the past by this device's clock.
        let core = AppSessionCore(
            persistence: harness,
            now: { harness.now },
            randomFraction: { 0.5 },
            obtainSession: { IssuedAppSession(token: "skewed", expiresAt: harness.now.addingTimeInterval(-60 * 60)) }
        )
        await core.refreshIfNeeded()
        let first = harness.state.nextAttemptAt
        harness.now = harness.now.addingTimeInterval(30 * 60)
        await core.refreshIfNeeded()
        XCTAssertEqual(harness.state.nextAttemptAt, first)

        harness.now = harness.now.addingTimeInterval(30 * 60)
        await core.refreshIfNeeded()
        XCTAssertGreaterThan(harness.state.nextAttemptAt, first)
    }

    func testExpiredTokensAreNotSent() {
        let harness = Harness()
        harness.state = AppSessionState(
            token: "old",
            expiresAt: harness.now.addingTimeInterval(30),
            renewAt: .distantPast,
            nextAttemptAt: .distantFuture
        )
        XCTAssertNil(harness.makeCore().currentToken())
    }

    func testBackoffDoublesUpToSixHours() {
        XCTAssertEqual(AppSessionCore.backoff(failures: 1), 5 * 60)
        XCTAssertEqual(AppSessionCore.backoff(failures: 2), 10 * 60)
        XCTAssertEqual(AppSessionCore.backoff(failures: 4), 40 * 60)
        XCTAssertEqual(AppSessionCore.backoff(failures: 10), 6 * hour)
        XCTAssertEqual(AppSessionCore.backoff(failures: 100), 6 * hour)
    }

    func testParsesJavaInstants() {
        let expected = Date(timeIntervalSince1970: 1_798_000_000)
        XCTAssertEqual(AppSessionManager.parseInstant("2026-12-23T04:26:40Z"), expected)
        XCTAssertEqual(AppSessionManager.parseInstant("2026-12-23T04:26:40.123456789Z"), expected)
        XCTAssertNil(AppSessionManager.parseInstant("tomorrow"))
    }
}

final class AppVersionTests: XCTestCase {
    func testComparesComponentsAsNumbers() {
        XCTAssertTrue(AppVersion.isBelow("26.12.01", minimum: "26.12.17"))
        XCTAssertTrue(AppVersion.isBelow("26.9.30", minimum: "26.10.1"))
        XCTAssertTrue(AppVersion.isBelow("25.12.31", minimum: "26.01.01"))
        XCTAssertFalse(AppVersion.isBelow("26.12.17", minimum: "26.12.17"))
        XCTAssertFalse(AppVersion.isBelow("26.12.18", minimum: "26.12.17"))
        XCTAssertFalse(AppVersion.isBelow("26.10.1", minimum: "26.9.30"))
        XCTAssertFalse(AppVersion.isBelow("26.12.01", minimum: "00.00.00"))
    }

    func testMalformedVersionsNeverForceAnUpdate() {
        XCTAssertFalse(AppVersion.isBelow("26.12.01-beta", minimum: "27.01.01"))
        XCTAssertFalse(AppVersion.isBelow("26.12.01", minimum: ""))
        XCTAssertFalse(AppVersion.isBelow("26.12.01", minimum: "latest"))
        XCTAssertFalse(AppVersion.isBelow("26..01", minimum: "27.01.01"))
    }

    func testUpdatePolicyFailsOpen() {
        let url = "https://apps.apple.com/app/id6467175381"
        let config = { (minimum: String?, updateURL: String?) in
            AppUpdatePolicy.PlatformConfig(minimumVersion: minimum, latestVersion: nil, updateUrl: updateURL)
        }
        XCTAssertEqual(
            AppUpdatePolicy.requiredUpdateURL(config: config("27.01.01", url), currentVersion: "26.12.17")?.absoluteString,
            url
        )
        XCTAssertNil(AppUpdatePolicy.requiredUpdateURL(config: config("26.12.17", url), currentVersion: "26.12.17"))
        XCTAssertNil(AppUpdatePolicy.requiredUpdateURL(config: config("27.01.01", ""), currentVersion: "26.12.17"))
        XCTAssertNil(AppUpdatePolicy.requiredUpdateURL(config: config("27.01.01", nil), currentVersion: "26.12.17"))
        XCTAssertNil(AppUpdatePolicy.requiredUpdateURL(config: config(nil, url), currentVersion: "26.12.17"))
    }
}
