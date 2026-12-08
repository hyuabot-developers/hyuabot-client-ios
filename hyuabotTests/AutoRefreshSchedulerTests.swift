//
//  AutoRefreshSchedulerTests.swift
//  hyuabotTests
//
//  The refresh cycle shared with Android: fetch at once, count down from the end of each fetch, and let manual
//  requests through only when no fetch is in flight and the last one ended at least 2 s ago.
//

@testable import hyuabot
import XCTest

@MainActor
private final class FakeClockEntry: AutoRefreshCancellable {
    let fireDate: Date
    let action: @MainActor () -> Void
    var isCancelled = false
    init(fireDate: Date, action: @escaping @MainActor () -> Void) {
        self.fireDate = fireDate
        self.action = action
    }

    func cancel() { isCancelled = true }
}

/// A clock that only moves when the test advances it.
@MainActor
private final class FakeClock: AutoRefreshClock {
    private(set) var now = Date(timeIntervalSinceReferenceDate: 0)
    private var entries: [FakeClockEntry] = []

    func schedule(after interval: TimeInterval, _ action: @escaping @MainActor () -> Void) -> AutoRefreshCancellable {
        let entry = FakeClockEntry(fireDate: now.addingTimeInterval(interval), action: action)
        entries.append(entry)
        return entry
    }

    func advance(by interval: TimeInterval) {
        let end = now.addingTimeInterval(interval)
        while let next = entries.filter({ !$0.isCancelled && $0.fireDate <= end }).min(by: { $0.fireDate < $1.fireDate }) {
            now = next.fireDate
            next.isCancelled = true
            next.action()
        }
        now = end
        entries.removeAll { $0.isCancelled }
    }
}

@MainActor
final class AutoRefreshSchedulerTests: XCTestCase {
    private var clock = FakeClock()
    private var fetchCount = 0
    private var pendingCompletions: [@MainActor () -> Void] = []

    override func setUp() {
        super.setUp()
        clock = FakeClock()
        fetchCount = 0
        pendingCompletions = []
    }

    private func makeScheduler(interval: TimeInterval = 15) -> AutoRefreshScheduler {
        AutoRefreshScheduler(interval: interval, minimumManualGap: 2, fetchTimeout: 30, clock: clock) { [weak self] completion in
            self?.fetchCount += 1
            self?.pendingCompletions.append(completion)
        }
    }

    private func completeFetch() {
        guard !pendingCompletions.isEmpty else { return XCTFail("no fetch in flight") }
        pendingCompletions.removeFirst()()
    }

    func testStartFetchesImmediately() {
        let scheduler = makeScheduler()
        scheduler.start()
        XCTAssertEqual(fetchCount, 1)
        XCTAssertTrue(scheduler.isFetching)
        XCTAssertNil(scheduler.nextFireDate)
    }

    func testCountdownStartsWhenTheFetchCompletes() {
        let scheduler = makeScheduler()
        scheduler.start()
        clock.advance(by: 3)
        completeFetch()
        XCTAssertFalse(scheduler.isFetching)
        XCTAssertEqual(scheduler.nextFireDate, clock.now.addingTimeInterval(15))

        clock.advance(by: 14.9)
        XCTAssertEqual(fetchCount, 1, "the 15 s are counted from completion, not from the start")
        clock.advance(by: 0.1)
        XCTAssertEqual(fetchCount, 2)
        XCTAssertTrue(scheduler.isFetching)
    }

    func testFailureKeepsTheCycleGoing() {
        let scheduler = makeScheduler(interval: 10)
        scheduler.start()
        // A failed fetch reports completion like a successful one.
        completeFetch()
        clock.advance(by: 10)
        completeFetch()
        clock.advance(by: 10)
        XCTAssertEqual(fetchCount, 3)
    }

    func testManualRequestFetchesAndResetsTheCountdown() {
        let scheduler = makeScheduler()
        scheduler.start()
        completeFetch()
        clock.advance(by: 10)

        XCTAssertTrue(scheduler.requestRefresh())
        XCTAssertEqual(fetchCount, 2)
        XCTAssertTrue(scheduler.isFetching)
        clock.advance(by: 1)
        completeFetch()
        XCTAssertEqual(scheduler.nextFireDate, clock.now.addingTimeInterval(15))

        // The old countdown (due 5 s after the request) no longer fires.
        clock.advance(by: 14)
        XCTAssertEqual(fetchCount, 2)
        clock.advance(by: 1)
        XCTAssertEqual(fetchCount, 3)
    }

    func testManualRequestIgnoredWhileInFlight() {
        let scheduler = makeScheduler()
        scheduler.start()
        XCTAssertFalse(scheduler.acceptsManualRequest)
        XCTAssertFalse(scheduler.requestRefresh())
        XCTAssertEqual(fetchCount, 1)
    }

    func testManualRequestIgnoredWithinMinimumGap() {
        let scheduler = makeScheduler()
        scheduler.start()
        completeFetch()
        clock.advance(by: 1.9)
        XCTAssertFalse(scheduler.requestRefresh())
        XCTAssertEqual(fetchCount, 1)
        clock.advance(by: 0.1)
        XCTAssertTrue(scheduler.requestRefresh())
        XCTAssertEqual(fetchCount, 2)
    }

    func testRetryIgnoringGapFetchesRightAfterACompletionButNotInFlight() {
        let scheduler = makeScheduler()
        scheduler.start()
        XCTAssertFalse(scheduler.requestRefresh(ignoringGap: true))
        completeFetch()
        clock.advance(by: 0.5)
        XCTAssertFalse(scheduler.acceptsManualRequest)
        XCTAssertTrue(scheduler.acceptsManualRequest(ignoringGap: true))
        XCTAssertTrue(scheduler.requestRefresh(ignoringGap: true))
        XCTAssertEqual(fetchCount, 2)
    }

    func testIgnoredRequestStillRunsItsCompletion() {
        let scheduler = makeScheduler()
        scheduler.start()
        let ended = expectation(description: "an ignored pull to refresh must still end its indicator")
        var ran = false
        scheduler.requestRefresh {
            ran = true
            ended.fulfill()
        }
        XCTAssertFalse(ran, "not ended inside the pull's own .valueChanged")
        wait(for: [ended], timeout: 1)
        XCTAssertTrue(ran)
    }

    func testAcceptedRequestRunsItsCompletionAfterTheFetch() {
        let scheduler = makeScheduler()
        scheduler.start()
        completeFetch()
        clock.advance(by: 5)
        var ended = 0
        scheduler.requestRefresh { ended += 1 }
        XCTAssertEqual(ended, 0)
        completeFetch()
        XCTAssertEqual(ended, 1)
    }

    func testStopClearsFetchingAndIgnoresLateCompletion() {
        let scheduler = makeScheduler()
        var states: [AutoRefreshScheduler.State] = []
        scheduler.onStateChange = { states.append($0) }
        scheduler.start()
        var ended = 0
        scheduler.stop()
        XCTAssertFalse(scheduler.isFetching)
        XCTAssertNil(scheduler.nextFireDate)
        XCTAssertEqual(states.last?.isFetching, false)

        // The response of the forgotten fetch arrives after the stop.
        completeFetch()
        XCTAssertNil(scheduler.nextFireDate)
        clock.advance(by: 60)
        XCTAssertEqual(fetchCount, 1)
        let ignored = expectation(description: "the ignored request still completes")
        scheduler.requestRefresh {
            ended += 1
            ignored.fulfill()
        }
        wait(for: [ignored], timeout: 1)
        XCTAssertEqual(ended, 1)
        XCTAssertEqual(fetchCount, 1, "a stopped scheduler does not fetch")
    }

    func testRestartAfterStopFetchesAgain() {
        let scheduler = makeScheduler()
        scheduler.start()
        scheduler.stop()
        scheduler.start()
        XCTAssertEqual(fetchCount, 2)
        // The first fetch's completion belongs to the stopped cycle.
        completeFetch()
        XCTAssertTrue(scheduler.isFetching)
        completeFetch()
        XCTAssertFalse(scheduler.isFetching)
    }

    func testTimeoutEndsAFetchWhoseCompletionNeverCame() {
        let scheduler = makeScheduler()
        scheduler.start()
        clock.advance(by: 30)
        XCTAssertFalse(scheduler.isFetching)
        XCTAssertEqual(scheduler.nextFireDate, clock.now.addingTimeInterval(15))
        // A late completion after the timeout changes nothing.
        completeFetch()
        XCTAssertEqual(scheduler.nextFireDate, clock.now.addingTimeInterval(15))
    }

    func testStateChangesReportFetchingAndCountdown() {
        let scheduler = makeScheduler()
        var states: [AutoRefreshScheduler.State] = []
        scheduler.onStateChange = { states.append($0) }
        scheduler.start()
        completeFetch()
        XCTAssertEqual(states.map(\.isFetching).suffix(2), [true, false])
        XCTAssertEqual(states.last?.nextFireDate, clock.now.addingTimeInterval(15))
        XCTAssertEqual(states.last?.interval, 15)
    }
}
