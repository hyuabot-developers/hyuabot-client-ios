//
//  ShuttleDisplayLogic+Timetable.swift
//  hyuabot
//
//  Timetable row states, hour sections and their projection, plus the full-timetable chips.
//
import Foundation

// MARK: - Timetable rows

extension ShuttleDisplayLogic {
    enum TimetableRowState: Equatable {
        case past, next, upcoming
    }

    static func timetableStates(departureMinutes: [Int], nowMinutes: Int?) -> [TimetableRowState] {
        guard let nowMinutes else { return Array(repeating: .upcoming, count: departureMinutes.count) }
        var foundNext = false
        return departureMinutes.map { minutes in
            if minutes < nowMinutes {
                return .past
            }
            if !foundNext {
                foundNext = true
                return .next
            }
            return .upcoming
        }
    }

    struct HourSection: Equatable {
        let hour: Int
        let rows: Range<Int>
    }

    static func hourSections(departureMinutes: [Int]) -> [HourSection] {
        guard let firstMinutes = departureMinutes.first else { return [] }
        var sections: [HourSection] = []
        var startIndex = 0
        var hour = (firstMinutes / 60) % 24
        for index in 1 ... departureMinutes.count {
            if index == departureMinutes.count || (departureMinutes[index] / 60) % 24 != hour {
                sections.append(HourSection(hour: hour, rows: startIndex ..< index))
                if index < departureMinutes.count {
                    startIndex = index
                    hour = (departureMinutes[index] / 60) % 24
                }
            }
        }
        return sections
    }

    static func isServiceDayMatch(isWeekdays: Bool, selectedDate: Date?, now: Date, calendar: Calendar) -> Bool {
        if let selectedDate, !calendar.isDate(selectedDate, inSameDayAs: now) {
            return false
        }
        let shifted = calendar.date(byAdding: .hour, value: -4, to: now) ?? now
        let weekday = calendar.component(.weekday, from: shifted)
        let isWeekend = weekday == 1 || weekday == 7
        return isWeekdays ? !isWeekend : isWeekend
    }

    /// The operating day whose temporary trips the timetable shows: the picked date, or the current service day
    /// (which lasts until 04:00) for today and for a period picked without a date.
    static func timetableServiceDate(
        selected: Date?, now: Date, calendar: Calendar = BusDisplayLogic.serviceCalendar
    ) -> Date {
        guard let selected, !calendar.isDate(selected, inSameDayAs: now) else {
            return serviceDate(now: now, calendar: calendar)
        }
        return selected
    }

    static func timetableServiceDateString(selected: Date?, now: Date) -> String {
        timetableQueryDateString(timetableServiceDate(selected: selected, now: now))
    }

    struct TimetableProjection: Equatable {
        // Section belongs to the projection API required by its consumers.
        // swiftlint:disable:next nesting
        struct Section: Equatable {
            let hour: Int
            let itemIndices: [Int]
        }

        let sections: [Section]
        let hiddenPastCount: Int
        let states: [TimetableRowState]
        let scrollTargetItem: Int?

        func itemIndex(at indexPath: IndexPath) -> Int? {
            guard sections.indices.contains(indexPath.section),
                  sections[indexPath.section].itemIndices.indices.contains(indexPath.row) else { return nil }
            return sections[indexPath.section].itemIndices[indexPath.row]
        }

        func indexPath(ofItem item: Int) -> IndexPath? {
            for (sectionIndex, section) in sections.enumerated() {
                if let row = section.itemIndices.firstIndex(of: item) {
                    return IndexPath(row: row, section: sectionIndex)
                }
            }
            return nil
        }
    }

    static func timetableProjection(
        departureMinutes: [Int],
        nowMinutes: Int?,
        scrollNowMinutes: Int,
        showsPastRows: Bool
    ) -> TimetableProjection {
        let states = timetableStates(departureMinutes: departureMinutes, nowMinutes: nowMinutes)
        let pastCount = states.prefix(while: { $0 == .past }).count
        let foldsPastRows = !showsPastRows && pastCount > 0 && pastCount < departureMinutes.count
        let visibleIndices = Array((foldsPastRows ? pastCount : 0) ..< departureMinutes.count)
        let sections = hourSections(departureMinutes: visibleIndices.map { departureMinutes[$0] }).map { section in
            TimetableProjection.Section(hour: section.hour, itemIndices: Array(visibleIndices[section.rows]))
        }
        let nextItem = departureMinutes.firstIndex { $0 > scrollNowMinutes }
        let scrollTarget = nextItem.flatMap { visibleIndices.contains($0) ? $0 : nil } ?? visibleIndices.first
        return TimetableProjection(
            sections: sections,
            hiddenPastCount: foldsPastRows ? pastCount : 0,
            states: states,
            scrollTargetItem: scrollTarget
        )
    }
}

// MARK: - Full timetable (Android ShuttleTimetableLogic.kt)

extension ShuttleDisplayLogic {
    /// Route label on a timetable minute chip and the colour it is drawn in.
    struct TimetableChip: Equatable {
        let label: String
        let kind: RouteChipKind
    }

    /// Android `dedupe`: the server repeats weekend trips (41 rows → 27 trips), so keep one per day type and time,
    /// ordered by service time (trips before 04:00 after 23:59).
    static func dedupedTimetableIndices(times: [String], weekdays: [Bool]) -> [Int] {
        var seen = Set<String>()
        var result: [Int] = []
        for index in times.indices where index < weekdays.count {
            let key = "\(weekdays[index])|\(clock(time: times[index]) ?? times[index])"
            if seen.insert(key).inserted {
                result.append(index)
            }
        }
        return result.sorted { (serviceMinutes(time: times[$0]) ?? Int.max) < (serviceMinutes(time: times[$1]) ?? Int.max) }
    }

    /// Android `cellChip`: Station → Terminal is always circular; campus-bound stops show Shuttlecock (terminal colour)
    /// or Dormitory (fallback); everything else follows the realtime direction-card chip rule.
    static func timetableChip(stopID: String, destinationKey: String?, routeTag: String, routeName: String) -> TimetableChip {
        let direct = String(localized: "shuttle.type.direct")
        let circular = String(localized: "shuttle.type.circular")
        let jungang = String(localized: "shuttle.type.jungang_station")
        let shuttlecock = String(localized: "shuttle.type.shuttlecock")
        let dormitory = String(localized: "shuttle.type.dormitory")
        if stopID == "station", destinationKey == "TERMINAL" {
            return TimetableChip(label: circular, kind: .circular)
        }
        if ["terminal", "jungang_stn", "shuttlecock_i"].contains(stopID) {
            return routeTag == "CDS" || routeName.hasSuffix("S")
                ? TimetableChip(label: shuttlecock, kind: .terminal)
                : TimetableChip(label: dormitory, kind: .fallback)
        }
        if routeTag == "C" || routeTag == "CDS" {
            return TimetableChip(label: circular, kind: .circular)
        }
        if destinationKey == "JUNGANG" {
            return TimetableChip(label: jungang, kind: .jungang)
        }
        if destinationKey == "CAMPUS", stopID == "station" {
            if routeTag == "DJ" {
                return TimetableChip(label: jungang, kind: .jungang)
            }
            if routeTag == "DH" || routeTag == "DY" {
                return TimetableChip(label: routeName.hasSuffix("S") ? shuttlecock : dormitory, kind: .direct)
            }
        }
        if routeTag == "DY" {
            return TimetableChip(label: direct, kind: .terminal)
        }
        if routeTag == "DH" || routeTag == "DJ" {
            return TimetableChip(label: direct, kind: .direct)
        }
        return TimetableChip(label: direct, kind: .fallback)
    }
}

extension ShuttleDisplayLogic {
    /// Android ShuttleText direction name ("캠퍼스", "한대앞", …) used in "%s 방면 시간표" links and the stop sheet.
    static func directionName(destinationKey: String) -> String {
        switch destinationKey {
        case "STATION": String(localized: "shuttle.c.dir_station")
        case "TERMINAL": String(localized: "shuttle.c.dir_terminal")
        case "JUNGANG": String(localized: "shuttle.c.dir_jungang")
        default: String(localized: "shuttle.c.dir_campus")
        }
    }

    /// Direction keys of a stop, in card (section) order.
    static func destinationKeys(stopID: String) -> [String] {
        (0 ..< 3).compactMap { destinationKey(stopID: stopID, section: $0) }
    }
}
