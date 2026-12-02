//
//  CommuterBusLogic.swift
//  hyuabot
//
//  Pure commuter bus rules. Mirrors the Android client's CommuterLogic.kt.
//

import Api
import Foundation

enum CommuterDirection: String, CaseIterable, Equatable { case toCampus, fromCampus }

struct CommuterStop: Equatable {
    /// HH:mm. 00:00 (not fixed) is nil.
    let time: String?
    let name: String
    let detail: String
    let latitude: Double
    let longitude: Double
    var hasCoordinate: Bool {
        latitude != 0
    }

    var isCampus: Bool {
        name.hasPrefix("ERICA")
    }
}

struct CommuterRoute: Equatable {
    let name: String
    let summary: String
    let stops: [CommuterStop]
    var direction: CommuterDirection {
        stops.last?.isCampus == true ? .toCampus : .fromCampus
    }
}

struct CommuterServiceContext: Equatable {
    var date: Foundation.Date
    var nowMinutes: Int
    var periodType: String?
    var periodEndDay: Foundation.Date?
    var holidayType: String?
    var nextRunDay: Foundation.Date?
    var userLocation: ShuttleGeoCoordinate?
}

/// `routeName == nil` follows the automatic (nearest stop) route. A route also fixes the direction.
struct CommuterSelection: Equatable {
    var routeName: String?
    var expanded: Bool
    static let auto = CommuterSelection(routeName: nil, expanded: false)
}

enum CommuterPhase: Equatable { case off, beforeRun, finished, running }
enum CommuterOffReason: Equatable { case halt, vacationSession, vacation, weekend }
struct CommuterOffNotice: Equatable {
    let reason: CommuterOffReason
    /// The next service day. Nil while the next semester is still being looked up.
    let nextRunDay: Foundation.Date?
}

enum CommuterPeriodSubtitle: Equatable { case semester(endDay: Foundation.Date), weekdaysOnly }

/// One cell of the route segment row.
struct CommuterRouteItem: Equatable {
    let name: String
    let summary: String
    let direction: CommuterDirection
    let isSelected: Bool
}

enum CommuterHeroKind: Equatable { case near, next, first }

/// Hero card: the nearby (otherwise next or first) boarding stop of the selected route.
struct CommuterHero: Equatable {
    let kind: CommuterHeroKind
    let routeName: String
    let routeSummary: String
    let direction: CommuterDirection
    let phase: CommuterPhase
    let minutesLeft: Int?
    let stop: CommuterStop
    let terminal: CommuterStop
}

enum CommuterClockAction: Equatable { case tick(nowMinutes: Int), reloadContext }
enum CommuterRail: Equatable { case hidden, brand, done, split }
enum CommuterDot: Equatable { case near, passed, filled, hollow }
enum CommuterStopTag: Equatable { case departure, arrival }
struct CommuterStopRow: Equatable {
    let index: Int
    let stop: CommuterStop
    let isNear: Bool
    let isPassed: Bool
    let tag: CommuterStopTag?
    let dot: CommuterDot
    let railTop: CommuterRail
    /// `.split`: travelled colour above the bus marker, brand colour below it.
    let railBottom: CommuterRail
    /// The bus of the current segment is between this stop and the next one.
    let hasBus: Bool
    /// Separator above the row: only when the previous row is a plain stop and this row isn't the near row.
    let hasSeparator: Bool
}

enum CommuterTimelineRow: Equatable { case fold(hiddenCount: Int, passed: Bool), stop(CommuterStopRow) }

struct CommuterScreenModel: Equatable {
    let routes: [CommuterRouteItem]
    let showsResetToNearest: Bool
    let autoRouteName: String?
    let selectedRouteName: String?
    /// Weekday in semester and not a halt day. False shows the route map without hero or bus marker.
    let running: Bool
    let hero: CommuterHero?
    let rows: [CommuterTimelineRow]
    // iOS-only extras.
    let subtitle: CommuterPeriodSubtitle
    let offNotice: CommuterOffNotice?
    let isPartial: Bool
}

enum CommuterBusLogic {
    static let noonMinutes = 720
    static let timeZone: TimeZone = {
        guard let zone = TimeZone(identifier: "Asia/Seoul") else {
            preconditionFailure("Asia/Seoul time zone is unavailable")
        }
        return zone
    }()

    static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = timeZone
        return value
    }

    static func minutes(_ hhmm: String) -> Int? {
        let parts = hhmm.split(separator: ":")
        guard parts.count == 2 || parts.count == 3, let hours = Int(parts[0]), let minute = Int(parts[1]), (0 ... 23).contains(hours),
              (0 ... 59).contains(minute) else { return nil }
        if parts.count == 3, (Int(parts[2]).map { (0 ... 59).contains($0) } != true) {
            return nil
        }
        return hours * 60 + minute
    }

    static func meters(from origin: ShuttleGeoCoordinate, to destination: ShuttleGeoCoordinate) -> Double {
        let radians = Double.pi / 180
        let x = (destination.longitude - origin.longitude) * radians * cos((origin.latitude + destination.latitude) / 2 * radians)
        let y = (destination.latitude - origin.latitude) * radians
        return sqrt(x * x + y * y) * 6_371_000
    }

    static func day(year: Int, month: Int, day: Int) -> Foundation.Date {
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else {
            preconditionFailure("Invalid Gregorian date")
        }
        return date
    }

    static func nextWeekday(after date: Foundation.Date) -> Foundation.Date {
        var next = date
        repeat {
            guard let followingDay = calendar.date(byAdding: .day, value: 1, to: next) else {
                preconditionFailure("Cannot advance Gregorian date")
            }
            next = followingDay
        } while [1, 7].contains(calendar.component(.weekday, from: next))
        return calendar.startOfDay(for: next)
    }

    static func firstWeekday(onOrAfter date: Foundation.Date) -> Foundation.Date {
        var next = calendar.startOfDay(for: date)
        while [1, 7].contains(calendar.component(.weekday, from: next)) {
            guard let followingDay = calendar.date(byAdding: .day, value: 1, to: next) else {
                preconditionFailure("Cannot advance Gregorian date")
            }
            next = followingDay
        }
        return next
    }

    static func periodBoundaryDay(_ isoDateTime: String) -> Foundation.Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let instant = formatter.date(from: isoDateTime) ?? {
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: isoDateTime)
        }()
        guard let instant else { return nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let parts = utc.dateComponents([.year, .month, .day], from: instant)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
        return self.day(year: year, month: month, day: day)
    }

    static func queryDateString(_ date: Foundation.Date) -> String {
        let formatter = Foundation.DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func minutesOfDay(_ date: Foundation.Date) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    static func clockAction(contextDate: Foundation.Date, now: Foundation.Date) -> CommuterClockAction {
        queryDateString(now) == queryDateString(contextDate) ? .tick(nowMinutes: minutesOfDay(now)) : .reloadContext
    }

    static func routes(from commute: [CommuterBusPageQuery.Data.Commute], korean: Bool) -> [CommuterRoute] {
        commute.compactMap { route in
            let stops = route.timetable.sorted { $0.order < $1.order }.map { entry -> CommuterStop in
                let rawTime = String(entry.time.description.prefix(5))
                return CommuterStop(
                    time: rawTime == "00:00" ? nil : rawTime,
                    name: entry.stop?.name ?? entry.name,
                    detail: entry.stop?.description ?? "",
                    latitude: entry.stop?.latitude ?? 0,
                    longitude: entry.stop?.longitude ?? 0
                )
            }
            guard !stops.isEmpty else { return nil }
            return CommuterRoute(name: route.name, summary: korean ? route.description.korean : route.description.english, stops: stops)
        }
    }

    static func autoDirection(nowMinutes: Int) -> CommuterDirection {
        nowMinutes < noonMinutes ? .toCampus : .fromCampus
    }

    /// The route with the nearest boarding stop in `direction`, otherwise the first route in that direction.
    static func routeFor(routes: [CommuterRoute], context: CommuterServiceContext, direction: CommuterDirection) -> String? {
        nearestStop(routes: routes, context: context, direction: direction)?.routeName
            ?? routes.first(where: { $0.direction == direction })?.name
    }

    private struct NearestStop {
        let routeName: String
        let index: Int
        let meters: Double
    }

    private static func isBoarding(_ route: CommuterRoute, _ stop: CommuterStop) -> Bool {
        route.direction == .toCampus ? !stop.isCampus : stop.isCampus
    }

    /// Nearest boarding stop within one route. To-campus routes leave out their destination (the last stop).
    private static func nearestIn(route: CommuterRoute, context: CommuterServiceContext) -> NearestStop? {
        guard let location = context.userLocation else { return nil }
        var near: NearestStop?
        for (index, stop) in route.stops.enumerated() {
            let destination = route.direction == .toCampus && index == route.stops.count - 1
            guard !destination, isBoarding(route, stop), stop.hasCoordinate else { continue }
            let distance = meters(from: location, to: ShuttleGeoCoordinate(latitude: stop.latitude, longitude: stop.longitude))
            if distance < (near?.meters ?? .infinity) {
                near = NearestStop(routeName: route.name, index: index, meters: distance)
            }
        }
        return near
    }

    /// Nearest boarding stop over every route in `direction`; picks the automatic route.
    private static func nearestStop(
        routes: [CommuterRoute], context: CommuterServiceContext, direction: CommuterDirection
    ) -> NearestStop? {
        routes.filter { $0.direction == direction }
            .compactMap { nearestIn(route: $0, context: context) }
            .min { $0.meters < $1.meters }
    }

    private static func serviceNotice(
        context: CommuterServiceContext, running: Bool, semester: Bool, weekend: Bool
    ) -> CommuterOffNotice? {
        guard !running else { return nil }
        let reason: CommuterOffReason
        if context.holidayType == "halt" {
            reason = .halt
        } else if !semester {
            reason = context.periodType == "vacation_session" ? .vacationSession : .vacation
        } else if weekend {
            reason = .weekend
        } else {
            return nil
        }
        // Vacation needs the next semester's first weekday, which loads after the first draw.
        let fallback = reason == .halt || reason == .weekend ? nextWeekday(after: context.date) : nil
        return CommuterOffNotice(reason: reason, nextRunDay: context.nextRunDay ?? fallback)
    }

    static func makeModel(routes: [CommuterRoute], context: CommuterServiceContext, selection: CommuterSelection) -> CommuterScreenModel {
        let weekday = calendar.component(.weekday, from: context.date)
        let weekend = weekday == 1 || weekday == 7 || context.holidayType == "weekends"
        let semester = context.periodType == "semester"
        let running = semester && !weekend && context.holidayType != "halt"
        let subtitle: CommuterPeriodSubtitle = semester
            ? context.periodEndDay.map { .semester(endDay: $0) } ?? .weekdaysOnly : .weekdaysOnly
        let offNotice = serviceNotice(context: context, running: running, semester: semester, weekend: weekend)
        let autoRoute = routeFor(routes: routes, context: context, direction: autoDirection(nowMinutes: context.nowMinutes))
        let current = routes.first(where: { $0.name == (selection.routeName ?? autoRoute) })
            ?? routes.first(where: { $0.name == autoRoute })
            ?? routes.first
        let reset = selection.routeName != nil && current?.name != autoRoute
        let items = routes.map {
            CommuterRouteItem(name: $0.name, summary: $0.summary, direction: $0.direction, isSelected: $0.name == current?.name)
        }
        guard let current, !current.stops.isEmpty else {
            return CommuterScreenModel(
                routes: items, showsResetToNearest: reset, autoRouteName: autoRoute, selectedRouteName: nil,
                running: running, hero: nil, rows: [], subtitle: subtitle, offNotice: offNotice, isPartial: false
            )
        }
        // The near stop is searched within the selected route, so a manually picked route keeps its highlight.
        let nearIndex = nearestIn(route: current, context: context)?.index
        let stops = current.stops
        let partial = stops.contains { $0.time == nil }
        let firstMinutes = minutes(stops[0].time ?? "") ?? 0
        let lastMinutes = minutes(stops[stops.count - 1].time ?? "")
        let phase: CommuterPhase
        if !running {
            phase = .off
        } else if context.nowMinutes < firstMinutes {
            phase = .beforeRun
        } else if !partial, context.nowMinutes >= (lastMinutes ?? 0) {
            phase = .finished
        } else {
            phase = .running
        }
        let segment = currentSegment(stops: stops, phase: phase, partial: partial, nowMinutes: context.nowMinutes)
        return CommuterScreenModel(
            routes: items,
            showsResetToNearest: reset,
            autoRouteName: autoRoute,
            selectedRouteName: current.name,
            running: running,
            hero: running ? hero(current: current, phase: phase, nowMinutes: context.nowMinutes, nearIndex: nearIndex) : nil,
            rows: timelineRows(current: current, phase: phase, segment: segment, nearIndex: nearIndex, expanded: selection.expanded),
            subtitle: subtitle,
            offNotice: offNotice,
            isPartial: partial
        )
    }

    private static func currentSegment(stops: [CommuterStop], phase: CommuterPhase, partial: Bool, nowMinutes: Int) -> Int {
        guard phase == .running, !partial else { return -1 }
        for index in 0 ..< stops.count - 1 {
            let start = minutes(stops[index].time ?? "") ?? 0
            let end = minutes(stops[index + 1].time ?? "") ?? 0
            if nowMinutes >= start, nowMinutes < end { return index }
        }
        return -1
    }

    /// Hero stop: the near stop, else the first boarding stop at or after now (before or during service), else stop 0.
    private static func hero(current: CommuterRoute, phase: CommuterPhase, nowMinutes: Int, nearIndex: Int?) -> CommuterHero {
        let stops = current.stops
        let index: Int
        let kind: CommuterHeroKind
        if let nearIndex {
            index = nearIndex
            kind = .near
        } else {
            let upcoming = phase == .running || phase == .beforeRun
                ? stops.indices.first { index in
                    guard let at = minutes(stops[index].time ?? "") else { return false }
                    return isBoarding(current, stops[index]) && at >= nowMinutes
                }
                : nil
            index = upcoming ?? 0
            kind = index == 0 ? .first : .next
        }
        let stop = stops[index]
        let left = minutes(stop.time ?? "").flatMap { at in
            at - nowMinutes >= 0 && phase != .finished ? at - nowMinutes : nil
        }
        return CommuterHero(
            kind: kind, routeName: current.name, routeSummary: current.summary, direction: current.direction,
            phase: phase, minutesLeft: left, stop: stop, terminal: stops[stops.count - 1]
        )
    }

    private static func timelineRows(
        current: CommuterRoute, phase: CommuterPhase, segment: Int, nearIndex: Int?, expanded: Bool
    ) -> [CommuterTimelineRow] {
        let stops = current.stops
        let last = stops.count - 1
        var anchor = nearIndex ?? segment
        if segment >= 0, let nearIndex {
            anchor = min(segment + 1, nearIndex)
        }
        let foldTo = !expanded && anchor > 2 ? anchor - 1 : 0
        var rows: [CommuterTimelineRow] = []
        if foldTo > 0 {
            rows.append(.fold(hiddenCount: foldTo, passed: segment >= 0))
        }
        var previousIsPlain = false
        for index in foldTo ... last {
            let stop = stops[index]
            let passed = phase == .finished || (segment >= 0 && index <= segment)
            let isNear = nearIndex == index
            let dot: CommuterDot = isNear ? .near : passed ? .passed : (stop.isCampus || index == 0) ? .filled : .hollow
            let tag: CommuterStopTag? = stop.isCampus
                ? (current.direction == .toCampus ? .arrival : .departure)
                : (index == 0 ? .departure : nil)
            let hasBus = index == segment
            let traveledBottom = phase == .finished || (segment >= 0 && index < segment)
            let top: CommuterRail = index == 0 ? .hidden : passed ? .done : .brand
            let bottom: CommuterRail = index == last ? .hidden : hasBus ? .split : traveledBottom ? .done : .brand
            rows.append(.stop(CommuterStopRow(
                index: index, stop: stop, isNear: isNear, isPassed: passed, tag: tag, dot: dot,
                railTop: top, railBottom: bottom, hasBus: hasBus, hasSeparator: previousIsPlain && !isNear
            )))
            previousIsPlain = !isNear
        }
        return rows
    }

    static func dayText(_ day: Foundation.Date) -> String {
        let formatter = Foundation.DateFormatter()
        formatter.dateFormat = String(localized: "commuter.date.format")
        formatter.locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "ko")
        formatter.timeZone = timeZone
        return formatter.string(from: day)
    }
}
