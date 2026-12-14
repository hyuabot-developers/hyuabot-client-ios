//
//  BusDisplayLogicTests.swift
//  hyuabotTests
//
@_spi(Unsafe)
import Api
@_spi(Unsafe)
import ApolloAPI
import XCTest
@testable import hyuabot

final class BusDisplayLogicTests: XCTestCase {
    func testBusLogMergingUsesClusterStartAndSortsAcrossReferenceDates() throws {
        let base = try date(7, 10, 0)
        let times = [
            base.addingTimeInterval(29 * 60),
            base.addingTimeInterval(14 * 60),
            base,
            base.addingTimeInterval(15 * 60)
        ]

        XCTAssertEqual(
            BusLogMerging.merged(times, time: { $0 }),
            [base, base.addingTimeInterval(15 * 60)]
        )
    }

    func testRealtimeTabLogsRespectPastTimesLiveWindowAndDispatchInterval() throws {
        let now = try date(7, 10, 0)
        let lastLive = now.addingTimeInterval(60 * 60)
        let candidates = [
            now.addingTimeInterval(-60),
            lastLive.addingTimeInterval(14 * 60),
            lastLive.addingTimeInterval(15 * 60),
            lastLive.addingTimeInterval(34 * 60),
            lastLive.addingTimeInterval(35 * 60)
        ]

        XCTAssertEqual(
            BusLogMerging.realtimeTabLogs(
                candidates: candidates, serviceDate: { $0 }, dispatchMinutes: 20,
                lastLiveArrival: lastLive, now: now
            ),
            [lastLive.addingTimeInterval(34 * 60)]
        )
    }

    func testUpcomingTransferLogsFilterBeforeMergingAndApplyDefaultLimit() throws {
        let now = try date(7, 10, 0)
        let lastRealtime = now.addingTimeInterval(30 * 60)
        let logs = [
            now.addingTimeInterval(-60),
            now.addingTimeInterval(5 * 60),
            lastRealtime.addingTimeInterval(14 * 60),
            lastRealtime.addingTimeInterval(15 * 60),
            lastRealtime.addingTimeInterval(29 * 60),
            lastRealtime.addingTimeInterval(30 * 60)
        ]

        XCTAssertEqual(
            BusLogMerging.upcomingTransferLogs(
                logTimes: logs, now: now, earliestArrival: nil,
                lastRealtimeArrival: lastRealtime
            ),
            [lastRealtime.addingTimeInterval(15 * 60), lastRealtime.addingTimeInterval(30 * 60)]
        )
    }

    func testMergedTimetableShowsRouteBadgeOnEveryRowAndChipsOnlyAtUnionEndpoints() throws {
        let entries = BusDisplayLogic.entries(items: [
            try item("A", "weekdays", 5, 0), try item("A", "weekdays", 8, 0),
            try item("B", "weekdays", 6, 0), try item("B", "weekdays", 23, 30)
        ], day: .weekdays, routeFilter: nil)
        XCTAssertEqual(entries.map(\.isFirst), [true, false, false, false])
        XCTAssertEqual(entries.map(\.isLast), [false, false, false, true])
        let folded = BusDisplayLogic.layout(entries: entries, isToday: true, nowMinutes: 480, expanded: false)
        XCTAssertGreaterThan(folded.hiddenPastCount, 0)
    }

    func testDepartureLogFoldingKeepsRecentPastAndHighlightsNextInEachColumn() {
        let columns = [["05:00:00", "13:59:00", "14:00:00", "14:59:00", "15:00:00", "15:30:00"],
                       ["05:30:00", "14:30:00", "15:10:00"], []]
        let layout = BusDisplayLogic.departureLogs(columns: columns, nowMinutes: 900, expanded: false)
        XCTAssertEqual(layout.hiddenPastCount, 3)
        XCTAssertEqual(layout.columns[0].map(\.time), ["14:00", "14:59", "15:00", "15:30"])
        XCTAssertEqual(layout.columns[0].filter(\.isNext).map(\.time), ["15:00"])
        XCTAssertEqual(layout.columns[1].filter(\.isNext).map(\.time), ["15:10"])
        XCTAssertTrue(layout.columns[0][0].isPast)
        XCTAssertFalse(layout.columns[0][2].isPast)
        XCTAssertTrue(layout.columns[2].isEmpty)
        let expanded = BusDisplayLogic.departureLogs(columns: columns, nowMinutes: 900, expanded: true)
        XCTAssertEqual(expanded.hiddenPastCount, 0)
        XCTAssertEqual(expanded.columns[0].count, 6)
    }

    func testDepartureLogsFollowServiceDayAcrossMidnightAndIgnoreInvalidTimes() {
        let layout = BusDisplayLogic.departureLogs(
            columns: [["00:30:00", "23:50:00", "invalid", "25:00:00"]], nowMinutes: 1440, expanded: true
        )
        XCTAssertEqual(layout.columns[0].map(\.time), ["23:50", "00:30", "01:00"])
        XCTAssertEqual(layout.columns[0].filter(\.isNext).map(\.time), ["00:30"])
        XCTAssertEqual(BusDisplayLogic.clockText("5:03:00"), "05:03")
        XCTAssertEqual(BusDisplayLogic.clockText("12:90:00"), "—")
        XCTAssertEqual(BusDisplayLogic.clockText(""), "—")
    }

    func testIdenticalSeoulArrivalsAreDeduplicated() {
        let arrival = arrivalItem("3100N", time: "23:59:00")
        let items = BusArrivalDeduplication.uniqueItems([arrival, arrival])
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.route, "3100N")
    }

    func testArrivalDeduplicationPrefersRealtimeAndPreservesOrderAndOtherDepartures() {
        let realtime = arrivalItem("3100N", time: "00:59:30", isRealtime: true)
        var log = realtime
        log.scheduledTime = "00:59:00"
        let otherRoute = arrivalItem("3100", time: "00:59:00")
        let later = arrivalItem("3100N", time: "01:29:00")
        let scheduled = arrivalItem("3100N", time: "00:59:00")
        let items = BusArrivalDeduplication.uniqueItems([log, otherRoute, scheduled, realtime, later, log])
        XCTAssertEqual(items.map(\.route), ["3100N", "3100", "3100N"])
        XCTAssertNil(items.first?.scheduledTime)
        XCTAssertEqual(items.first?.item.isRealtime, true)
        XCTAssertEqual(items.last?.item.arrivalTime, "01:29:00")
        XCTAssertNil(BusArrivalDeduplication.uniqueItems([realtime, log]).first?.scheduledTime)
    }

    func testArrivalDeduplicationMatchesEstimatedMinuteAndKeepsUnknownTimes() throws {
        let now = try XCTUnwrap("23:59:20".toLocalTimeOrNil())
        let estimated = arrivalItem("3100N", time: nil, isRealtime: true, minutes: 60)
        var log = estimated
        log.scheduledTime = "00:59:00"
        let unknown = arrivalItem("3100N", time: nil)
        let items = BusArrivalDeduplication.uniqueItems([log, estimated, unknown, unknown], now: now)
        XCTAssertEqual(items.count, 3)
        XCTAssertNil(items.first?.scheduledTime)
        XCTAssertEqual(items.first?.item.minutes, 60)
    }

    private func arrivalItem(_ route: String, time: String?, isRealtime: Bool = false, minutes: Int? = nil) -> BusArrivalItem {
        typealias Arrival = BusRealtimePageQuery.Data.Bus.Arrival
        let arrival = Arrival(_dataDict: DataDict(data: [
            "__typename": "BusArrival",
            "isRealtime": isRealtime,
            "arrivalTime": time as String?,
            "minutes": minutes as Int?
        ], fulfilledFragments: [ObjectIdentifier(Arrival.self)]))
        return BusArrivalItem(route: route, item: arrival)
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int) throws -> Foundation.Date {
        let components = DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)
        return try XCTUnwrap(BusDisplayLogic.serviceCalendar.date(from: components))
    }

    private func item(_ route: String = "A", _ day: String, _ hour: Int, _ minute: Int) throws -> BusTimetableItem {
        BusTimetableItem(route: route, weekdays: day, time: try date(7, hour, minute))
    }

    func testRouteColorsAndArrivalRows() {
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "1"), SettingsStyle.Android.busBadgeGreen)
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "3100"), SettingsStyle.Android.busBadgeRed)
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "3100N"), SettingsStyle.Android.busBadgeRed)
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "3101"), SettingsStyle.Android.busBadgeRed)
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "3102"), SettingsStyle.Android.busBadgeRed)
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "7070"), SettingsStyle.Android.busBadgeRed)
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "9090"), SettingsStyle.Android.busBadgeRed)
        XCTAssertEqual(SettingsStyle.Android.busBadgeFill(routeName: "4-1"), SettingsStyle.Android.busBadgeGreen)
        let scheduledInput = BusArrivalRowInput(
            route: "A", isRealtime: false, stops: nil, seats: nil, realtimeMinutes: nil,
            scheduledMinutes: -2, isLowFloor: true, destinationArrival: "08:30"
        )
        let scheduled = BusDisplayLogic.arrivalRow(scheduledInput)
        XCTAssertEqual(scheduled?.primary, .waitingAtOrigin)
        XCTAssertEqual(scheduled?.remaining, .minutes(0))
        XCTAssertEqual(scheduled?.seats, .unknown)
        XCTAssertEqual(
            BusDisplayLogic.arrivalRow(BusArrivalRowInput(
                route: "3102", isRealtime: true, stops: 2, seats: 5, realtimeMinutes: 7,
                scheduledMinutes: 5, isLowFloor: false, destinationArrival: nil
            )),
            BusArrivalRowModel(route: "3102", isRealtime: false, primary: .waitingAtOrigin,
                               remaining: .minutes(5), seats: .unknown, isLowFloor: false,
                               destinationArrival: nil, minutes: 5)
        )
        let soonStops = BusDisplayLogic.arrivalRow(BusArrivalRowInput(
            route: "A", isRealtime: true, stops: 1, seats: -1, realtimeMinutes: 9,
            scheduledMinutes: nil, isLowFloor: false, destinationArrival: nil
        ))
        XCTAssertEqual(soonStops?.remaining, .soon)
        XCTAssertEqual(soonStops?.seats, .unknown)
        let soonMinutes = BusDisplayLogic.arrivalRow(BusArrivalRowInput(
            route: "A", isRealtime: true, stops: 3, seats: 0, realtimeMinutes: 1,
            scheduledMinutes: nil, isLowFloor: false, destinationArrival: nil
        ))
        XCTAssertEqual(soonMinutes?.remaining, .soon)
        XCTAssertEqual(soonMinutes?.seats, .full)
        let minutes = BusDisplayLogic.arrivalRow(BusArrivalRowInput(
            route: "A", isRealtime: true, stops: 3, seats: 3, realtimeMinutes: 7,
            scheduledMinutes: nil, isLowFloor: false, destinationArrival: nil
        ))
        XCTAssertEqual(minutes?.remaining, .minutes(7))
        XCTAssertEqual(minutes?.seats, .available(3))
        let incomplete = BusArrivalRowInput(
            route: "A", isRealtime: true, stops: nil, seats: 3, realtimeMinutes: 7,
            scheduledMinutes: nil, isLowFloor: false, destinationArrival: nil
        )
        XCTAssertNil(BusDisplayLogic.arrivalRow(incomplete))
    }

    func testDestinationETAAndMinutesOnly() throws {
        let destination = BusRealtimeSections.destinationName(for: 216_000_138)
        let row = try XCTUnwrap(BusDisplayLogic.arrivalRow(BusArrivalRowInput(
            route: "10-1", isRealtime: true, stops: 12, seats: -1, realtimeMinutes: 69,
            scheduledMinutes: nil, isLowFloor: false, destinationArrival: "10:37",
            destinationName: destination
        )))
        XCTAssertEqual(row.destinationName, destination)
        XCTAssertEqual(BusDisplayLogic.destinationETA(row), String(
            format: String(localized: "bus.realtime.eta.%@.%@"), destination, "10:37"
        ))
        for minutes in [0, 59, 60, 69, 120, 1499] {
            XCTAssertEqual(BusDisplayLogic.remainingText(.minutes(minutes)), String(
                format: String(localized: "bus.realtime.minutes.%lld"), minutes
            ))
        }
        var missingDestination = row
        missingDestination.destinationName = nil
        XCTAssertNil(BusDisplayLogic.destinationETA(missingDestination))
        XCTAssertEqual(BusRealtimeSections.destinationName(for: 216_000_378), String(localized: "home.bus.stop.convention.short"))
        XCTAssertEqual(BusRealtimeSections.destinationName(for: 216_000_048), String(localized: "bus.stop.main_gate"))
        XCTAssertEqual(BusRealtimeSections.destinationName(for: 202_000_208), String(localized: "bus.stop.suwon_station"))
        XCTAssertEqual(BusRealtimeSections.destinationName(for: 216_000_141), String(localized: "bus.stop.entrance"))
        XCTAssertEqual(BusRealtimeSections.destinationName(for: 216_000_117), String(localized: "bus.stop.ansan_park_prugio"))
        XCTAssertEqual(BusRealtimeSections.destinationName(for: 213_000_487), String(localized: "home.destination.gwangmyeong"))
    }

    func testTimetableDayTabsTodayAndServiceBoundary() throws {
        XCTAssertEqual(BusDisplayLogic.dayTabs(items: []), [.weekdays, .saturday, .sunday])
        let merged = try [item("A", "weekdays", 8, 0), item("A", "saturday", 8, 0), item("A", "sunday", 8, 0)]
        XCTAssertEqual(BusDisplayLogic.dayTabs(items: merged), [.weekdays, .weekends])
        var split = merged
        split[2] = try item("A", "sunday", 9, 0)
        XCTAssertEqual(BusDisplayLogic.dayTabs(items: split), [.weekdays, .saturday, .sunday])
        let splitTabs: [BusTimetableDay] = [.weekdays, .saturday, .sunday]
        let mergedTabs: [BusTimetableDay] = [.weekdays, .weekends]
        XCTAssertEqual(BusDisplayLogic.today(date: try date(7, 3, 59), tabs: splitTabs), .weekdays)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(7, 3, 59), tabs: mergedTabs), .weekdays)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(7, 4, 0), tabs: splitTabs), .saturday)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(7, 4, 0), tabs: mergedTabs), .weekends)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(8, 1, 0), tabs: splitTabs), .saturday)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(8, 1, 0), tabs: mergedTabs), .weekends)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(8, 4, 0), tabs: splitTabs), .sunday)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(8, 4, 0), tabs: mergedTabs), .weekends)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(9, 1, 0), tabs: splitTabs), .sunday)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(9, 1, 0), tabs: mergedTabs), .weekends)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(9, 4, 0), tabs: splitTabs), .weekdays)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(9, 4, 0), tabs: mergedTabs), .weekdays)
    }

    func testMergedBoundariesAndFilteredRouteBadges() throws {
        let items = try [
            item("A", "saturday", 5, 0), item("A", "saturday", 22, 0),
            item("B", "saturday", 6, 0), item("B", "saturday", 23, 30),
            item("A", "sunday", 4, 0)
        ]
        let merged = BusDisplayLogic.entries(items: items, day: .saturday, routeFilter: nil)
        XCTAssertEqual(merged.map(\.isFirst), [true, false, false, false])
        XCTAssertEqual(merged.map(\.isLast), [false, false, false, true])
        let filtered = BusDisplayLogic.entries(items: items, day: .saturday, routeFilter: "A")
        XCTAssertEqual(filtered.map(\.isFirst), [true, false])
        XCTAssertEqual(filtered.map(\.isLast), [false, true])
        let single = BusDisplayLogic.entries(items: items, day: .sunday, routeFilter: nil)
        XCTAssertTrue(try XCTUnwrap(single.first).isFirst)
        XCTAssertTrue(try XCTUnwrap(single.first).isLast)
        XCTAssertTrue(BusDisplayLogic.entries(items: items, day: .weekdays, routeFilter: nil).isEmpty)
    }

    func testEntriesAndLayout() throws {
        let items = try [
            item("A", "saturday", 22, 0), item("A", "saturday", 22, 30),
            item("B", "saturday", 22, 30), item("A", "saturday", 23, 0),
            item("A", "sunday", 6, 0)
        ]
        let entries = BusDisplayLogic.entries(items: items, day: .saturday, routeFilter: nil)
        XCTAssertEqual(entries.map(\.minutes), [1320, 1350, 1350, 1380])
        XCTAssertEqual(entries[0].timeText, "22:00")
        XCTAssertTrue(entries[0].isFirst)
        XCTAssertTrue(entries[3].isLast)
        XCTAssertEqual(BusDisplayLogic.entries(items: items, day: .saturday, routeFilter: "B").map(\.route), ["B"])
        let ordinary = BusDisplayLogic.layout(entries: entries, isToday: false, nowMinutes: 1330, expanded: false)
        XCTAssertEqual(ordinary.hiddenPastCount, 0)
        XCTAssertEqual(ordinary.groups.flatMap(\.rows).count, 4)
        XCTAssertTrue(ordinary.groups.flatMap(\.rows).allSatisfy { $0.state == .upcoming })
        let compact = BusDisplayLogic.layout(entries: entries, isToday: true, nowMinutes: 1330, expanded: false)
        XCTAssertEqual(compact.hiddenPastCount, 0)
        XCTAssertEqual(compact.groups.flatMap(\.rows).first?.state, .past)
        XCTAssertEqual(compact.groups.flatMap(\.rows)[1].state, .next(minutesUntil: 20))
        let expanded = BusDisplayLogic.layout(entries: entries, isToday: true, nowMinutes: 1330, expanded: true)
        XCTAssertEqual(expanded.hiddenPastCount, 0)
        XCTAssertEqual(expanded.groups.flatMap(\.rows).count, 4)
        let allPast = BusDisplayLogic.layout(entries: entries, isToday: true, nowMinutes: 1420, expanded: false)
        XCTAssertEqual(allPast.hiddenPastCount, 3)
        XCTAssertEqual(allPast.groups.flatMap(\.rows).count, 1)
    }
}

extension BusDisplayLogicTests {
    func testEntriesDropRunsAfterMidnight() throws {
        let items = try [
            item("A", "saturday", 23, 50), item("A", "saturday", 0, 0),
            item("A", "saturday", 1, 30), item("A", "saturday", 3, 59),
            item("A", "saturday", 4, 0)
        ]
        let entries = BusDisplayLogic.entries(items: items, day: .saturday, routeFilter: nil)
        // 00:00-03:59 count as 24:00-27:59 of the service day and are left off; 04:00 starts the day.
        XCTAssertEqual(entries.map(\.minutes), [240, 1430])
        XCTAssertTrue(entries[0].isFirst)
        XCTAssertTrue(entries[1].isLast)
        let afterMidnight = try date(8, 1, 0)
        XCTAssertEqual(BusDisplayLogic.today(date: afterMidnight, tabs: BusDisplayLogic.dayTabs(items: items)), .saturday)
        let tail = BusDisplayLogic.layout(
            entries: entries, isToday: true,
            nowMinutes: BusDisplayLogic.serviceMinutes(of: afterMidnight), expanded: false
        )
        XCTAssertEqual(tail.groups.flatMap(\.rows).map(\.state), [.past])
    }

    func testTimetableTodayOpensSundayTabOnPublicHolidays() throws {
        let splitTabs: [BusTimetableDay] = [.weekdays, .saturday, .sunday]
        let mergedTabs: [BusTimetableDay] = [.weekdays, .weekends]
        let holidays: Set<String> = ["2026-11-11"]
        // Wednesday 2026-11-11 is a holiday, so its service day uses the Sunday timetable.
        XCTAssertEqual(BusDisplayLogic.today(date: try date(11, 9, 0), tabs: splitTabs, holidays: holidays), .sunday)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(11, 9, 0), tabs: mergedTabs, holidays: holidays), .weekends)
        // 01:00 the next day still belongs to the holiday service day.
        XCTAssertEqual(BusDisplayLogic.today(date: try date(12, 1, 0), tabs: splitTabs, holidays: holidays), .sunday)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(12, 4, 0), tabs: splitTabs, holidays: holidays), .weekdays)
        // 01:00 on the holiday still belongs to the previous weekday.
        XCTAssertEqual(BusDisplayLogic.today(date: try date(11, 1, 0), tabs: splitTabs, holidays: holidays), .weekdays)
        XCTAssertEqual(BusDisplayLogic.today(date: try date(11, 9, 0), tabs: splitTabs), .weekdays)
    }
}

extension BusDisplayLogicTests {
    private func heroRow(_ route: String, _ minutes: Int, soon: Bool = false) -> BusArrivalRowModel {
        BusArrivalRowModel(route: route, isRealtime: true, primary: .stopsBefore(soon ? 1 : 5),
                           remaining: soon ? .soon : .minutes(minutes), seats: .unknown, isLowFloor: false,
                           destinationArrival: nil, minutes: minutes)
    }

    /// Android BusDisplayLogic.heroEntries: one card gives its next two buses; several cards give each card's
    /// earliest bus, earliest first, at most two. Soon rows sort by their raw minutes.
    func testHeroEntriesFollowAndroid() {
        let single = BusDisplayLogic.heroEntries(cards: [(stopID: 1, rows: [heroRow("10-1", 9), heroRow("10-1", 3), heroRow("10-1", 20)])])
        XCTAssertEqual(single.map(\.row.minutes), [3, 9])
        XCTAssertEqual(single.map(\.stopID), [1, 1])

        let several = BusDisplayLogic.heroEntries(cards: [
            (stopID: 1, rows: [heroRow("3102", 12), heroRow("3102", 30)]),
            (stopID: 2, rows: []),
            (stopID: 3, rows: [heroRow("3101", 1, soon: true)]),
            (stopID: 4, rows: [heroRow("3100", 7)])
        ])
        XCTAssertEqual(several.map(\.stopID), [3, 4])
        XCTAssertEqual(several.first?.row.remaining, .soon)
        XCTAssertTrue(BusDisplayLogic.heroEntries(cards: [(stopID: 1, rows: []), (stopID: 2, rows: [])]).isEmpty)
    }

    func testArrivalRowKeepsRawMinutesForSoonRows() {
        let row = BusDisplayLogic.arrivalRow(BusArrivalRowInput(
            route: "62", isRealtime: true, stops: 1, seats: -1, realtimeMinutes: 3, scheduledMinutes: nil,
            isLowFloor: false, destinationArrival: nil
        ))
        XCTAssertEqual(row?.remaining, .soon)
        XCTAssertEqual(row?.minutes, 3)
    }

    func testCardDirectionUsesDestinationOrDefault() {
        let withDestination = BusRealtimeSectionSpec(stopID: 216_000_379, routes: [1], routeNames: ["10-1"], stopName: "",
                                                     destinationStopID: 216_000_138)
        XCTAssertEqual(BusRealtimeSections.directionName(for: withDestination),
                       String(localized: "bus.realtime.destination.sangnoksu"))
        let noDestination = BusRealtimeSectionSpec(stopID: 216_000_152, routes: [1], routeNames: ["62"], stopName: "")
        XCTAssertEqual(BusRealtimeSections.directionName(for: noDestination), String(localized: "bus.c.direction_jungang"))
        XCTAssertEqual(BusRealtimeSections.shortName(for: 216_000_379), String(localized: "home.bus.stop.convention.short"))
    }
}

extension BusDisplayLogicTests {
    func testRouteTypeLabelMapsKnownCodesAndFallsBackToServerName() {
        let cases: [(String, String)] = [
            ("11", "bus.c.route_type_express_seat"), ("12", "bus.c.route_type_seat"),
            ("13", "bus.c.route_type_general"), ("14", "bus.c.route_type_metro_express"),
            ("15", "bus.c.route_type_ttabok"), ("16", "bus.c.route_type_gyeonggi_circular"),
            ("30", "bus.c.route_type_village")
        ]
        for (code, key) in cases {
            let label = BusDisplayLogic.routeTypeLabel(code: code, serverName: "직행좌석형시내버스")
            XCTAssertEqual(label, String(localized: String.LocalizationValue(key)))
            XCTAssertNotEqual(label, key)
        }
        XCTAssertEqual(BusDisplayLogic.routeTypeLabel(code: "99", serverName: " 공항버스 "), "공항버스")
        XCTAssertNil(BusDisplayLogic.routeTypeLabel(code: "99", serverName: ""))
    }

    func testTelephoneURLStripsFormattingAndRejectsBlankNumbers() {
        XCTAssertEqual(BusDisplayLogic.telephoneURL("031-492-2260")?.absoluteString, "tel:0314922260")
        XCTAssertEqual(BusDisplayLogic.telephoneURL(" 031 293 3483 ")?.absoluteString, "tel:0312933483")
        XCTAssertNil(BusDisplayLogic.telephoneURL(""))
        XCTAssertNil(BusDisplayLogic.telephoneURL(" - "))
        XCTAssertEqual(BusDisplayLogic.telephoneURL("+82 31-492-2260")?.absoluteString, "tel:+82314922260")
        XCTAssertEqual(BusDisplayLogic.telephoneURL("(031) 492.2260")?.absoluteString, "tel:0314922260")
        // Extensions, ranges and a second number would dial something other than what is shown.
        XCTAssertNil(BusDisplayLogic.telephoneURL("031-123-4567~8"))
        XCTAssertNil(BusDisplayLogic.telephoneURL("031-123-4567 (내선 2)"))
        XCTAssertNil(BusDisplayLogic.telephoneURL("031-123-4567, 031-765-4321"))
        XCTAssertNil(BusDisplayLogic.telephoneURL("031+492"))
    }

    func testRouteOperatorDropsBlankPhoneAndEmptyCompanies() {
        XCTAssertEqual(
            BusDisplayLogic.routeOperator(name: "경원여객", telephone: "031-492-2260"),
            BusStopRouteOperator(name: "경원여객", telephone: "031-492-2260")
        )
        XCTAssertEqual(
            BusDisplayLogic.routeOperator(name: "성우운수", telephone: " "),
            BusStopRouteOperator(name: "성우운수", telephone: "")
        )
        XCTAssertNil(BusDisplayLogic.routeOperator(name: " ", telephone: ""))
        XCTAssertNil(BusDisplayLogic.routeOperator(name: " ", telephone: "031-492-2260"))
    }
}
