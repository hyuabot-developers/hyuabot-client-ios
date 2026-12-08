//
//  ShuttleRealtimeRenderCountTests.swift
//  hyuabotTests
//
//  How much of the shuttle realtime screen a 10 s poll rebuilds. The poll is simulated by
//  publishing to the shared relays exactly as the fetch handler does.
//

@_spi(Unsafe)
import Api
@_spi(Unsafe)
import ApolloAPI
@testable import hyuabot
import XCTest

@MainActor
final class ShuttleRealtimeRenderCountTests: XCTestCase {
    private typealias Stop = ShuttleRealtimePageQuery.Data.Shuttle.Stop
    private typealias NoticeItem = ShuttleRealtimePageQuery.Data.Notice.Notice

    override func setUp() {
        super.setUp()
        ReloadCounter.install()
        // The app hosting the tests has its own shuttle screen polling the server into the same relays. Pause it.
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        // Let a request it already sent finish before measuring.
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        let shared = ShuttleRealtimeData.shared
        shared.arrival.accept([])
        shared.notices.accept([])
        shared.isHalted.accept(false)
    }

    override func tearDown() {
        ReloadCounter.clearScope()
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        super.tearDown()
    }

    private func makeScreen() -> ShuttleRealtimeVC {
        let screen = ShuttleRealtimeVC(initialStopID: "dormitory_o")
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = UINavigationController(rootViewController: screen)
        screen.loadViewIfNeeded()
        screen.view.layoutIfNeeded()
        ReloadCounter.scope(to: screen)
        return screen
    }

    func testPollWithSameStopsInSameMinuteDoesNotReloadTables() throws {
        let screen = makeScreen()
        let stops = [stop("dormitory_o"), stop("station")]
        ShuttleRealtimeData.shared.arrival.accept(stops)
        settle()
        ReloadCounter.reset()

        ShuttleRealtimeData.shared.arrival.accept(stops)
        settle()
        try XCTSkipUnless(ShuttleRealtimeData.shared.arrival.value == stops, "the host app published live data during the test")

        ReloadCounter.report("[render] shuttle: 10 s poll, same stops -> table reloads = \(ReloadCounter.tables)")
        XCTAssertEqual(ReloadCounter.tables, 0)
        _ = screen
    }

    func testPollWithChangedStopsReloadsOnlyTheVisibleTab() throws {
        let screen = makeScreen()
        ShuttleRealtimeData.shared.arrival.accept([stop("dormitory_o")])
        settle()
        ReloadCounter.reset()

        let changed = [stop("dormitory_o"), stop("station")]
        ShuttleRealtimeData.shared.arrival.accept(changed)
        settle()
        try XCTSkipUnless(ShuttleRealtimeData.shared.arrival.value == changed, "the host app published live data during the test")

        ReloadCounter.report("[render] shuttle: 10 s poll, changed stops -> table reloads = \(ReloadCounter.tables)")
        // The visible tab has two tables (by destination and by time).
        XCTAssertLessThanOrEqual(ReloadCounter.tables, 2)
        _ = screen
    }

    func testPollWithSameNoticesDoesNotResetCarousel() throws {
        let screen = makeScreen()
        let notices = [notice("셔틀 시간표 변경"), notice("기말고사 증차")]
        ShuttleRealtimeData.shared.notices.accept(notices)
        settle()
        ReloadCounter.reset()

        ShuttleRealtimeData.shared.notices.accept(notices)
        settle()
        try XCTSkipUnless(ShuttleRealtimeData.shared.notices.value == notices, "the host app published live data during the test")

        ReloadCounter.report("[render] shuttle: 10 s poll, same notices -> collection reloads = \(ReloadCounter.collections)")
        XCTAssertEqual(ReloadCounter.collections, 0)
        _ = screen
    }

    /// Lets reloads queued for the next run loop happen before counting.
    private func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    }

    func testScreenIsReleased() {
        weak var weakScreen: ShuttleRealtimeVC?
        autoreleasepool {
            let screen = makeScreen()
            weakScreen = screen
            ShuttleRealtimeData.shared.arrival.accept([stop("dormitory_o")])
            settle()
        }
        settle()
        XCTAssertNil(weakScreen, "a released shuttle screen must stop listening to the shared relays")
    }

    // MARK: - Fixtures

    private func stop(_ name: String) -> Stop {
        Stop(_dataDict: DataDict(data: [
            "__typename": "ShuttleStop",
            "latitude": 37.3,
            "longitude": 126.8,
            "name": name,
            "timetable": DataDict(data: [
                "__typename": "ShuttleTimetable",
                "order": [DataDict](),
                "destination": [DataDict](),
            ], fulfilledFragments: [ObjectIdentifier(Stop.Timetable.self)]),
        ], fulfilledFragments: [ObjectIdentifier(Stop.self)]))
    }

    private func notice(_ title: String) -> NoticeItem {
        NoticeItem(_dataDict: DataDict(data: [
            "__typename": "Notice",
            "title": title,
            "url": "https://hyuabot.app",
            "expiredAt": "2099-01-01T00:00:00+09:00",
        ], fulfilledFragments: [ObjectIdentifier(NoticeItem.self)]))
    }
}
