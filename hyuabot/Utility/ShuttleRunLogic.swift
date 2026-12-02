//
//  ShuttleRunLogic.swift
//  hyuabot
//
import Foundation

/// Rules for which shuttle runs are listed, shared by the timetable and realtime screens.
extension ShuttleDisplayLogic {
    /// The server repeats weekend runs, so one departure per (day type, time) is kept,
    /// ordered by service-day minutes (times before 04:00 sort after 23:59).
    static func dedupedTimetable<Item>(
        _ items: [Item],
        isWeekday: (Item) -> Bool,
        time: (Item) -> String
    ) -> [Item] {
        var seen = Set<String>()
        let unique = items.filter { item in
            let key = "\(isWeekday(item))|\(clock(time: time(item)) ?? time(item))"
            return seen.insert(key).inserted
        }
        return unique.enumerated().sorted { lhs, rhs in
            let lhsMinutes = serviceMinutes(time: time(lhs.element)) ?? Int.max
            let rhsMinutes = serviceMinutes(time: time(rhs.element)) ?? Int.max
            return lhsMinutes == rhsMinutes ? lhs.offset < rhs.offset : lhsMinutes < rhsMinutes
        }.map(\.element)
    }

    /// A run that ends at the boarding stop cannot be boarded there (for example a
    /// shuttlecock-bound run seen from the shuttlecock inbound stop), so it is hidden.
    static func isBoardable(stopID: String, routeStops: [String]) -> Bool {
        !(routeStops.count > 1 && routeStops.last == stopID)
    }
}
