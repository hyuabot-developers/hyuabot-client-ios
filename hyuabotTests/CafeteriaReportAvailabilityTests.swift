//
//  CafeteriaReportAvailabilityTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

final class CafeteriaReportAvailabilityTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    private func at(hour: Int, minute: Int = 0) -> Foundation.Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: hour, minute: minute)) ?? .distantPast
    }

    private let lunch = CafeteriaMenuSource(type: "중식", food: "돈카츠동, 쌀밥", price: "4,500")
    private let dinner = CafeteriaMenuSource(type: "석식", food: "제육볶음, 쌀밥", price: "5,000")
    private let lateDinner = CafeteriaMenuSource(type: "석식", food: "김치찌개, 쌀밥", price: "5,500")

    private var sources: [CafeteriaSource] {
        [
            CafeteriaSource(seq: 15, runningTimes: [nil, "11:30~13:30", "17:00~19:00"], menus: [lunch, dinner]),
            CafeteriaSource(seq: 13, runningTimes: [nil, "11:30~13:20", "17:10~18:40"], menus: [lateDinner]),
        ]
    }

    private func availability(
        at now: Foundation.Date,
        isToday: Bool = true,
        isLoaded: Bool = true,
        sources: [CafeteriaSource]? = nil,
        reports: [CafeteriaMenuReportTarget: CafeteriaMenuReportSnapshot] = [:]
    ) -> CafeteriaReportAvailability {
        CafeteriaDisplayLogic.reportAvailability(
            sources: sources ?? self.sources, isToday: isToday, isLoaded: isLoaded, now: now,
            calendar: calendar, korean: true, reports: reports
        )
    }

    func testListsEveryServingMealWhateverTabIsSelected() {
        // Dinner has opened at only one cafeteria; the selected tab plays no part.
        let groups = availability(at: at(hour: 17, minute: 5)).groups
        XCTAssertEqual(groups.map(\.cafeteriaID), [15])
        XCTAssertEqual(groups.map(\.meal), [.dinner])
        XCTAssertEqual(groups[0].rows.map(\.target?.food), [dinner.food])

        let both = availability(at: at(hour: 18)).groups
        XCTAssertEqual(both.map(\.cafeteriaID), [13, 15], "cafeterias in their card order")
        XCTAssertTrue(both.allSatisfy { $0.rows.allSatisfy(\.canReport) })

        XCTAssertEqual(availability(at: at(hour: 12)).groups.map(\.meal), [.lunch])
    }

    func testRowsCarryTodaysReports() {
        let target = CafeteriaMenuReportTarget(cafeteriaID: 15, type: "석식", food: dinner.food)
        let snapshot = CafeteriaMenuReportSnapshot(soldOut: .none, changed: .none, mine: [.soldOut])
        let row = availability(at: at(hour: 18), reports: [target: snapshot]).groups.first { $0.cafeteriaID == 15 }?.rows[0]
        XCTAssertEqual(row?.report, snapshot)
    }

    func testUnavailableReasons() {
        XCTAssertEqual(availability(at: at(hour: 15)), .noOpenMeal)
        XCTAssertEqual(availability(at: at(hour: 18), isToday: false), .notToday)
        XCTAssertEqual(availability(at: at(hour: 18), isLoaded: false), .notLoaded)
        XCTAssertEqual(availability(at: at(hour: 18), sources: []), .noOpenMeal)
        XCTAssertNil(availability(at: at(hour: 18)).tooltip)
        for reason in [CafeteriaReportAvailability.noOpenMeal, .notToday, .notLoaded] {
            XCTAssertFalse(reason.tooltip?.isEmpty ?? true)
            XCTAssertEqual(reason.groups, [])
        }
    }

    func testMenuTypeNamingTwoMealsIsListedOnce() {
        let shared = CafeteriaMenuSource(type: "중식/석식", food: "비빔밥", price: "4,000")
        let source = CafeteriaSource(seq: 11, runningTimes: [nil, "11:00~19:00", "11:00~19:00"], menus: [shared])
        let groups = availability(at: at(hour: 12), sources: [source]).groups
        XCTAssertEqual(groups.flatMap(\.rows).count, 1)
    }
}
