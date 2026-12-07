//
//  CommuterBusLogic.swift
//  hyuabot
//

import Api
import CoreGraphics
import Foundation

enum CommuterDirection: String, CaseIterable, Equatable { case toCampus, fromCampus }

struct CommuterStop: Equatable {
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
    var holidayType: String?
    var userLocation: ShuttleGeoCoordinate?
}

/// `routeName == nil` means the automatic (nearest stop) route. A route also fixes the direction.
struct CommuterSelection: Equatable {
    var routeName: String?
    var expanded: Bool

    init(routeName: String? = nil, expanded: Bool = false) {
        self.routeName = routeName
        self.expanded = expanded
    }

    static let auto = CommuterSelection()
}

/// `departed`: a from-campus route has already left campus and can no longer be boarded.
enum CommuterPhase: Equatable { case off, beforeRun, finished, running, departed }

/// One capsule segment of the route row (CommuterScreen.kt RouteSegments).
struct CommuterRouteItem: Equatable {
    let name: String
    let summary: String
    let direction: CommuterDirection
    let isSelected: Bool
}

enum CommuterClockAction: Equatable { case tick(nowMinutes: Int), reloadContext }

enum CommuterHeroKind: Equatable { case near, next, first }

/// The hero card: the boarding stop near me (else the next or first one) and the route's terminal.
/// `minutesLeft` is nil once the stop's time has passed or is unknown.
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
    /// `.split`: passed colour above the bus marker, brand colour below it.
    let railBottom: CommuterRail
    /// The bus of the current segment is between this stop and the next one.
    let hasBus: Bool
    /// A divider above the body: only when the previous row is a plain stop and this row is not the near stop.
    let hasSeparator: Bool
}

enum CommuterTimelineRow: Equatable {
    /// Earlier stops folded away. The dashed rail uses the passed colour once the bus has gone by.
    case fold(hiddenCount: Int, passed: Bool)
    case stop(CommuterStopRow)
}

/// For the Campus tab hero: nil on days without service.
struct CommuterRouteSummary: Equatable {
    let routeName: String
    let phase: CommuterPhase
}

struct CommuterScreenModel: Equatable {
    let routes: [CommuterRouteItem]
    let showsResetToNearest: Bool
    let autoRouteName: String?
    let selectedRouteName: String?
    /// A weekday in semester. When false there is no hero and no bus marker, only the route map.
    let running: Bool
    let hero: CommuterHero?
    let rows: [CommuterTimelineRow]

    var summary: CommuterRouteSummary? {
        hero.map { CommuterRouteSummary(routeName: $0.routeName, phase: $0.phase) }
    }

    var selectedDirection: CommuterDirection {
        routes.first(where: \.isSelected)?.direction ?? .toCampus
    }

    var hasUnknownTimes: Bool {
        rows.contains { if case .stop(let row) = $0 { row.stop.time == nil } else { false } }
    }
}

enum CommuterBusLogic {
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

    /// Partial to-campus routes count as finished this long after their last known time.
    static let partialFinishMarginMinutes = 90
    /// How long a from-campus route shows "이미 출발" after it leaves campus, before it counts as finished.
    static let departedWindowMinutes = 30
    static let noonMinutes = 720

    private struct NearestStop {
        let routeName: String
        let index: Int
        let meters: Double
    }

    static func autoDirection(nowMinutes: Int) -> CommuterDirection {
        nowMinutes < noonMinutes ? .toCampus : .fromCampus
    }

    private static func isBoarding(_ route: CommuterRoute, _ stop: CommuterStop) -> Bool {
        route.direction == .toCampus ? !stop.isCampus : stop.isCampus
    }

    /// The nearest boarding stop on one route. A to-campus route leaves out its destination (the last stop).
    private static func nearestIn(_ route: CommuterRoute, context: CommuterServiceContext) -> NearestStop? {
        guard let location = context.userLocation else { return nil }
        var near: NearestStop?
        for (index, stop) in route.stops.enumerated() {
            let destination = route.direction == .toCampus && index == route.stops.count - 1
            guard !destination, isBoarding(route, stop), stop.hasCoordinate else { continue }
            let distance = meters(from: location, to: ShuttleGeoCoordinate(latitude: stop.latitude, longitude: stop.longitude))
            if near == nil || distance < (near?.meters ?? .infinity) {
                near = NearestStop(routeName: route.name, index: index, meters: distance)
            }
        }
        return near
    }

    /// The nearest boarding stop over every route of a direction: picks the automatic route.
    private static func nearestStop(
        routes: [CommuterRoute], context: CommuterServiceContext, direction: CommuterDirection
    ) -> NearestStop? {
        routes.filter { $0.direction == direction }
            .compactMap { nearestIn($0, context: context) }
            .min { $0.meters < $1.meters }
    }

    /// The route with my nearest boarding stop in a direction, else that direction's first route.
    static func routeFor(routes: [CommuterRoute], context: CommuterServiceContext, direction: CommuterDirection) -> String? {
        nearestStop(routes: routes, context: context, direction: direction)?.routeName
            ?? routes.first(where: { $0.direction == direction })?.name
    }

    static func makeModel(routes: [CommuterRoute], context: CommuterServiceContext, selection: CommuterSelection) -> CommuterScreenModel {
        let weekday = calendar.component(.weekday, from: context.date)
        let weekend = weekday == 1 || weekday == 7 || context.holidayType == "weekends"
        let semester = context.periodType == "semester"
        let running = semester && !weekend && context.holidayType != "halt"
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
                running: running, hero: nil, rows: []
            )
        }
        // On first open the near stop comes from every route; after a pick it is the nearest one on that route.
        let nearHere = nearestIn(current, context: context)
        let (hero, rows) = timeline(current: current, context: context, selection: selection, running: running, nearIndex: nearHere?.index)
        return CommuterScreenModel(
            routes: items, showsResetToNearest: reset, autoRouteName: autoRoute, selectedRouteName: current.name,
            running: running, hero: hero, rows: rows
        )
    }

    private static func currentSegment(stops: [CommuterStop], phase: CommuterPhase, partial: Bool, nowMinutes: Int) -> Int {
        guard phase == .running || phase == .departed, !partial else { return -1 }
        for index in 0 ..< stops.count - 1 {
            let start = minutes(stops[index].time ?? "") ?? 0
            let end = minutes(stops[index + 1].time ?? "") ?? 0
            if nowMinutes >= start, nowMinutes < end { return index }
        }
        return -1
    }

    private static func lastKnownMinutes(_ stops: [CommuterStop]) -> Int? {
        stops.compactMap { $0.time.flatMap(minutes) }.max()
    }

    private static func routePhase(
        of route: CommuterRoute, nowMinutes now: Int, running: Bool
    ) -> CommuterPhase {
        let stops = route.stops
        let partial = stops.contains { $0.time == nil }
        let firstMinutes = minutes(stops[0].time ?? "") ?? 0
        let lastMinutes = minutes(stops[stops.count - 1].time ?? "")
        let fromCampus = route.direction == .fromCampus
        // From campus: the last departure among the campus boarding stops. Unknown times mean no departure moment.
        let leaves = fromCampus ? lastKnownMinutes(stops.filter { isBoarding(route, $0) }) : nil
        // To campus with no time at all: the end is unknown, so it stays running.
        let lastKnown = partial && !fromCampus ? lastKnownMinutes(stops) : nil
        if !running { return .off }
        if now < firstMinutes { return .beforeRun }
        if !partial, now >= (lastMinutes ?? 0) { return .finished }
        if let leaves, now >= leaves + departedWindowMinutes { return .finished }
        if let leaves, now >= leaves { return .departed }
        if let lastKnown, now >= lastKnown + partialFinishMarginMinutes { return .finished }
        return .running
    }

    private static func timeline(
        current: CommuterRoute, context: CommuterServiceContext, selection: CommuterSelection,
        running: Bool, nearIndex: Int?
    ) -> (CommuterHero?, [CommuterTimelineRow]) {
        let partial = current.stops.contains { $0.time == nil }
        let phase = routePhase(of: current, nowMinutes: context.nowMinutes, running: running)
        let segment = currentSegment(stops: current.stops, phase: phase, partial: partial, nowMinutes: context.nowMinutes)
        let hero = running ? makeHero(current: current, phase: phase, now: context.nowMinutes, nearIndex: nearIndex) : nil
        let rows = timelineRows(current: current, phase: phase, segment: segment, nearIndex: nearIndex, expanded: selection.expanded)
        return (hero, rows)
    }

    /// Hero stop: near me, else the first boarding stop from now (before or while running), else the first stop.
    private static func makeHero(current: CommuterRoute, phase: CommuterPhase, now: Int, nearIndex: Int?) -> CommuterHero {
        let stops = current.stops
        let index: Int
        let kind: CommuterHeroKind
        if let nearIndex {
            index = nearIndex
            kind = .near
        } else {
            var next = -1
            if phase == .running || phase == .beforeRun {
                next = stops.indices.first { candidate in
                    guard let at = minutes(stops[candidate].time ?? "") else { return false }
                    return isBoarding(current, stops[candidate]) && at >= now
                } ?? -1
            }
            index = max(next, 0)
            kind = index == 0 ? .first : .next
        }
        let stop = stops[index]
        let at = minutes(stop.time ?? "")
        let left: Int? = if let at, at - now >= 0, phase != .finished, phase != .departed { at - now } else { nil }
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
        if segment >= 0, let nearIndex { anchor = min(segment + 1, nearIndex) }
        let foldTo = !expanded && anchor > 2 ? anchor - 1 : 0
        var rows: [CommuterTimelineRow] = []
        if foldTo > 0 { rows.append(.fold(hiddenCount: foldTo, passed: segment >= 0)) }
        var previousIsPlain = false
        for index in foldTo ... last {
            let stop = stops[index]
            // Once a from-campus bus has left, its campus boarding stops are passed even without later times.
            let departedHere = phase == .departed && isBoarding(current, stop)
            let passed = phase == .finished || departedHere || (segment >= 0 && index <= segment)
            // A stop the bus has left is not highlighted as near: it can no longer be boarded.
            let isNear = nearIndex == index && !departedHere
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
}
