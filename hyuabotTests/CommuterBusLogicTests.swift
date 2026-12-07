//
//  CommuterBusLogicTests.swift
//  hyuabotTests
//
//  Mirrors Android CommuterLogicTest.kt with the same inline routes.
//

@testable import hyuabot
import XCTest

final class CommuterBusLogicTests: XCTestCase {
    private func stop(_ time: String?, _ name: String, _ lat: Double = 37.5, _ lng: Double = 127.0) -> CommuterStop {
        CommuterStop(time: time, name: name, detail: "", latitude: lat, longitude: lng)
    }

    private lazy var to4 = CommuterRoute(name: "4", summary: "천호", stops: [
        stop("06:35", "A", 37.5378, 127.1229), stop("06:39", "B"), stop("06:42", "C"), stop("06:46", "D", 37.5149, 127.0985),
        stop("06:49", "E"), stop("06:51", "F"), stop("07:12", "G"), stop("08:30", "ERICA 민주광장", 37.2991, 126.8348),
    ])
    private lazy var to5 = CommuterRoute(name: "5", summary: "정자", stops: [
        stop("07:15", "P", 37.3664, 127.1079), stop("08:30", "ERICA 민주광장", 37.2991, 126.8348),
    ])
    private lazy var from = CommuterRoute(name: "D", summary: "수지", stops: [
        stop("17:40", "ERICA 본관 앞", 37.2984, 126.8336), stop(nil, "상현", 0, 0), stop(nil, "모란", 0, 0),
    ])
    private lazy var routes = [to4, to5, from]
    private let monday = CommuterBusLogic.day(year: 2026, month: 11, day: 9)

    private func ctx(
        _ now: Int, _ location: ShuttleGeoCoordinate? = nil, period: String = "semester", holiday: String? = nil, date: Date? = nil
    ) -> CommuterServiceContext {
        CommuterServiceContext(date: date ?? monday, nowMinutes: now, periodType: period, holidayType: holiday, userLocation: location)
    }

    private func model(
        _ now: Int, _ location: ShuttleGeoCoordinate? = nil, _ selection: CommuterSelection = .auto,
        routes: [CommuterRoute]? = nil, holiday: String? = nil, period: String = "semester", date: Date? = nil
    ) -> CommuterScreenModel {
        CommuterBusLogic.makeModel(
            routes: routes ?? self.routes,
            context: ctx(now, location, period: period, holiday: holiday, date: date),
            selection: selection
        )
    }

    private func rows(_ model: CommuterScreenModel) -> [CommuterStopRow] {
        model.rows.compactMap { if case .stop(let row) = $0 { row } else { nil } }
    }

    private func point(_ lat: Double, _ lng: Double) -> ShuttleGeoCoordinate {
        ShuttleGeoCoordinate(latitude: lat, longitude: lng)
    }

    func testDirectionFollowsTheClockAndLastStop() {
        XCTAssertEqual(CommuterBusLogic.autoDirection(nowMinutes: 719), .toCampus)
        XCTAssertEqual(CommuterBusLogic.autoDirection(nowMinutes: 720), .fromCampus)
        XCTAssertEqual(from.direction, .fromCampus)
        XCTAssertEqual(to4.direction, .toCampus)
    }

    func testSegmentsListEveryRouteWithOneSelected() {
        let model = model(360)
        XCTAssertEqual(model.routes.map(\.name), ["4", "5", "D"])
        XCTAssertEqual(model.routes.map(\.isSelected), [true, false, false])
        XCTAssertEqual(model.routes.last?.direction, .fromCampus)
    }

    func testNearestBoardingStopPicksRoute() {
        let near = model(360, point(37.3664, 127.1079))
        XCTAssertEqual(near.selectedRouteName, "5")
        XCTAssertFalse(near.showsResetToNearest)
        XCTAssertEqual(near.hero?.kind, .near)
        let none = model(360)
        XCTAssertEqual(none.selectedRouteName, "4")
        XCTAssertTrue(rows(none).allSatisfy { !$0.isNear })
        let campus = model(360, point(37.2991, 126.8348))
        XCTAssertTrue(rows(campus).allSatisfy { !($0.stop.isCampus && $0.isNear) })
    }

    func testAfternoonPicksTheFromCampusRoute() {
        let model = model(13 * 60)
        XCTAssertEqual(model.selectedRouteName, "D")
        XCTAssertEqual(model.hero?.direction, .fromCampus)
        XCTAssertEqual(model.selectedDirection, .fromCampus)
    }

    func testManualSelectionShowsResetOnlyWhenDifferentFromAuto() throws {
        let location = point(37.3664, 127.1079)
        XCTAssertFalse(model(360, location, CommuterSelection(routeName: "5")).showsResetToNearest)
        let diff = model(360, location, CommuterSelection(routeName: "4"))
        XCTAssertTrue(diff.showsResetToNearest)
        XCTAssertEqual(diff.selectedRouteName, "4")
        // After a pick, the near stop is the nearest one on that route (its destination excluded).
        let near = rows(diff).filter(\.isNear)
        XCTAssertEqual(near.count, 1)
        XCTAssertFalse(try XCTUnwrap(near.first).stop.isCampus)
        XCTAssertEqual(diff.hero?.kind, .near)
        XCTAssertEqual(diff.hero?.stop.name, near.first?.stop.name)
        // A route of the other direction is picked in one step too.
        let other = model(360, location, CommuterSelection(routeName: "D"))
        XCTAssertEqual(other.selectedRouteName, "D")
        XCTAssertTrue(other.showsResetToNearest)
    }

    func testRouteForUsesNearestThenFirstOfDirection() {
        XCTAssertEqual(
            CommuterBusLogic.routeFor(routes: routes, context: ctx(360, point(37.3664, 127.1079)), direction: .toCampus), "5"
        )
        XCTAssertEqual(CommuterBusLogic.routeFor(routes: routes, context: ctx(360), direction: .fromCampus), "D")
    }

    func testHeroPicksNearThenNextBoardingThenFirst() throws {
        let near = try XCTUnwrap(model(6 * 60 + 38, point(37.5149, 127.0985)).hero)
        XCTAssertEqual(near.kind, .near)
        XCTAssertEqual(near.stop.name, "D")
        XCTAssertEqual(near.minutesLeft, 8)
        XCTAssertEqual(near.phase, .running)
        XCTAssertEqual(near.terminal.name, "ERICA 민주광장")
        let next = try XCTUnwrap(model(6 * 60 + 38).hero)
        XCTAssertEqual(next.kind, .next)
        XCTAssertEqual(next.stop.name, "B")
        let first = try XCTUnwrap(model(6 * 60).hero)
        XCTAssertEqual(first.kind, .first)
        XCTAssertEqual(first.phase, .beforeRun)
        XCTAssertEqual(first.minutesLeft, 35)
        let done = try XCTUnwrap(model(11 * 60).hero)
        XCTAssertEqual(done.phase, .finished)
        XCTAssertNil(done.minutesLeft)
    }

    func testHeroIsAbsentWhenNotRunning() {
        let weekend = model(8 * 60, date: CommuterBusLogic.day(year: 2026, month: 11, day: 14))
        XCTAssertFalse(weekend.running)
        XCTAssertNil(weekend.hero)
        XCTAssertNil(weekend.summary)
        XCTAssertTrue(rows(weekend).allSatisfy { !$0.hasBus })
        XCTAssertNil(model(480, holiday: "halt").hero)
        XCTAssertNil(model(480, holiday: "weekends").hero)
        XCTAssertNil(model(480, period: "vacation").hero)
        XCTAssertNil(model(480, period: "vacation_session").hero)
        XCTAssertNotNil(model(480).hero)
        XCTAssertEqual(model(480).summary, CommuterRouteSummary(routeName: "4", phase: .running))
    }

    func testFromCampusHeroUsesTheFirstCampusStopAndUnknownTerminal() throws {
        let hero = try XCTUnwrap(model(13 * 60, nil, CommuterSelection(routeName: "D")).hero)
        XCTAssertEqual(hero.kind, .first)
        XCTAssertEqual(hero.terminal.name, "모란")
        XCTAssertNil(hero.terminal.time)
        XCTAssertEqual(hero.phase, .beforeRun)
    }

    func testFoldAnchorUsesMinOfBusAndNearAndNeedsMoreThanTwo() {
        // 06:44: segment 2 (06:42–06:46), near D (index 3) → anchor min(3, 3) = 3 → fold 2 stops.
        let folded = model(6 * 60 + 44, point(37.5149, 127.0985))
        XCTAssertEqual(folded.rows.first, .fold(hiddenCount: 2, passed: true))
        XCTAssertEqual(rows(folded).first?.index, 2)
        let open = model(6 * 60 + 44, point(37.5149, 127.0985), CommuterSelection(expanded: true))
        XCTAssertEqual(rows(open).first?.index, 0)
        XCTAssertEqual(rows(model(6 * 60 + 36)).first?.index, 0)
        // Only a near stop and no bus: the dashed rail stays brand.
        XCTAssertEqual(model(6 * 60, point(37.5149, 127.0985)).rows.first, .fold(hiddenCount: 2, passed: false))
    }

    func testBusSitsOnCurrentSegmentAndRailsFollow() {
        let rows = rows(model(6 * 60 + 40))
        XCTAssertEqual(rows.filter(\.hasBus).map(\.index), [1])
        XCTAssertEqual(rows[1].railBottom, .split)
        XCTAssertEqual(rows[1].railTop, .done)
        XCTAssertEqual(rows[0].railBottom, .done)
        XCTAssertEqual(rows[2].railTop, .brand)
        XCTAssertEqual(rows[2].railBottom, .brand)
        XCTAssertEqual(rows[0].dot, .passed)
        XCTAssertEqual(rows[2].dot, .hollow)
        XCTAssertEqual(rows[0].railTop, .hidden)
        XCTAssertEqual(rows.last?.railBottom, .hidden)
        XCTAssertEqual(rows[0].tag, .departure)
        XCTAssertEqual(rows.last?.tag, .arrival)
        XCTAssertEqual(rows.last?.dot, .filled)
    }

    func testNearRowGetsNearDotAndNoSeparatorAroundIt() {
        let rows = rows(model(6 * 60, point(37.5149, 127.0985), CommuterSelection(expanded: true)))
        XCTAssertEqual(rows[3].dot, .near)
        XCTAssertFalse(rows[0].hasSeparator)
        XCTAssertTrue(rows[1].hasSeparator)
        XCTAssertFalse(rows[3].hasSeparator)
        XCTAssertFalse(rows[4].hasSeparator)
        XCTAssertTrue(rows[5].hasSeparator)
    }

    func testNoGapRowsAreEmitted() {
        let model = model(6 * 60, nil, CommuterSelection(expanded: true))
        XCTAssertEqual(model.rows.count, to4.stops.count)
        // The rail stays unbroken after a 20+ minute gap.
        XCTAssertEqual(rows(model)[5].railBottom, .brand)
    }

    func testPartialTimetableHasNoBus() {
        let model = model(18 * 60)
        XCTAssertEqual(model.selectedRouteName, "D")
        XCTAssertTrue(rows(model).allSatisfy { !$0.hasBus })
        XCTAssertEqual(rows(model).first?.tag, .departure)
        XCTAssertTrue(model.hasUnknownTimes)
        XCTAssertFalse(self.model(6 * 60).hasUnknownTimes)
    }

    func testFromCampusRouteIsDepartedOnceItLeavesCampus() {
        let pick = CommuterSelection(routeName: "D")
        let before = model(17 * 60 + 39, nil, pick)
        XCTAssertEqual(before.hero?.phase, .beforeRun)
        XCTAssertEqual(before.hero?.minutesLeft, 1)
        XCTAssertEqual(rows(before).first?.isPassed, false)
        let gone = model(17 * 60 + 40, nil, pick)
        XCTAssertEqual(gone.hero?.phase, .departed)
        XCTAssertNil(gone.hero?.minutesLeft)
        // Only the campus boarding stop is passed; later stops without times stay as they are.
        XCTAssertEqual(rows(gone).map(\.isPassed), [true, false, false])
        // A stop the bus has left is not highlighted as near, even at campus.
        let here = model(17 * 60 + 40, point(37.2984, 126.8336), pick)
        XCTAssertEqual(here.hero?.kind, .near)
        XCTAssertTrue(rows(here).allSatisfy { !$0.isNear })
        XCTAssertEqual(rows(here).first?.isPassed, true)
        // "이미 출발" lasts 30 minutes after leaving, then the route is finished.
        let window = CommuterBusLogic.departedWindowMinutes
        XCTAssertEqual(model(17 * 60 + 40 + window - 1, nil, pick).hero?.phase, .departed)
        XCTAssertEqual(model(17 * 60 + 40 + window, nil, pick).hero?.phase, .finished)
        XCTAssertEqual(model(22 * 60, nil, pick).hero?.phase, .finished)
    }

    func testTimedFromCampusRouteKeepsTheBusMarkerAfterDeparture() {
        let timed = CommuterRoute(name: "E", summary: "수원", stops: [
            stop("17:40", "ERICA 본관 앞", 37.2984, 126.8336), stop("18:10", "수원역"), stop("18:30", "화서역"),
        ])
        let departed = model(18 * 60, nil, CommuterSelection(routeName: "E"), routes: [timed])
        XCTAssertEqual(departed.hero?.phase, .departed)
        XCTAssertEqual(rows(departed).map(\.hasBus), [true, false, false])
        XCTAssertEqual(model(18 * 60 + 30, nil, CommuterSelection(routeName: "E"), routes: [timed]).hero?.phase, .finished)
    }

    func testPartialToCampusTimetableFinishesAfterMargin() {
        let partial = CommuterRoute(name: "6", summary: "광명", stops: [
            stop("07:00", "광명역", 37.41, 126.88), stop(nil, "철산역", 0, 0), stop(nil, "ERICA 민주광장", 37.2991, 126.8348),
        ])
        // 07:00 + 90 minutes = 08:30.
        XCTAssertEqual(model(8 * 60 + 29, nil, CommuterSelection(routeName: "6"), routes: [partial]).hero?.phase, .running)
        XCTAssertEqual(model(8 * 60 + 30, nil, CommuterSelection(routeName: "6"), routes: [partial]).hero?.phase, .finished)
    }

    func testTimetableWithoutAnyTimeNeverFinishes() {
        let untimed = CommuterRoute(name: "E", summary: "수지", stops: [
            stop(nil, "ERICA 본관", 37.29, 126.83), stop(nil, "b", 0, 0),
        ])
        XCTAssertEqual(model(23 * 60, nil, CommuterSelection(routeName: "E"), routes: [untimed]).hero?.phase, .running)
    }

    @MainActor
    func testDesignFixtureScenarios() {
        let design = CommuterDesignRoutes.all
        XCTAssertEqual(design.map(\.stops.count), [17, 13, 14])
        XCTAssertTrue(design[2].stops.dropFirst().allSatisfy { !$0.hasCoordinate })
        let standard = CommuterDebugFixture.scenario(.standard)
        let model = CommuterBusLogic.makeModel(routes: standard.routes, context: standard.context, selection: .auto)
        XCTAssertEqual(model.selectedRouteName, "4")
        XCTAssertEqual(model.hero?.kind, .near)
        XCTAssertEqual(rows(model).filter(\.hasBus).count, 1)
        let off = CommuterDebugFixture.scenario(.off)
        let offModel = CommuterBusLogic.makeModel(routes: off.routes, context: off.context, selection: .auto)
        XCTAssertEqual(offModel.selectedRouteName, "D")
        XCTAssertNil(offModel.hero)
        XCTAssertEqual(rows(offModel).first?.isNear, true)
        let departed = CommuterDebugFixture.scenario(.departed)
        XCTAssertEqual(
            CommuterBusLogic.makeModel(routes: departed.routes, context: departed.context, selection: .auto).hero?.phase, .departed
        )
    }

    func testDateHelpersAndCoordinateSentinel() {
        XCTAssertEqual(CommuterBusLogic.minutes("07:33:00"), 453)
        XCTAssertEqual(CommuterBusLogic.minutes("06:00:30"), 360)
        XCTAssertNil(CommuterBusLogic.minutes("24:00"))
        XCTAssertFalse(CommuterStop(time: nil, name: "x", detail: "", latitude: 0, longitude: 127.1).hasCoordinate)
        XCTAssertTrue(CommuterStop(time: nil, name: "x", detail: "", latitude: 37.3, longitude: 0).hasCoordinate)
    }

    func testClockUsesSeoulDayBoundary() throws {
        let sunday = CommuterBusLogic.day(year: 2026, month: 11, day: 8)
        XCTAssertEqual(CommuterBusLogic.clockAction(contextDate: sunday.addingTimeInterval(1439 * 60), now: monday), .reloadContext)
        XCTAssertEqual(
            CommuterBusLogic.clockAction(contextDate: sunday.addingTimeInterval(600 * 60), now: sunday.addingTimeInterval(605 * 60)),
            .tick(nowMinutes: 605)
        )
        let utcNow = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-08T15:00:00Z"))
        XCTAssertEqual(CommuterBusLogic.clockAction(contextDate: sunday, now: utcNow), .reloadContext)
    }
}
