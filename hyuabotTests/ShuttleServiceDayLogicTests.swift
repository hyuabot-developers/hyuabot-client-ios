//
//  ShuttleServiceDayLogicTests.swift
//  hyuabotTests
//
@testable import hyuabot
import XCTest

final class ShuttleServiceDayLogicTests: XCTestCase {
    private struct Run: Equatable {
        let weekday: Bool
        let time: String
        let tag: String
    }

    func testDedupedTimetableKeepsOneRunPerDayTypeAndTime() {
        let runs = [
            Run(weekday: false, time: "09:00:00", tag: "DH"),
            Run(weekday: false, time: "08:00:00", tag: "DH"),
            Run(weekday: true, time: "08:00:00", tag: "DH"),
            Run(weekday: false, time: "09:00:00", tag: "DH"),
            Run(weekday: false, time: "08:00:00", tag: "C"),
            Run(weekday: false, time: "00:30:00", tag: "DH"),
            Run(weekday: false, time: "23:30:00", tag: "DH"),
        ]
        let unique = ShuttleDisplayLogic.dedupedTimetable(runs, isWeekday: \.weekday, time: \.time)
        XCTAssertEqual(unique, [
            Run(weekday: false, time: "08:00:00", tag: "DH"),
            Run(weekday: true, time: "08:00:00", tag: "DH"),
            Run(weekday: false, time: "09:00:00", tag: "DH"),
            Run(weekday: false, time: "23:30:00", tag: "DH"),
            Run(weekday: false, time: "00:30:00", tag: "DH"),
        ])
    }
}

extension ShuttleServiceDayLogicTests {
    func testRunsEndingAtTheBoardingStopAreNotBoardable() {
        XCTAssertFalse(ShuttleDisplayLogic.isBoardable(
            stopID: "shuttlecock_i",
            routeStops: ["dormitory_o", "shuttlecock_o", "station", "shuttlecock_i"]
        ))
        XCTAssertTrue(ShuttleDisplayLogic.isBoardable(
            stopID: "shuttlecock_i",
            routeStops: ["station", "shuttlecock_i", "dormitory_i"]
        ))
        XCTAssertTrue(ShuttleDisplayLogic.isBoardable(stopID: "station", routeStops: ["station"]))
        XCTAssertTrue(ShuttleDisplayLogic.isBoardable(stopID: "station", routeStops: []))
    }
}

extension ShuttleServiceDayLogicTests {
    private var calendar: Calendar { BusDisplayLogic.serviceCalendar }

    private func date(day: Int, hour: Int, minute: Int, second: Int = 0) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(
            year: 2026, month: 11, day: day, hour: hour, minute: minute, second: second
        )))
    }

    func testServiceDateRollsOverAtFourInSeoul() throws {
        XCTAssertEqual(ShuttleDisplayLogic.serviceDate(now: try date(day: 14, hour: 3, minute: 59)), try date(day: 13, hour: 0, minute: 0))
        XCTAssertEqual(ShuttleDisplayLogic.serviceDate(now: try date(day: 14, hour: 4, minute: 0)), try date(day: 14, hour: 0, minute: 0))
        XCTAssertEqual(ShuttleDisplayLogic.timetableQueryDateString(
            ShuttleDisplayLogic.serviceDate(now: try date(day: 14, hour: 1, minute: 0))
        ), "2026-11-13")
    }

    func testServiceSecondsPutsEarlyMorningAfterMidnight() {
        XCTAssertEqual(ShuttleDisplayLogic.serviceSeconds(time: "23:50:00"), 23 * 3600 + 50 * 60)
        XCTAssertEqual(ShuttleDisplayLogic.serviceSeconds(time: "00:10:30"), 24 * 3600 + 10 * 60 + 30)
        XCTAssertEqual(ShuttleDisplayLogic.serviceSeconds(time: "04:00"), 4 * 3600)
        XCTAssertNil(ShuttleDisplayLogic.serviceSeconds(time: "bad"))
    }

    func testDepartureAfterMidnightIsMinutesAwayLateAtNight() throws {
        let lateNight = try date(day: 13, hour: 23, minute: 50)
        let departure = try XCTUnwrap(ShuttleDisplayLogic.departureDate(time: "00:10:00", now: lateNight))
        XCTAssertEqual(departure, try date(day: 14, hour: 0, minute: 10))
        XCTAssertEqual(ShuttleDisplayLogic.minutesUntil(departure, now: lateNight), 20)
        let afterMidnight = try date(day: 14, hour: 0, minute: 5)
        XCTAssertEqual(ShuttleDisplayLogic.departureDate(time: "00:10:00", now: afterMidnight), try date(day: 14, hour: 0, minute: 10))
        XCTAssertEqual(ShuttleDisplayLogic.departureDate(time: "23:30:00", now: afterMidnight), try date(day: 13, hour: 23, minute: 30))
        XCTAssertEqual(ShuttleDisplayLogic.rowTimes(departure: departure, now: lateNight, showsRemainingTime: false).trailing, "00:10")
    }

    func testUpcomingKeepsRunsAfterMidnightAndSortsByServiceTime() throws {
        let times = ["00:20:00", "23:40:00", "23:55:00", "08:00:00", "00:05:00"]
        let lateNight = try date(day: 13, hour: 23, minute: 50)
        XCTAssertEqual(ShuttleDisplayLogic.upcoming(times, now: lateNight) { $0 }, ["23:55:00", "00:05:00", "00:20:00"])
        let afterMidnight = try date(day: 14, hour: 0, minute: 5, second: 30)
        XCTAssertEqual(ShuttleDisplayLogic.upcoming(times, now: afterMidnight) { $0 }, ["00:20:00"])
        XCTAssertEqual(
            ShuttleDisplayLogic.upcoming(times, now: afterMidnight, includesCurrentMinute: true) { $0 },
            ["00:05:00", "00:20:00"]
        )
    }

    func testServiceSpanShowsPostMidnightRunLast() throws {
        let span = try XCTUnwrap(ShuttleDisplayLogic.serviceSpan(times: ["00:30:00", "07:50:00", "22:10:00"]))
        XCTAssertEqual(span.first, "07:50")
        XCTAssertEqual(span.last, "00:30")
        XCTAssertNil(ShuttleDisplayLogic.serviceSpan(times: []))
    }

    func testUpcomingDateRollsOverToTomorrow() throws {
        let lateNight = try date(day: 13, hour: 23, minute: 55)
        XCTAssertEqual(ShuttleDisplayLogic.upcomingDate(time: "00:05:00", now: lateNight), try date(day: 14, hour: 0, minute: 5))
        XCTAssertEqual(ShuttleDisplayLogic.upcomingDate(time: "23:58:00", now: lateNight), try date(day: 13, hour: 23, minute: 58))
    }

    func testHaltHolidayMeansNoService() {
        XCTAssertTrue(ShuttleDisplayLogic.isHalted(holidayType: "halt"))
        XCTAssertFalse(ShuttleDisplayLogic.isHalted(holidayType: "weekend"))
        XCTAssertFalse(ShuttleDisplayLogic.isHalted(holidayType: nil))
    }
}
