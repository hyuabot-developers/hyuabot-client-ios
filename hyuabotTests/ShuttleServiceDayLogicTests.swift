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
