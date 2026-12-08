//
//  SubwayDisplayLogicTests.swift
//  hyuabotTests
//
@testable import hyuabot
import XCTest

final class SubwayDisplayLogicTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return value
    }

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 14, minute: 2)) ?? Date(timeIntervalSince1970: 0)
    }

    func testArrivalSoonAndSubtitleRules() {
        let soon = SubwayDisplayLogic.arrivalRow(info(minutes: 1, realtime: true))
        XCTAssertEqual(soon.minutesText, String(localized: "subway.realtime.soon"))
        XCTAssertTrue(soon.isSoon)
        let scheduled = SubwayDisplayLogic.arrivalRow(info(minutes: 1, realtime: false))
        XCTAssertEqual(scheduled.minutesText, String(format: String(localized: "subway.realtime.minutes.%lld"), 1))
        XCTAssertFalse(scheduled.isSoon)
        let statusSoon = SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, status: 3))
        XCTAssertTrue(statusSoon.isSoon)
        XCTAssertEqual(statusSoon.subtitle, String(format: String(localized: "subway.realtime.status.departed.%@"), "Station"))
    }

    func testArrivalAccessibilitySuffixes() {
        let scheduled = SubwayDisplayLogic.arrivalRow(info(minutes: 3, realtime: false, last: true))
        XCTAssertTrue(scheduled.accessibilityLabel.contains(String(localized: "subway.realtime.a11y.timetable")))
        XCTAssertTrue(scheduled.accessibilityLabel.contains(String(localized: "subway.chip.last")))
        let realtime = SubwayDisplayLogic.arrivalRow(info(minutes: 3, realtime: true, status: 0))
        XCTAssertEqual(realtime.subtitle, String(format: String(localized: "subway.realtime.status.entering.%@"), "Station"))
    }

    func testDelayBadgeShowsOnlyForRealtimeTrainsAtOrAboveTheThreshold() {
        let threshold = SubwayDisplayLogic.delayThresholdMinutes
        let late = SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, delay: 17))
        XCTAssertEqual(late.delayText, String(format: String(localized: "subway.realtime.delay.%lld"), 17))
        XCTAssertEqual(
            SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, delay: threshold)).delayText,
            String(format: String(localized: "subway.realtime.delay.%lld"), threshold)
        )
        // On time, early trains, unknown delays and timetable rows show nothing.
        XCTAssertNil(SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, delay: threshold - 1)).delayText)
        XCTAssertNil(SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, delay: 0)).delayText)
        XCTAssertNil(SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, delay: -1)).delayText)
        XCTAssertNil(SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, delay: -4)).delayText)
        XCTAssertNil(SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, delay: nil)).delayText)
        XCTAssertNil(SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: false, delay: 17)).delayText)
    }

    func testDelayIsAnnouncedBeforeTheLastTrainSuffixAndDoesNotChangeMinutes() {
        let plain = SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, last: true, status: 1))
        let late = SubwayDisplayLogic.arrivalRow(info(minutes: 5, realtime: true, last: true, status: 1, delay: 12))
        // VoiceOver hears what the number means rather than the badge text.
        let spoken = String(format: String(localized: "subway.realtime.delay.a11y.%lld"), 12)
        XCTAssertTrue(late.accessibilityLabel.contains(", \(spoken), \(String(localized: "subway.chip.last"))"))
        XCTAssertFalse(plain.accessibilityLabel.contains(spoken))
        // The position-based minutes already include the delay; it must not be added again.
        XCTAssertEqual(late.minutesText, plain.minutesText)
        XCTAssertEqual(late.minutes, 5)
    }

    func testPositionTextRejectsMissingValuesAndMapsStatuses() {
        XCTAssertNil(SubwayDisplayLogic.positionText(location: nil, status: 1))
        XCTAssertNil(SubwayDisplayLogic.positionText(location: "", status: 1))
        XCTAssertNil(SubwayDisplayLogic.positionText(location: "Station", status: nil))
        XCTAssertEqual(
            SubwayDisplayLogic.positionText(location: "Station", status: 1),
            String(format: String(localized: "subway.realtime.status.arrived.%@"), "Station")
        )
        XCTAssertNil(SubwayDisplayLogic.positionText(location: "Station", status: 8))
    }

    func testTransferRouteClockWaitAndDirect() {
        let second = SubwayTransferLegInfo(line: .suin, terminalName: "Destination", minutes: 19)
        let route = SubwayDisplayLogic.transferRoute(
            SubwayTransferRouteInfo(
                first: .init(line: .line4, terminalName: "Terminal", minutes: 4),
                transferStation: "Transfer",
                waitMinutes: 5,
                second: second
            ), now: now, calendar: calendar
        )
        XCTAssertEqual(
            route.second?.trailingText,
            String(format: String(localized: "subway.transfer.departure.%@"), "14:21")
        )
        // Android transfer rows show "N분 대기" (subway.c.wait_minutes) instead of the dotted station + wait text.
        XCTAssertEqual(route.waitText, String(format: String(localized: "subway.c.wait_minutes"), 5))
        let direct = SubwayDisplayLogic.transferRoute(
            SubwayTransferRouteInfo(
                first: .init(line: .line4, terminalName: "Terminal", minutes: 0),
                transferStation: "Unused",
                waitMinutes: 0,
                second: nil
            ), now: now, calendar: calendar
        )
        XCTAssertNil(direct.second)
        XCTAssertNil(direct.transferStation)
        XCTAssertNil(direct.waitText)
        XCTAssertTrue(direct.accessibilityLabel.contains(String(localized: "subway.transfer.a11y.direct")))
    }

    func testTransferRoutePositionIsNonStrongAndFallsBackToMinutes() {
        let positioned = SubwayTransferRouteInfo(
            first: .init(line: .line4, terminalName: "Terminal", minutes: 8, location: "달월", status: 2),
            transferStation: nil, waitMinutes: nil, second: nil
        )
        let model = SubwayDisplayLogic.transferRoute(positioned, now: now, calendar: calendar)
        let departed = String(format: String(localized: "subway.realtime.status.departed.%@"), "달월")
        XCTAssertEqual(model.first.trailingText, departed)
        XCTAssertFalse(model.first.isStrong)
        XCTAssertTrue(model.accessibilityLabel.contains(String(format: String(localized: "subway.transfer.a11y.current.%@"), departed)))
        var noPosition = positioned
        noPosition = SubwayTransferRouteInfo(
            first: .init(line: .line4, terminalName: "Terminal", minutes: 8),
            transferStation: nil,
            waitMinutes: nil,
            second: nil
        )
        XCTAssertEqual(
            SubwayDisplayLogic.transferRoute(noPosition, now: now).first.trailingText,
            String(format: String(localized: "subway.minutes.after.%lld"), 8)
        )
    }

    func testSectionsAndCaps() {
        let arrivals = [info(minutes: 5, realtime: true)]
        let sections = SubwayDisplayLogic.lineSections(line: .line4, up: arrivals, down: [])
        XCTAssertEqual(sections.count, 2)
        XCTAssertFalse(sections[0].isEmpty)
        XCTAssertTrue(sections[1].isEmpty)
        XCTAssertEqual(sections[0].timetable?.heading, .up)
        let route = SubwayTransferRouteInfo(
            first: .init(line: .line4, terminalName: "Terminal", minutes: 1),
            transferStation: nil,
            waitMinutes: nil,
            second: nil
        )
        let transfers = SubwayDisplayLogic.transferSections(toIncheon: Array(repeating: route, count: 5), toHanyang: [], now: now)
        XCTAssertEqual(transfers.count, 2)
        // Android transfer cards are titled by the boarding station ("한대앞 출발").
        XCTAssertEqual(transfers[0].title, String(localized: "subway.c.transfer_from_hanyang"))
        XCTAssertEqual(transfers[0].badge, .transfer(from: .line4, to: .suin))
        XCTAssertFalse(transfers[0].isEmpty)
        XCTAssertTrue(transfers[1].isEmpty)
        if case let .transfers(rows) = transfers[0].rows {
            XCTAssertEqual(rows.count, 4)
        } else {
            XCTFail("Expected transfer rows")
        }
        let downTransfers = SubwayDisplayLogic.transferSections(
            toIncheon: [], toHanyang: Array(repeating: route, count: 5), now: now
        )
        XCTAssertTrue(downTransfers[0].isEmpty)
        if case let .transfers(rows) = downTransfers[1].rows {
            XCTAssertEqual(rows.count, 4)
        } else {
            XCTFail("Expected transfer rows")
        }
    }

    func testServiceDayBeforeFourAMBelongsToPreviousDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)) ?? Date()
        }
        // 2026-11-07 is Saturday, 11-08 Sunday, 11-09 Monday.
        XCTAssertEqual(SubwayDayType.serviceDay(date(7, 0, 30), calendar: calendar), .weekdays)
        XCTAssertEqual(SubwayDayType.serviceDay(date(7, 5, 0), calendar: calendar), .weekends)
        XCTAssertEqual(SubwayDayType.serviceDay(date(9, 0, 30), calendar: calendar), .weekends)
        XCTAssertEqual(SubwayDayType.serviceDay(date(9, 4, 0), calendar: calendar), .weekdays)
    }

    func testSortableMinutesAndDepartures() {
        XCTAssertEqual(SubwayDisplayLogic.sortableMinutes("05:14:00"), 314)
        XCTAssertEqual(SubwayDisplayLogic.sortableMinutes("00:30:00"), 1470)
        XCTAssertNil(SubwayDisplayLogic.sortableMinutes("bad"))
        let items: [(time: String, terminalName: String)] = [("06:00", "A"), ("05:00", "B"), ("bad", "C")]
        let departures = SubwayDisplayLogic.departures(items, line: .line4)
        XCTAssertEqual(departures.map(\.terminalName), ["B", "A"])
        XCTAssertTrue(departures[0].isFirst)
        XCTAssertTrue(departures[1].isLast)
        let merged = SubwayDisplayLogic.merged([departures, SubwayDisplayLogic.departures([("05:00", "C")], line: .suin)])
        XCTAssertEqual(merged.map(\.terminalName), ["B", "C", "A"])
        XCTAssertEqual(merged.map(\.isFirst), [true, false, false])
        XCTAssertEqual(merged.map(\.isLast), [false, false, true])
        XCTAssertTrue(SubwayDisplayLogic.merged([]).isEmpty)
        let single = SubwayDisplayLogic.merged([SubwayDisplayLogic.departures([("00:30", "D")], line: .suin)])
        XCTAssertTrue(single[0].isFirst)
        XCTAssertTrue(single[0].isLast)
    }

    func testMergedTimetableLayoutMarksOnlyOverallFirstAndLast() {
        let line4 = SubwayDisplayLogic.departures([("05:00", "A"), ("23:30", "B")], line: .line4)
        let suin = SubwayDisplayLogic.departures([("05:00", "C"), ("00:30", "D")], line: .suin)
        let layout = SubwayDisplayLogic.timetableLayout(line4 + suin, nowMinutes: nil, expanded: true, merged: true)
        let rows = layout.groups.flatMap(\.rows)
        XCTAssertEqual(rows.map(\.timeText), ["05:00", "05:00", "23:30", "00:30"])
        XCTAssertEqual(rows.map(\.isFirst), [true, false, false, false])
        XCTAssertEqual(rows.map(\.isLast), [false, false, false, true])
        let collapsed = SubwayDisplayLogic.timetableLayout(line4 + suin, nowMinutes: 6 * 60, expanded: false, merged: true)
        XCTAssertEqual(collapsed.hiddenPastCount, 2)
        XCTAssertFalse(collapsed.groups.flatMap(\.rows).contains(where: \.isFirst))
        XCTAssertEqual(collapsed.groups.flatMap(\.rows).filter(\.isLast).count, 1)
    }

    func testTimetableLayoutStatesAndAfterMidnight() {
        let departures = SubwayDisplayLogic.departures([("14:00", "A"), ("14:10", "B"), ("14:30", "C")], line: .line4)
        let collapsed = SubwayDisplayLogic.timetableLayout(departures, nowMinutes: 14 * 60 + 5, expanded: false, merged: false)
        XCTAssertEqual(collapsed.hiddenPastCount, 1)
        XCTAssertTrue(collapsed.groups.first?.rows.first?.isNext == true)
        XCTAssertEqual(
            collapsed.groups.first?.rows.first?.nextText,
            String(format: String(localized: "subway.minutes.after.%lld"), 5)
        )
        let expanded = SubwayDisplayLogic.timetableLayout(departures, nowMinutes: 14 * 60 + 5, expanded: true, merged: false)
        XCTAssertEqual(expanded.hiddenPastCount, 0)
        XCTAssertTrue(expanded.groups.first?.rows.first?.isPast == true)
        let unknown = SubwayDisplayLogic.timetableLayout(departures, nowMinutes: nil, expanded: false, merged: false)
        XCTAssertEqual(unknown.hiddenPastCount, 0)
        XCTAssertFalse(unknown.groups.flatMap(\.rows).contains(where: \.isNext))
        let allPast = SubwayDisplayLogic.timetableLayout(departures, nowMinutes: 15 * 60, expanded: false, merged: false)
        XCTAssertEqual(allPast.hiddenPastCount, 2)
        let overnight = SubwayDisplayLogic.departures([("00:30", "A")], line: .suin)
        XCTAssertEqual(
            SubwayDisplayLogic.timetableLayout(overnight, nowMinutes: nil, expanded: false, merged: false)
                .groups.first?.title,
            String(format: String(localized: "subway.timetable.hour.after.midnight.%@"), "00")
        )
    }

    private func info(
        minutes: Int, realtime: Bool, last: Bool = false, status: Int? = nil, delay: Int? = nil
    ) -> SubwayArrivalInfo {
        SubwayArrivalInfo(
            terminalName: "Terminal",
            minutes: minutes,
            isRealtime: realtime,
            isLast: last,
            status: status,
            location: status == nil ? nil : "Station",
            delayMinutes: delay
        )
    }

    func testMergedArrivalsAreChronologicalAndTagged() {
        func info(_ name: String, _ minutes: Int, realtime: Bool) -> SubwayArrivalInfo {
            SubwayArrivalInfo(terminalName: name, minutes: minutes, isRealtime: realtime, isLast: false, status: nil, location: nil)
        }
        let merged = SubwayDisplayLogic.mergedArrivals(
            line4: [info("오이도", 3, realtime: false), info("오이도", 9, realtime: true)],
            suin: [info("인천", 3, realtime: true), info("인천", 6, realtime: false)]
        )
        XCTAssertEqual(merged.map(\.minutes), [3, 3, 6, 9])
        // At the same minute the realtime train comes first.
        XCTAssertEqual(merged.map(\.terminalName), ["인천", "오이도", "인천", "오이도"])
        XCTAssertEqual(merged.map(\.line), [.suin, .line4, .suin, .line4])
        let row = SubwayDisplayLogic.arrivalRow(merged[0])
        XCTAssertEqual(row.line, .suin)
        XCTAssertTrue(row.accessibilityLabel.hasPrefix(SubwayDisplayLogic.routeLine(.suin).name))
        // Unmerged lists carry no line.
        XCTAssertNil(SubwayDisplayLogic.arrivalRow(info("오이도", 5, realtime: true)).line)
    }

    private func departure(_ minutes: Int, _ train: String?, line: SubwayLine = .line4) -> SubwayTimetableDeparture {
        SubwayTimetableDeparture(minutes: minutes, terminalName: "오이도", line: line, isFirst: false, isLast: false, trainNumber: train)
    }

    private func rows(_ layout: SubwayTimetableLayout) -> [SubwayTimetableRowModel] { layout.groups.flatMap(\.rows) }

    func testDelayedTrainMovesToItsExpectedTimeAndHour() {
        // 13:05 is 24 minutes late: it sits at 13:29, after the 13:10 train, with the scheduled time struck out.
        let list = [departure(13 * 60, "1"), departure(13 * 60 + 5, "2"), departure(13 * 60 + 10, "3")]
        let layout = SubwayDisplayLogic.timetableLayout(list, nowMinutes: 13 * 60 + 1, expanded: true, merged: false, delays: ["2": 24])
        let result = rows(layout)
        XCTAssertEqual(result.map(\.timeText), ["13:00", "13:10", "13:29"])
        XCTAssertNil(result[0].delay)
        XCTAssertEqual(result[2].delay?.minutes, 24)
        XCTAssertEqual(result[2].delay?.struckText, "05")
        XCTAssertTrue(result[2].accessibilityLabel.contains("13:05"))
    }

    func testDelayedTrainChangesHourBlockAndStrikesTheFullScheduledTime() {
        // 13:55 is 17 late: it moves into the 14시 block and strikes "13:55".
        let list = [departure(13 * 60 + 55, "1"), departure(14 * 60 + 5, "2")]
        let layout = SubwayDisplayLogic.timetableLayout(list, nowMinutes: 13 * 60 + 50, expanded: true, merged: false, delays: ["1": 17])
        XCTAssertEqual(layout.groups.map(\.hour), [14])
        XCTAssertEqual(rows(layout).map(\.timeText), ["14:05", "14:12"])
        XCTAssertEqual(rows(layout)[1].delay?.struckText, "13:55")
    }

    func testDelayedTrainIsNotPastAndNextFollowsTheExpectedTime() {
        // At 13:12 the 13:05 train (20 late, due 13:25) has not arrived, and the 13:20 train comes first.
        let list = [departure(13 * 60 + 5, "1"), departure(13 * 60 + 20, "2")]
        let layout = SubwayDisplayLogic.timetableLayout(list, nowMinutes: 13 * 60 + 12, expanded: false, merged: false, delays: ["1": 20])
        let result = rows(layout)
        XCTAssertEqual(layout.hiddenPastCount, 0)
        XCTAssertEqual(result.map(\.timeText), ["13:20", "13:25"])
        XCTAssertTrue(result[0].isNext)
        XCTAssertFalse(result[1].isPast)
    }

    func testTimetableDelayIgnoredForOtherDaysUnknownTrainsAndSmallDelays() {
        let list = [departure(13 * 60, "1"), departure(13 * 60 + 10, nil)]
        // Another day (nowMinutes nil): no delays.
        let otherDay = SubwayDisplayLogic.timetableLayout(list, nowMinutes: nil, expanded: true, merged: false, delays: ["1": 9])
        XCTAssertTrue(rows(otherDay).allSatisfy { $0.delay == nil })
        // No train number, on time and early trains: no delay.
        let noDelay = SubwayDisplayLogic.timetableLayout(
            list, nowMinutes: 12 * 60, expanded: true, merged: false, delays: ["1": 0, "9": 5]
        )
        XCTAssertTrue(rows(noDelay).allSatisfy { $0.delay == nil })
    }

    func testTrainNumberSurvivesMerge() {
        let merged = SubwayDisplayLogic.merged([[departure(10, "1")], [departure(5, "2", line: .suin)]])
        XCTAssertEqual(merged.map(\.trainNumber), ["2", "1"])
    }
}
