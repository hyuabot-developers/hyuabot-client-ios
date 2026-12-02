//
//  BusDisplayLogic.swift
//  hyuabot
//
import UIKit

struct BusArrivalRowInput: Equatable {
    let route: String
    let isRealtime: Bool
    let stops: Int?
    let seats: Int?
    let realtimeMinutes: Int?
    let scheduledMinutes: Int?
    let isLowFloor: Bool
    let destinationArrival: String?
    var destinationName: String?
}

/// Arrival logs from different reference dates (or duplicate records) that are closer than `sameVehicleWindow` describe the same vehicle run.
enum BusLogMerging {
    static func realtimeServiceDate(
        for time: Foundation.Date,
        now: Foundation.Date,
        calendar: Calendar = .current
    ) -> Foundation.Date? {
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)
        let serviceDate = calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: now
        ) ?? time
        if serviceDate > now { return serviceDate }
        guard hour < 4 else { return nil }
        return calendar.date(byAdding: .day, value: 1, to: serviceDate)
    }

    /// Route buses run the Sunday timetable on public holidays, and before 04:00
    /// the visible tail belongs to yesterday's service day, so its interval is used.
    static func realtimeDispatchWeekday(
        now: Foundation.Date,
        holidays: Set<String>,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> String {
        var seoul = calendar
        seoul.timeZone = TimeZone(identifier: "Asia/Seoul") ?? calendar.timeZone
        let today = seoul.startOfDay(for: now)
        let serviceDay = seoul.component(.hour, from: now) < 4
            ? (seoul.date(byAdding: .day, value: -1, to: today) ?? today)
            : today
        switch BusRecentDates.dayType(of: serviceDay, holidays: holidays, calendar: calendar) {
        case .sunday: return "sunday"
        case .saturday: return "saturday"
        case .weekdays: return "weekdays"
        }
    }

    static func realtimeDispatchMinutes(
        intervals: [(weekday: String, minutes: Int)],
        logDerivedMinutes: Int?,
        now: Foundation.Date,
        holidays: Set<String>,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Int {
        let weekday = realtimeDispatchWeekday(now: now, holidays: holidays, calendar: calendar)
        return intervals.first(where: { $0.weekday == weekday })?.minutes ?? logDerivedMinutes ?? 0
    }

    static let sameVehicleWindow: TimeInterval = 15 * 60

    static func merged<S: Sequence>(
        _ items: S,
        time: (S.Element) -> Foundation.Date,
        window: TimeInterval = sameVehicleWindow
    ) -> [S.Element] {
        var result: [S.Element] = []
        var clusterStart: Foundation.Date?
        for item in items.sorted(by: { time($0) < time($1) }) {
            let itemTime = time(item)
            if let clusterStart, itemTime.timeIntervalSince(clusterStart) < window {
                continue
            }
            clusterStart = itemTime
            result.append(item)
        }
        return result
    }

    static func realtimeTabLogs<T>(
        candidates: [T], serviceDate: (T) -> Foundation.Date,
        dispatchMinutes: Int, lastLiveArrival: Foundation.Date?, now: Foundation.Date
    ) -> [T] {
        let gap = max(TimeInterval(dispatchMinutes * 60), sameVehicleWindow)
        var lastShown = lastLiveArrival
        var result: [T] = []
        for candidate in candidates.filter({ serviceDate($0) > now }).sorted(by: { serviceDate($0) < serviceDate($1) }) {
            let date = serviceDate(candidate)
            if let lastShown, date.timeIntervalSince(lastShown) < gap { continue }
            result.append(candidate)
            lastShown = date
        }
        return result
    }

    static func upcomingTransferLogs(
        logTimes: [Foundation.Date], now: Foundation.Date, earliestArrival: Foundation.Date?,
        lastRealtimeArrival: Foundation.Date?, limit: Int = 2
    ) -> [Foundation.Date] {
        let eligible = logTimes.filter { logDate in
            logDate >= now && (earliestArrival.map { logDate >= $0 } ?? true) &&
                (lastRealtimeArrival.map { logDate.timeIntervalSince($0) >= sameVehicleWindow } ?? true)
        }
        return Array(merged(eligible, time: { $0 }).prefix(limit))
    }
}

struct BusArrivalRowModel: Equatable {
    enum Remaining: Equatable { case soon, minutes(Int) }
    enum Seats: Equatable { case unknown, available(Int), full }

    let route: String
    let isRealtime: Bool
    /// Stops away for a realtime arrival; nil on a row estimated from the timetable.
    let stopsBefore: Int?
    let remaining: Remaining
    let seats: Seats
    let isLowFloor: Bool
    let destinationArrival: String?
    var destinationName: String?
}

enum BusTimetableDay: Equatable { case weekdays, saturday, sunday, weekends }

struct BusTimetableEntry: Equatable {
    let route: String
    let minutes: Int
    let isFirst: Bool
    let isLast: Bool
    var timeText: String { String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60) }
}

struct BusTimetableRowModel: Equatable {
    enum State: Equatable { case past, next(minutesUntil: Int), upcoming }
    let entry: BusTimetableEntry
    let state: State
}

struct BusTimetableHourGroup: Equatable {
    let hour: Int
    let rows: [BusTimetableRowModel]
}

struct BusTimetableLayout: Equatable {
    let groups: [BusTimetableHourGroup]
    let hiddenPastCount: Int
}

struct BusDepartureLogRowModel: Equatable {
    let time: String
    let isPast: Bool
    let isNext: Bool
}

struct BusDepartureLogLayout: Equatable {
    let columns: [[BusDepartureLogRowModel]]
    let hiddenPastCount: Int
}

enum BusDisplayLogic {
    static let serviceCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return calendar
    }()

    static func clockText(_ value: String) -> String {
        let parts = value.split(separator: ":")
        guard parts.count >= 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...47).contains(hour), (0...59).contains(minute) else { return "—" }
        return String(format: "%02d:%02d", hour, minute)
    }

    static func departureLogs(columns: [[String]], nowMinutes: Int, expanded: Bool) -> BusDepartureLogLayout {
        var hiddenCount = 0
        let rows = columns.map { times in
            let minutes = times.compactMap { value -> Int? in
                let text = clockText(value)
                let parts = text.split(separator: ":")
                guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
                return hour * 60 + minute + (hour < 4 ? 1440 : 0)
            }.sorted()
            let next = minutes.firstIndex { $0 >= nowMinutes }
            let hidden = expanded ? 0 : minutes.filter { $0 < nowMinutes - 60 }.count
            hiddenCount += hidden
            return minutes.enumerated().compactMap { index, minute -> BusDepartureLogRowModel? in
                if !expanded && minute < nowMinutes - 60 {
                    return nil
                }
                return BusDepartureLogRowModel(
                    time: String(format: "%02d:%02d", (minute / 60) % 24, minute % 60),
                    isPast: minute < nowMinutes, isNext: index == next
                )
            }
        }
        return BusDepartureLogLayout(columns: rows, hiddenPastCount: hiddenCount)
    }

    /// 광역/직행 노선(3100·3101·3102·7070·9090 계열)은 빨강, 그 외 시내버스는 초록
    static func isRedRoute(_ route: String) -> Bool {
        ["3100", "3100N", "3101", "3102", "7070", "9090"].contains(route)
    }

    static func routeColor(_ route: String) -> UIColor {
        isRedRoute(route) ? .busRed : .busGreen
    }

    /// Whether the timetable times at this stop are the route's origin departures (Android isOriginStop).
    /// Elsewhere the times are origin-based, so the next bus does not read out "in N min".
    static func isOriginStop(stopID: Int32, route: String) -> Bool {
        (stopID == 216_000_379 && route == "3102") || stopID == 213_000_487
    }

    /// Route number colour on arrival rows (Android BusRouteNumber): red for the intercity routes, green otherwise.
    static func routeTextColor(_ route: String) -> UIColor {
        routeColor(route) == .busRed ? SettingsStyle.Color.busRouteTextRed : SettingsStyle.Color.busRouteTextGreen
    }

    /// "3101번 10분, 7정류장 전, 잔여 41석, 강남역 15:11 도착", plus "시간표 기준" on timetable rows (Android busRowA11y).
    static func arrivalAccessibilityLabel(_ model: BusArrivalRowModel) -> String {
        var parts: [String] = []
        switch model.remaining {
        case .soon:
            parts.append(String(format: String(localized: "bus.realtime.a11y.soon.%@"), model.route))
        case let .minutes(minutes):
            parts.append(String(format: String(localized: "bus.realtime.a11y.minutes.%@.%lld"), model.route, minutes))
        }
        if let stops = model.stopsBefore {
            parts.append(String(format: String(localized: "bus.realtime.stops_before.%lld"), stops))
        }
        switch model.seats {
        case let .available(count):
            parts.append(String(format: String(localized: "bus.realtime.seats_left.%lld"), count))
        case .full:
            parts.append(String(format: String(localized: "bus.realtime.seats_left.%lld"), 0))
        case .unknown:
            break
        }
        if let eta = destinationETA(model) {
            parts.append(eta)
        } else if let arrival = model.destinationArrival {
            parts.append(String(format: String(localized: "bus.realtime.arrive_time.%@"), arrival))
        }
        if model.stopsBefore == nil {
            parts.append(String(localized: "bus.realtime.a11y.timetable"))
        }
        return parts.joined(separator: ", ")
    }

    static func arrivalRow(_ input: BusArrivalRowInput) -> BusArrivalRowModel? {
        let stopsBefore: Int?
        let remaining: BusArrivalRowModel.Remaining
        let seats: BusArrivalRowModel.Seats
        let isRealtime: Bool
        if let scheduled = input.scheduledMinutes {
            stopsBefore = nil
            remaining = .minutes(max(0, scheduled))
            seats = .unknown
            isRealtime = false
        } else if input.isRealtime, let stops = input.stops, let seatCount = input.seats,
                  let minutes = input.realtimeMinutes {
            stopsBefore = stops
            remaining = (stops <= 1 || minutes <= 1) ? .soon : .minutes(minutes)
            seats = seatCount < 0 ? .unknown : seatCount == 0 ? .full : .available(seatCount)
            isRealtime = input.isRealtime
        } else {
            return nil
        }
        return BusArrivalRowModel(route: input.route, isRealtime: isRealtime, stopsBefore: stopsBefore,
                                  remaining: remaining, seats: seats, isLowFloor: input.isLowFloor,
                                  destinationArrival: input.destinationArrival, destinationName: input.destinationName)
    }

    static func remainingText(_ remaining: BusArrivalRowModel.Remaining) -> String {
        switch remaining {
        case .soon: String(localized: "bus.realtime.arriving_soon")
        case let .minutes(minutes): String(format: String(localized: "bus.realtime.minutes.%lld"), minutes)
        }
    }

    static func destinationETA(_ model: BusArrivalRowModel) -> String? {
        guard let arrival = model.destinationArrival else { return nil }
        guard let destination = model.destinationName, !destination.isEmpty else { return nil }
        return String(format: String(localized: "bus.realtime.eta.%@.%@"), destination, arrival)
    }

    static func serviceMinutes(of date: Foundation.Date, calendar: Calendar = serviceCalendar) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hour = components.hour ?? 0
        return hour * 60 + (components.minute ?? 0) + (hour < 4 ? 1440 : 0)
    }

    static func dayTabs(items: [BusTimetableItem], calendar: Calendar = serviceCalendar) -> [BusTimetableDay] {
        guard !items.isEmpty else { return [.weekdays, .saturday, .sunday] }
        let routes = Set(items.map(\.route))
        let merged = routes.allSatisfy { route in
            let routeItems = items.filter { $0.route == route }
            let weekdays = routeItems.filter { $0.weekdays == "weekdays" }.map { serviceMinutes(of: $0.time, calendar: calendar) }.sorted()
            let saturday = routeItems.filter { $0.weekdays == "saturday" }.map { serviceMinutes(of: $0.time, calendar: calendar) }.sorted()
            let sunday = routeItems.filter { $0.weekdays == "sunday" }.map { serviceMinutes(of: $0.time, calendar: calendar) }.sorted()
            return weekdays == saturday && saturday == sunday
        }
        return merged ? [.weekdays, .weekends] : [.weekdays, .saturday, .sunday]
    }

    /// The tab for the current service day. Times before 04:00 belong to the previous day,
    /// and public holidays (`yyyy-MM-dd` in Seoul) open the Sunday timetable.
    static func today(
        date: Foundation.Date,
        tabs: [BusTimetableDay],
        holidays: Set<String> = [],
        calendar: Calendar = serviceCalendar
    ) -> BusTimetableDay {
        let serviceDate = calendar.component(.hour, from: date) < 4
            ? (calendar.date(byAdding: .day, value: -1, to: date) ?? date) : date
        switch BusRecentDates.dayType(of: serviceDate, holidays: holidays, calendar: calendar) {
        case .saturday: return tabs.contains(.weekends) ? .weekends : .saturday
        case .sunday: return tabs.contains(.weekends) ? .weekends : .sunday
        case .weekdays: return .weekdays
        }
    }

    /// The day's departures in service-day order. Runs after midnight are dropped (Android BusDisplayLogic.entries),
    /// so the first and last flags refer to the 04:00-23:59 timetable.
    static func entries(items: [BusTimetableItem], day: BusTimetableDay, routeFilter: String?, calendar: Calendar = serviceCalendar) -> [BusTimetableEntry] {
        let source: String
        switch day {
        case .weekdays: source = "weekdays"
        case .saturday, .weekends: source = "saturday"
        case .sunday: source = "sunday"
        }
        let selected = items.filter { $0.weekdays == source && (routeFilter == nil || $0.route == routeFilter) }
        let departures: [(route: String, minutes: Int)] = selected.map { item in
            (route: item.route, minutes: serviceMinutes(of: item.time, calendar: calendar))
        }.filter { $0.minutes < 1440 }
        let sorted = departures.sorted { lhs, rhs in
            lhs.minutes == rhs.minutes ? lhs.route < rhs.route : lhs.minutes < rhs.minutes
        }
        let lastIndex = sorted.count - 1
        return sorted.enumerated().map { index, departure in
            BusTimetableEntry(
                route: departure.route,
                minutes: departure.minutes,
                isFirst: index == 0,
                isLast: index == lastIndex
            )
        }
    }

    static func layout(entries: [BusTimetableEntry], isToday: Bool, nowMinutes: Int, expanded: Bool) -> BusTimetableLayout {
        let nextIndex = isToday ? entries.firstIndex { $0.minutes >= nowMinutes } : nil
        let hidden = isToday && !expanded ? max(0, (nextIndex ?? entries.count) - 1) : 0
        var groups: [BusTimetableHourGroup] = []
        for index in hidden..<entries.count {
            let entry = entries[index]
            let state: BusTimetableRowModel.State
            if index == nextIndex {
                state = .next(minutesUntil: entry.minutes - nowMinutes)
            } else if isToday && entry.minutes < nowMinutes {
                state = .past
            } else {
                state = .upcoming
            }
            let row = BusTimetableRowModel(entry: entry, state: state)
            let hour = entry.minutes / 60
            if groups.last?.hour == hour {
                let last = groups.removeLast()
                groups.append(BusTimetableHourGroup(hour: hour, rows: last.rows + [row]))
            } else { groups.append(BusTimetableHourGroup(hour: hour, rows: [row])) }
        }
        return BusTimetableLayout(groups: groups, hiddenPastCount: hidden)
    }
}

extension BusArrivalItem {
    func rowModel(showSecondary: Bool, now: Foundation.Date = Foundation.Date()) -> BusArrivalRowModel? {
        let scheduledSource = scheduledTime ?? (item.isRealtime ? nil : item.arrivalTime)
        let scheduledMinutes = scheduledSource.map { Int(($0.toLocalTime().busServiceSeconds - now.busServiceSeconds) / 60) }
        return BusDisplayLogic.arrivalRow(BusArrivalRowInput(
            route: route, isRealtime: item.isRealtime, stops: item.stops, seats: item.seats,
            realtimeMinutes: item.minutes, scheduledMinutes: scheduledMinutes, isLowFloor: item.lowFloor ?? false,
            destinationArrival: showSecondary ? secondaryConvertedTime : nil,
            destinationName: destinationStopID.map { BusRealtimeSections.destinationName(for: $0) }
        ))
    }
}
