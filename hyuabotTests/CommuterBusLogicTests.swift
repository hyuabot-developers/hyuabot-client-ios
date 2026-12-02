//
//  CommuterBusLogicTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

final class CommuterBusLogicTests: XCTestCase {
    private let routes = CommuterDesignRoutes.all
    private let monday = CommuterBusLogic.day(year: 2026, month: 11, day: 9)

    private func context(
        _ date: Date,
        _ minute: Int,
        period: String? = "semester",
        holiday: String? = nil,
        next: Date? = nil,
        location: ShuttleGeoCoordinate? = nil,
        end: Date? = nil
    ) -> CommuterServiceContext {
        CommuterServiceContext(
            date: date,
            nowMinutes: minute,
            periodType: period,
            periodEndDay: end,
            holidayType: holiday,
            nextRunDay: next,
            userLocation: location
        )
    }

    private func stopRows(_ model: CommuterScreenModel) -> [CommuterStopRow] {
        model.rows.compactMap {
            if case let .stop(row) = $0 { row } else { nil }
        }
    }

    private func stopIndex(_ model: CommuterScreenModel, _ index: Int) -> CommuterStopRow? {
        stopRows(model).first { $0.index == index }
    }

    // MARK: Design routes (CommuterDesignRoutes, same data as Android SAMPLE_ROUTES)

    func testStandardDesignScenario() {
        let model = CommuterBusLogic.makeModel(
            routes: routes,
            context: context(monday, 398, location: .init(latitude: 37.5162, longitude: 127.0998)),
            selection: .auto
        )
        XCTAssertEqual(model.selectedRouteName, "4")
        XCTAssertEqual(model.routes.map(\.name), ["4", "5", "D"])
        XCTAssertEqual(model.routes.map(\.direction), [.toCampus, .toCampus, .fromCampus])
        XCTAssertTrue(stopIndex(model, 3)?.isNear == true)
        XCTAssertEqual(stopRows(model).first?.index, 0)
        XCTAssertEqual(stopRows(model).filter(\.hasBus).map(\.index), [0])
        XCTAssertEqual(stopRows(model).first?.railBottom, .split)
        XCTAssertEqual(model.rows.count, routes[0].stops.count)
        XCTAssertEqual(model.hero?.kind, .near)
        XCTAssertEqual(model.hero?.phase, .running)
        XCTAssertEqual(model.hero?.stop.time, "06:46")
        XCTAssertFalse(model.isPartial)
    }

    func testNoLocationFoldsToCurrentRoute() {
        let model = CommuterBusLogic.makeModel(routes: routes, context: context(monday, 420), selection: .auto)
        XCTAssertEqual(model.selectedRouteName, "4")
        XCTAssertEqual(model.rows.first, .fold(hiddenCount: 7, passed: true))
        XCTAssertEqual(stopRows(model).first?.index, 7)
        XCTAssertEqual(stopRows(model).filter(\.hasBus).map(\.index), [8])
        XCTAssertEqual(model.hero?.kind, .next)
        XCTAssertTrue(stopRows(model).allSatisfy { !$0.isNear })
    }

    func testRouteFiveNearest() {
        let model = CommuterBusLogic.makeModel(
            routes: routes,
            context: context(monday, 439, location: .init(latitude: 37.3270, longitude: 127.1092)),
            selection: .auto
        )
        XCTAssertEqual(model.selectedRouteName, "5")
        XCTAssertTrue(stopIndex(model, 4)?.isNear == true)
        XCTAssertEqual(stopRows(model).filter(\.hasBus).map(\.index), [1])
        XCTAssertEqual(model.hero?.stop.name, routes[1].stops[4].name)
    }

    func testPartialFromRoute() {
        let model = CommuterBusLogic.makeModel(routes: routes, context: context(monday, 1045), selection: .auto)
        XCTAssertEqual(model.selectedRouteName, "D")
        XCTAssertEqual(model.hero?.phase, .beforeRun)
        XCTAssertEqual(model.hero?.kind, .first)
        XCTAssertEqual(model.hero?.direction, .fromCampus)
        XCTAssertTrue(model.isPartial)
        XCTAssertTrue(stopRows(model).allSatisfy { !$0.hasBus })
    }

    func testWeekendAndVacationNotice() {
        let weekend = CommuterBusLogic.makeModel(
            routes: routes,
            context: context(CommuterBusLogic.day(year: 2026, month: 11, day: 7), 620, next: monday),
            selection: .auto
        )
        XCTAssertFalse(weekend.running)
        XCTAssertNil(weekend.hero)
        XCTAssertEqual(weekend.offNotice, CommuterOffNotice(reason: .weekend, nextRunDay: monday))
        let vacation = CommuterBusLogic.makeModel(
            routes: routes,
            context: context(
                CommuterBusLogic.day(year: 2026, month: 12, day: 28), 420, period: "vacation_session",
                next: CommuterBusLogic.day(year: 2027, month: 3, day: 2)
            ),
            selection: .auto
        )
        XCTAssertEqual(vacation.offNotice?.reason, .vacationSession)
        XCTAssertNil(vacation.hero)
        XCTAssertEqual(vacation.subtitle, .weekdaysOnly)
    }

    func testVacationNoticeWaitsForTheResolvedNextSemesterDay() {
        let pending = CommuterBusLogic.makeModel(
            routes: routes,
            context: context(CommuterBusLogic.day(year: 2026, month: 12, day: 28), 420, period: "vacation"),
            selection: .auto
        )
        XCTAssertEqual(pending.offNotice, CommuterOffNotice(reason: .vacation, nextRunDay: nil))
        let weekend = CommuterBusLogic.makeModel(
            routes: routes,
            context: context(CommuterBusLogic.day(year: 2026, month: 11, day: 7), 620),
            selection: .auto
        )
        XCTAssertEqual(weekend.offNotice?.nextRunDay, monday)
    }

    func testSelectionReset() {
        let serviceContext = context(monday, 398)
        let picked = CommuterBusLogic.makeModel(
            routes: routes, context: serviceContext, selection: CommuterSelection(routeName: "D", expanded: false)
        )
        XCTAssertTrue(picked.showsResetToNearest)
        XCTAssertEqual(picked.selectedRouteName, "D")
        XCTAssertFalse(CommuterBusLogic.makeModel(routes: routes, context: serviceContext, selection: .auto).showsResetToNearest)
    }

    func testDateHelpersAndCoordinateSentinel() {
        XCTAssertEqual(
            CommuterBusLogic.periodBoundaryDay("2026-12-22T08:59:59.000+09:00"),
            CommuterBusLogic.day(year: 2026, month: 12, day: 21)
        )
        XCTAssertEqual(
            CommuterBusLogic.periodBoundaryDay("2026-09-01T09:00:00.000+09:00"),
            CommuterBusLogic.day(year: 2026, month: 9, day: 1)
        )
        XCTAssertEqual(CommuterBusLogic.minutes("07:33:00"), 453)
        XCTAssertFalse(CommuterStop(time: nil, name: "x", detail: "", latitude: 0, longitude: 127.1).hasCoordinate)
        XCTAssertTrue(CommuterStop(time: nil, name: "x", detail: "", latitude: 37.3, longitude: 0).hasCoordinate)
        XCTAssertEqual(routes[2].stops.count, 14)
        XCTAssertTrue(routes[2].stops.dropFirst().allSatisfy { !$0.hasCoordinate })
        XCTAssertEqual(routes.map(\.stops.count), [17, 13, 14])
    }

    func testClockUsesSeoulDayBoundary() throws {
        let sunday = CommuterBusLogic.day(year: 2026, month: 11, day: 8)
        let monday = CommuterBusLogic.day(year: 2026, month: 11, day: 9)
        XCTAssertEqual(CommuterBusLogic.clockAction(contextDate: sunday.addingTimeInterval(1439 * 60), now: monday), .reloadContext)
        XCTAssertEqual(
            CommuterBusLogic.clockAction(contextDate: sunday.addingTimeInterval(600 * 60), now: sunday.addingTimeInterval(605 * 60)),
            .tick(nowMinutes: 605)
        )
        let utcNow = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-08T15:00:00Z"))
        XCTAssertEqual(CommuterBusLogic.clockAction(contextDate: sunday, now: utcNow), .reloadContext)
    }

    func testWeekendContextReloadRestoresRunningService() {
        let sunday = CommuterBusLogic.makeModel(
            routes: routes,
            context: context(CommuterBusLogic.day(year: 2026, month: 11, day: 8), 600, holiday: "weekends"),
            selection: .auto
        )
        XCTAssertEqual(sunday.offNotice?.reason, .weekend)
        XCTAssertNil(sunday.hero)
        let weekday = CommuterBusLogic.makeModel(routes: routes, context: context(monday, 420), selection: .auto)
        XCTAssertNil(weekday.offNotice)
        XCTAssertEqual(weekday.hero?.phase, .running)
    }
}
