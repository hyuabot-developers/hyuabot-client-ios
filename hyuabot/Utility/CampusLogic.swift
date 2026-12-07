//
//  CampusLogic.swift
//  hyuabot
//
//  Android CampusLogic.kt / CampusViewModel.kt: what the Campus tab draws in place of the hero,
//  the upcoming-events card and the fourth tool tile.
//

import Foundation

/// The event badge: ongoing (today is within the event) or D-n until it starts.
enum CampusEventBadge: Equatable {
    case ongoing
    case days(Int)
}

/// A calendar event as the Campus tab reads it. Dates are `yyyy-MM-dd` in Asia/Seoul.
struct CampusEventSource: Equatable {
    let id: Int
    let title: String
    let categoryName: String
    let start: String
    let end: String
}

struct CampusEvent: Equatable {
    let id: Int
    let title: String
    let category: String
    /// `yyyy-MM-dd`.
    let start: String
    let end: String
    let badge: CampusEventBadge

    /// `분류 · M.dd` or `분류 · M.dd – M.dd`, with no weekday.
    var meta: String {
        CalendarLayoutLogic.metaText(categoryName: category, start: start, end: end, locale: Locale.current)
    }

    /// `M.dd` of the start day (the folded hero rows).
    var monthDay: String {
        let parts = start.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), let day = Int(parts[2]) else { return start }
        return String(format: "%d.%02d", month, day)
    }

    var startDay: Int {
        start.split(separator: "-").last.flatMap { Int($0) } ?? 0
    }

    var startDate: Foundation.Date? {
        CampusLogic.dayFormatter.date(from: start)
    }
}

/// The commuter hero: the departure near me (or the route's first stop) and the terminal arrival.
struct CampusCommuterHero: Equatable {
    let routeName: String
    let routeSummary: String
    let running: Bool
    let departTime: String
    let departStop: String
    let arriveTime: String
    let arriveStop: String
    /// A from-campus bus that has already left: the hero stays but shows it cannot be boarded.
    var departed = false
}

enum CampusHero: Equatable {
    case loading
    case failed
    case commuter(CampusCommuterHero)
    /// The first event in large type; the rest (up to 2) are folded rows.
    case events(first: CampusEvent, rest: [CampusEvent])
    case none
}

enum CampusCommuterLoad: Equatable { case loading, failed, ready }

enum CampusTool: String, Equatable {
    case map, readingRoom, contact, commuterBus, calendar
}

/// Everything the Campus tab draws.
struct CampusScreenState: Equatable {
    var campusID: Int = CampusLogic.ericaCampusID
    var hero: CampusHero = .loading
    var events: [CampusEvent] = []
    var showsEventCard = false

    var hasCommuter: Bool {
        CampusLogic.hasCommuter(campusID: campusID)
    }

    var tools: [CampusTool] {
        CampusLogic.tools(hasEvents: !events.isEmpty, hasCommuter: hasCommuter)
    }
}

enum CampusLogic {
    static let ericaCampusID = 2
    static let eventLimit = 3
    static let twoColumnFontScale: CGFloat = 1.3
    static let placeholder = "—"

    static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = CommuterBusLogic.timeZone
        return formatter
    }()

    /// Only Seoul (1) has no commuter bus. No stored value (0) or anything else means ERICA.
    static func hasCommuter(campusID: Int) -> Bool {
        campusID != 1
    }

    /// Four tool columns, or two at a font scale of 1.3 and above.
    static func toolColumns(fontScale: CGFloat) -> Int {
        fontScale >= twoColumnFontScale ? 2 : 4
    }

    /// Map, reading room, contacts, then the commuter bus when there are events on a commuter campus
    /// (the hero or the events card already opens the calendar), else the calendar.
    static func tools(hasEvents: Bool, hasCommuter: Bool) -> [CampusTool] {
        [.map, .readingRoom, .contact] + [hasEvents && hasCommuter ? .commuterBus : .calendar]
    }

    /// Events from today on (ongoing included), by start then id, the first three.
    static func upcomingEvents(_ events: [CampusEventSource], today: String) -> [CampusEvent] {
        events.filter { $0.end >= today }
            .sorted { $0.start == $1.start ? $0.id < $1.id : $0.start < $1.start }
            .prefix(eventLimit)
            .map { event in
                CampusEvent(
                    id: event.id, title: event.title, category: event.categoryName,
                    start: event.start, end: event.end, badge: badge(start: event.start, end: event.end, today: today)
                )
            }
    }

    static func badge(start: String, end: String, today: String) -> CampusEventBadge {
        guard start > today, let startDate = dayFormatter.date(from: start), let todayDate = dayFormatter.date(from: today) else {
            return .ongoing
        }
        return .days(CommuterBusLogic.calendar.dateComponents([.day], from: todayDate, to: startDate).day ?? 0)
    }

    /// The route picked by location (else the direction's first route): its departure and arrival.
    /// The departure stop is the nearest boarding stop when there is a location, else the route's first stop.
    /// Nil when there is no service today or both directions are finished, so the events hero takes over.
    static func commuterHero(routes: [CommuterRoute], context: CommuterServiceContext) -> CampusCommuterHero? {
        var model = CommuterBusLogic.makeModel(routes: routes, context: context, selection: .auto)
        guard var summary = model.summary, summary.phase != .off else { return nil }
        if summary.phase == .finished {
            // The automatic direction's last bus is done (to campus after 9 AM, say): try the other direction.
            let other: CommuterDirection = model.selectedDirection == .toCampus ? .fromCampus : .toCampus
            guard let name = CommuterBusLogic.routeFor(routes: routes, context: context, direction: other) else { return nil }
            model = CommuterBusLogic.makeModel(routes: routes, context: context, selection: CommuterSelection(routeName: name))
            guard let next = model.summary, next.phase != .off, next.phase != .finished else { return nil }
            summary = next
        }
        guard let route = routes.first(where: { $0.name == summary.routeName && $0.direction == model.selectedDirection }),
              let first = route.stops.first, let last = route.stops.last else { return nil }
        let depart = nearestBoarding(route, location: context.userLocation) ?? first
        return CampusCommuterHero(
            routeName: route.name,
            routeSummary: route.summary,
            running: summary.phase == .running,
            departTime: depart.time ?? placeholder,
            departStop: depart.name,
            arriveTime: last.time ?? placeholder,
            arriveStop: last.name,
            departed: summary.phase == .departed
        )
    }

    private static func nearestBoarding(_ route: CommuterRoute, location: ShuttleGeoCoordinate?) -> CommuterStop? {
        guard let location else { return nil }
        return route.stops
            .filter { !$0.isCampus && $0.hasCoordinate }
            .min {
                CommuterBusLogic.meters(from: location, to: ShuttleGeoCoordinate(latitude: $0.latitude, longitude: $0.longitude))
                    < CommuterBusLogic.meters(from: location, to: ShuttleGeoCoordinate(latitude: $1.latitude, longitude: $1.longitude))
            }
    }

    static func hero(
        hasCommuter: Bool, commuterLoad: CampusCommuterLoad, commuter: CampusCommuterHero?, events: [CampusEvent]
    ) -> CampusHero {
        if hasCommuter {
            switch commuterLoad {
            case .loading: return .loading
            case .failed: return .failed
            case .ready: if let commuter { return .commuter(commuter) }
            }
        }
        guard let first = events.first else { return .none }
        return .events(first: first, rest: Array(events.dropFirst()))
    }

    /// The upcoming-events card shows only on a commuter campus when the hero is not the events hero.
    static func showsEventCard(hero: CampusHero, hasCommuter: Bool, events: [CampusEvent]) -> Bool {
        guard hasCommuter, !events.isEmpty else { return false }
        if case .events = hero { return false }
        return true
    }

    /// The whole board for one minute.
    static func state(
        campusID: Int, events stored: [CampusEventSource], commuterLoad: CampusCommuterLoad,
        routes: [CommuterRoute], context: CommuterServiceContext?, now: Foundation.Date
    ) -> CampusScreenState {
        let hasCommuter = hasCommuter(campusID: campusID)
        let today = CommuterBusLogic.queryDateString(now)
        let events = upcomingEvents(stored, today: today)
        var commuter: CampusCommuterHero?
        if hasCommuter, var context {
            context.date = now
            context.nowMinutes = CommuterBusLogic.minutesOfDay(now)
            commuter = commuterHero(routes: routes, context: context)
        }
        let resolved = hero(hasCommuter: hasCommuter, commuterLoad: commuterLoad, commuter: commuter, events: events)
        return CampusScreenState(
            campusID: campusID, hero: resolved, events: events,
            showsEventCard: showsEventCard(hero: resolved, hasCommuter: hasCommuter, events: events)
        )
    }
}
