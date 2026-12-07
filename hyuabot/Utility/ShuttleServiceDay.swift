//
//  ShuttleServiceDay.swift
//  hyuabot
//
import Foundation

/// Shuttle service-day rules: the day starts at 04:00 Seoul time, so runs after midnight
/// belong to the previous day and sort after 23:59.
extension ShuttleDisplayLogic {
    /// `holiday.type` sent by the server when the shuttle does not run at all that day.
    static let haltHolidayType = "halt"

    private static let serviceDayStartHour = 4

    static func isHalted(holidayType: String?) -> Bool {
        holidayType == haltHolidayType
    }

    /// Start of the shuttle service day in Seoul. Times before 04:00 belong to the previous day.
    static func serviceDate(now: Date, calendar: Calendar = BusDisplayLogic.serviceCalendar) -> Date {
        let shifted = calendar.date(byAdding: .hour, value: -serviceDayStartHour, to: now) ?? now
        return calendar.startOfDay(for: shifted)
    }

    /// Seconds since the start of the service day; times before 04:00 count as +24h.
    static func serviceSeconds(time: String) -> Int? {
        guard let components = timeComponents(time) else { return nil }
        return serviceMinutes(hour: components.hour, minute: components.minute) * 60 + components.second
    }

    static func serviceSeconds(of date: Date, calendar: Calendar = BusDisplayLogic.serviceCalendar) -> Int {
        let components = calendar.dateComponents([.hour, .minute, .second], from: date)
        return serviceMinutes(hour: components.hour ?? 0, minute: components.minute ?? 0) * 60 + (components.second ?? 0)
    }

    /// The absolute departure of a timetable time on the current service day, so a 00:10 run seen
    /// at 23:50 is ten minutes away instead of being pinned to the start of today.
    static func departureDate(time: String, now: Date, calendar: Calendar = BusDisplayLogic.serviceCalendar) -> Date? {
        guard let seconds = serviceSeconds(time: time) else { return nil }
        return calendar.date(byAdding: .second, value: seconds, to: serviceDate(now: now, calendar: calendar))
    }

    /// First and last departure clocks of a service day, ordered with the 04:00 rule so a
    /// 00:30 last run is shown last instead of first.
    static func serviceSpan(times: [String]) -> (first: String, last: String)? {
        let ordered = times.filter { serviceSeconds(time: $0) != nil }
            .sorted { (serviceSeconds(time: $0) ?? 0) < (serviceSeconds(time: $1) ?? 0) }
        guard let first = ordered.first.flatMap(clock(time:)), let last = ordered.last.flatMap(clock(time:)) else { return nil }
        return (first, last)
    }

    /// The next occurrence of a clock time in Seoul: today, or tomorrow once it has passed
    /// (a 00:05 train seen at 23:55 is ten minutes away).
    static func upcomingDate(time: String, now: Date, calendar: Calendar = BusDisplayLogic.serviceCalendar) -> Date? {
        guard let components = timeComponents(time) else { return nil }
        let seconds = components.hour * 3600 + components.minute * 60 + components.second
        guard let today = calendar.date(byAdding: .second, value: seconds, to: calendar.startOfDay(for: now)) else { return nil }
        return today < now ? calendar.date(byAdding: .day, value: 1, to: today) : today
    }

    /// Departures that have not left yet, ordered by service-day time. With `includesCurrentMinute`,
    /// a run due in the current minute stays listed.
    static func upcoming<Item>(
        _ items: [Item],
        now: Date,
        includesCurrentMinute: Bool = false,
        calendar: Calendar = BusDisplayLogic.serviceCalendar,
        time: (Item) -> String
    ) -> [Item] {
        let nowSeconds = serviceSeconds(of: now, calendar: calendar)
        let upcoming = items.compactMap { item -> (seconds: Int, item: Item)? in
            guard let seconds = serviceSeconds(time: time(item)) else { return nil }
            let isUpcoming = includesCurrentMinute ? seconds / 60 >= nowSeconds / 60 : seconds > nowSeconds
            return isUpcoming ? (seconds, item) : nil
        }
        // Stable order for runs that share a departure time.
        return upcoming.enumerated().sorted { lhs, rhs in
            lhs.element.seconds == rhs.element.seconds ? lhs.offset < rhs.offset : lhs.element.seconds < rhs.element.seconds
        }.map(\.element.item)
    }
}
