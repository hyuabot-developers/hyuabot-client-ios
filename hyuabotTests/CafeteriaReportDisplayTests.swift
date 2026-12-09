//
//  CafeteriaReportDisplayTests.swift
//  hyuabotTests
//

import Api
@testable import hyuabot
import XCTest

final class CafeteriaReportDisplayTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    private func at(hour: Int, minute: Int = 0) -> Foundation.Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: hour, minute: minute)) ?? .distantPast
    }

    private let lunch = CafeteriaMenuSource(type: "중식", food: "돈카츠동 Pork Cutlet Bowl, 쌀밥", price: "4,500")
    private var sources: [CafeteriaSource] {
        [CafeteriaSource(seq: 13, runningTimes: [nil, "11:30~13:20", nil], menus: [lunch])]
    }

    private var target: CafeteriaMenuReportTarget {
        CafeteriaMenuReportTarget(cafeteriaID: 13, type: "중식", food: lunch.food)
    }

    private func cards(
        at now: Foundation.Date,
        reports: [CafeteriaMenuReportTarget: CafeteriaMenuReportSnapshot] = [:],
        accepts: Bool = true,
        showsStatus: Bool = true
    ) -> [CafeteriaCardModel] {
        CafeteriaDisplayLogic.cards(
            from: sources, meal: .lunch, showsStatus: showsStatus, now: now, calendar: calendar,
            korean: true, reports: reports, acceptsReports: accepts
        )
    }

    func testRowsCarryRawTargetAndMatchReportsByIt() {
        let snapshot = CafeteriaMenuReportSnapshot(soldOut: .none, changed: .none, mine: [.soldOut])
        let row = cards(at: at(hour: 12), reports: [target: snapshot])[0].rows[0]
        // The row shows the localized main dish, but identity stays the verbatim server text.
        XCTAssertEqual(row.main, "돈카츠동")
        XCTAssertEqual(row.target, target)
        XCTAssertEqual(row.report, snapshot)
    }

    func testReportingIsOfferedOnlyWhileTodaysMealIsOpen() {
        XCTAssertTrue(cards(at: at(hour: 12))[0].rows[0].canReport)
        XCTAssertTrue(cards(at: at(hour: 13, minute: 10))[0].rows[0].canReport, "closing soon still accepts reports")
        XCTAssertFalse(cards(at: at(hour: 10))[0].rows[0].canReport, "before opening")
        XCTAssertFalse(cards(at: at(hour: 14))[0].rows[0].canReport, "after closing")
        XCTAssertFalse(cards(at: at(hour: 12), accepts: false)[0].rows[0].canReport, "another day")
        XCTAssertFalse(cards(at: at(hour: 12), showsStatus: false)[0].rows[0].canReport)
    }

    func testOnlyPublicSoldOutReportsStrikeTheMenuThrough() {
        XCTAssertFalse(CafeteriaDisplayLogic.isSoldOut(nil))
        let ownOnly = CafeteriaMenuReportSnapshot(soldOut: .none, changed: .none, mine: [.soldOut])
        XCTAssertFalse(CafeteriaDisplayLogic.isSoldOut(ownOnly), "one unverified report must not cross a menu out")
        let changedOnly = CafeteriaMenuReportSnapshot(
            soldOut: .none, changed: CafeteriaReportKindState(visible: true, confirmed: true, count: 1), mine: []
        )
        XCTAssertFalse(CafeteriaDisplayLogic.isSoldOut(changedOnly))
        let reported = CafeteriaMenuReportSnapshot(
            soldOut: CafeteriaReportKindState(visible: true, confirmed: false, count: 2), changed: .none, mine: []
        )
        XCTAssertTrue(CafeteriaDisplayLogic.isSoldOut(reported))
    }

    func testBadgesShowPublicConfirmedAndOwnPendingReports() {
        XCTAssertEqual(CafeteriaDisplayLogic.reportBadges(nil), [])
        let hidden = CafeteriaMenuReportSnapshot(
            soldOut: CafeteriaReportKindState(visible: false, confirmed: false, count: nil), changed: .none, mine: []
        )
        XCTAssertEqual(CafeteriaDisplayLogic.reportBadges(hidden), [])

        let mixed = CafeteriaMenuReportSnapshot(
            soldOut: CafeteriaReportKindState(visible: true, confirmed: false, count: 3),
            changed: .none,
            mine: [.changed]
        )
        let badges = CafeteriaDisplayLogic.reportBadges(mixed)
        XCTAssertEqual(badges.map(\.kind), [.soldOut, .changed])
        XCTAssertEqual(badges.map(\.style), [.reported, .pending])
        XCTAssertTrue(badges[0].text.contains("3"))

        let confirmed = CafeteriaMenuReportSnapshot(
            soldOut: .none,
            changed: CafeteriaReportKindState(visible: true, confirmed: true, count: 1),
            mine: [.changed]
        )
        // A public state wins over the reporter's own pending line.
        XCTAssertEqual(CafeteriaDisplayLogic.reportBadges(confirmed).map(\.style), [.confirmed])
    }

    func testMutationResultMapsServerErrors() {
        let snapshot = CafeteriaMenuReportSnapshot(soldOut: .none, changed: .none, mine: [.soldOut])
        XCTAssertEqual(CafeteriaReportService.result(report: snapshot, error: nil), .success(snapshot))
        XCTAssertEqual(CafeteriaReportService.result(report: nil, error: .menuNotFound), .failure(.menuNotFound))
        XCTAssertEqual(CafeteriaReportService.result(report: nil, error: .rateLimited), .failure(.rateLimited))
        XCTAssertEqual(CafeteriaReportService.result(report: nil, error: .invalidInput), .failure(.failed))
        XCTAssertEqual(CafeteriaReportService.result(report: nil, error: nil), .failure(.failed))
    }

    func testReportKindRawValuesMatchTheGraphQLEnum() {
        XCTAssertEqual(CafeteriaReportKind.allCases.map(\.rawValue), ["SOLD_OUT", "CHANGED"])
    }
}
