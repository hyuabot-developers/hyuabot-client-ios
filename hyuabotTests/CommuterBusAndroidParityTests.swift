//
//  CommuterBusAndroidParityTests.swift
//  hyuabotTests
//
//  Ports of the Android client's CommuterLogicTest.kt on the same synthetic routes.
//

@testable import hyuabot
import XCTest

final class CommuterBusAndroidParityTests: XCTestCase {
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
    private let nearP = ShuttleGeoCoordinate(latitude: 37.3664, longitude: 127.1079)
    private let nearD = ShuttleGeoCoordinate(latitude: 37.5149, longitude: 127.0985)

    private func ctx(
        _ now: Int, _ location: ShuttleGeoCoordinate? = nil, period: String = "semester", holiday: String? = nil,
        date: Date? = nil
    ) -> CommuterServiceContext {
        CommuterServiceContext(
            date: date ?? monday, nowMinutes: now, periodType: period, periodEndDay: nil, holidayType: holiday,
            nextRunDay: nil, userLocation: location
        )
    }

    private func model(_ context: CommuterServiceContext, _ selection: CommuterSelection = .auto) -> CommuterScreenModel {
        CommuterBusLogic.makeModel(routes: routes, context: context, selection: selection)
    }

    private func rows(_ model: CommuterScreenModel) -> [CommuterStopRow] {
        model.rows.compactMap {
            if case let .stop(row) = $0 { row } else { nil }
        }
    }

    private func pick(_ name: String?, expanded: Bool = false) -> CommuterSelection {
        CommuterSelection(routeName: name, expanded: expanded)
    }

    func testDirectionFollowsTheClockAndLastStop() {
        XCTAssertEqual(CommuterBusLogic.autoDirection(nowMinutes: 719), .toCampus)
        XCTAssertEqual(CommuterBusLogic.autoDirection(nowMinutes: 720), .fromCampus)
        XCTAssertEqual(from.direction, .fromCampus)
        XCTAssertEqual(to4.direction, .toCampus)
    }

    func testSegmentsListEveryRouteWithOneSelected() {
        let model = model(ctx(6 * 60))
        XCTAssertEqual(model.routes.map(\.name), ["4", "5", "D"])
        XCTAssertEqual(model.routes.map(\.isSelected), [true, false, false])
        XCTAssertEqual(model.routes.last?.direction, .fromCampus)
    }

    func testNearestBoardingStopPicksRoute() {
        let near = model(ctx(6 * 60, nearP))
        XCTAssertEqual(near.selectedRouteName, "5")
        XCTAssertFalse(near.showsResetToNearest)
        XCTAssertEqual(near.hero?.kind, .near)
        let none = model(ctx(6 * 60))
        XCTAssertEqual(none.selectedRouteName, "4")
        XCTAssertTrue(rows(none).allSatisfy { !$0.isNear })
        let campus = model(ctx(6 * 60, ShuttleGeoCoordinate(latitude: 37.2991, longitude: 126.8348)))
        XCTAssertTrue(rows(campus).allSatisfy { !($0.stop.isCampus && $0.isNear) })
    }

    func testAfternoonPicksTheFromCampusRoute() {
        let model = model(ctx(13 * 60))
        XCTAssertEqual(model.selectedRouteName, "D")
        XCTAssertEqual(model.hero?.direction, .fromCampus)
    }

    func testManualSelectionShowsResetOnlyWhenDifferentFromAuto() throws {
        XCTAssertFalse(model(ctx(360, nearP), pick("5")).showsResetToNearest)
        let diff = model(ctx(360, nearP), pick("4"))
        XCTAssertTrue(diff.showsResetToNearest)
        XCTAssertEqual(diff.selectedRouteName, "4")
        let near = rows(diff).filter(\.isNear)
        XCTAssertEqual(near.count, 1)
        XCTAssertFalse(try XCTUnwrap(near.first).stop.isCampus)
        XCTAssertEqual(diff.hero?.kind, .near)
        XCTAssertEqual(diff.hero?.stop.name, near.first?.stop.name)
        let other = model(ctx(360, nearP), pick("D"))
        XCTAssertEqual(other.selectedRouteName, "D")
        XCTAssertTrue(other.showsResetToNearest)
    }

    func testManualRouteHighlightsNearestStopWithinThatRoute() {
        // Near route 4's stop D, then pick route 5: its own nearest boarding stop (P) is highlighted.
        let model = model(ctx(360, nearD), pick("5"))
        XCTAssertEqual(rows(model).filter(\.isNear).map(\.stop.name), ["P"])
        XCTAssertEqual(model.hero?.stop.name, "P")
    }

    func testRouteForUsesNearestThenFirstOfDirection() {
        XCTAssertEqual(CommuterBusLogic.routeFor(routes: routes, context: ctx(360, nearP), direction: .toCampus), "5")
        XCTAssertEqual(CommuterBusLogic.routeFor(routes: routes, context: ctx(360), direction: .fromCampus), "D")
    }

    func testHeroPicksNearThenNextBoardingThenFirst() throws {
        let near = try XCTUnwrap(model(ctx(6 * 60 + 38, nearD)).hero)
        XCTAssertEqual(near.kind, .near)
        XCTAssertEqual(near.stop.name, "D")
        XCTAssertEqual(near.minutesLeft, 8)
        XCTAssertEqual(near.phase, .running)
        XCTAssertEqual(near.terminal.name, "ERICA 민주광장")
        let next = try XCTUnwrap(model(ctx(6 * 60 + 38)).hero)
        XCTAssertEqual(next.kind, .next)
        XCTAssertEqual(next.stop.name, "B")
        let first = try XCTUnwrap(model(ctx(6 * 60)).hero)
        XCTAssertEqual(first.kind, .first)
        XCTAssertEqual(first.phase, .beforeRun)
        XCTAssertEqual(first.minutesLeft, 35)
        let done = try XCTUnwrap(model(ctx(11 * 60)).hero)
        XCTAssertEqual(done.phase, .finished)
        XCTAssertNil(done.minutesLeft)
    }

    func testHeroIsAbsentWhenNotRunning() {
        let weekend = model(ctx(8 * 60, date: CommuterBusLogic.day(year: 2026, month: 11, day: 14)))
        XCTAssertFalse(weekend.running)
        XCTAssertNil(weekend.hero)
        XCTAssertTrue(rows(weekend).allSatisfy { !$0.hasBus })
        XCTAssertNil(model(ctx(480, holiday: "halt")).hero)
        XCTAssertNil(model(ctx(480, holiday: "weekends")).hero)
        XCTAssertNil(model(ctx(480, period: "vacation")).hero)
        XCTAssertNil(model(ctx(480, period: "vacation_session")).hero)
        XCTAssertNotNil(model(ctx(480)).hero)
    }

    func testFromCampusHeroUsesTheFirstCampusStopAndUnknownTerminal() throws {
        let hero = try XCTUnwrap(model(ctx(13 * 60), pick("D")).hero)
        XCTAssertEqual(hero.kind, .first)
        XCTAssertEqual(hero.terminal.name, "모란")
        XCTAssertNil(hero.terminal.time)
        XCTAssertEqual(hero.phase, .beforeRun)
    }

    func testFoldAnchorUsesMinOfBusAndNearAndNeedsMoreThanTwo() {
        let folded = model(ctx(6 * 60 + 44, nearD))
        XCTAssertEqual(folded.rows.first, .fold(hiddenCount: 2, passed: true))
        XCTAssertEqual(rows(folded).first?.index, 2)
        XCTAssertEqual(rows(model(ctx(6 * 60 + 44, nearD), pick(nil, expanded: true))).first?.index, 0)
        XCTAssertEqual(rows(model(ctx(6 * 60 + 36))).first?.index, 0)
        XCTAssertEqual(model(ctx(6 * 60, nearD)).rows.first, .fold(hiddenCount: 2, passed: false))
    }

    func testBusSitsOnCurrentSegmentAndRailsFollow() {
        let rows = rows(model(ctx(6 * 60 + 40)))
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
        let rows = rows(model(ctx(6 * 60, nearD), pick(nil, expanded: true)))
        XCTAssertEqual(rows[3].dot, .near)
        XCTAssertFalse(rows[0].hasSeparator)
        XCTAssertTrue(rows[1].hasSeparator)
        XCTAssertFalse(rows[3].hasSeparator)
        XCTAssertFalse(rows[4].hasSeparator)
        XCTAssertTrue(rows[5].hasSeparator)
    }

    func testNoGapRowsAreEmittedAnymore() {
        let model = model(ctx(6 * 60), pick(nil, expanded: true))
        XCTAssertEqual(model.rows.count, to4.stops.count)
        XCTAssertEqual(rows(model)[5].railBottom, .brand)
    }

    func testPartialTimetableHasNoBus() {
        let model = model(ctx(18 * 60))
        XCTAssertEqual(model.selectedRouteName, "D")
        XCTAssertEqual(model.hero?.phase, .running)
        XCTAssertTrue(rows(model).allSatisfy { !$0.hasBus })
        XCTAssertEqual(rows(model).first?.tag, .departure)
        XCTAssertTrue(model.isPartial)
    }

    func testMinutesParsing() {
        XCTAssertEqual(CommuterBusLogic.minutes("06:00:30"), 360)
        XCTAssertNil(CommuterBusLogic.minutes("24:00"))
    }
}
