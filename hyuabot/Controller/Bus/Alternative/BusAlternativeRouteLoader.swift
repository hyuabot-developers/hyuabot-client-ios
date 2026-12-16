//
//  BusAlternativeRouteLoader.swift
//  hyuabot
//

import Api
import Foundation

/// Fetches what a scenario needs (BusAlternativeRouteQuery) and turns it into minutes-from-now data for the planner.
enum BusAlternativeRouteLoader {
    static let shuttleTripLimit: Int32 = 40
    static let subwayLimit: Int32 = 10
    static let busLimit: Int32 = 8

    static func fetch(
        _ scenario: BusAlternativeScenario, language: String, now: Foundation.Date = .now
    ) async -> [BusAlternativeOption]? {
        let request = BusAlternativeRoute.request(for: scenario)
        let query = BusAlternativeRouteQuery(
            shuttleStops: request.shuttleStops.map {
                ShuttleStopInput(name: $0, limit: ShuttleLimitInput(order: .some(shuttleTripLimit)))
            },
            after: .some(clockString(now)),
            date: .some(ShuttleDisplayLogic.timetableQueryDateString(ShuttleDisplayLogic.serviceDate(now: now))),
            subwayLanguage: language,
            subwayKeys: request.subwayKeys.map {
                SubwayStationInput(
                    stationID: $0.station, direction: [$0.direction], weekdays: [weekday(now)], limit: .some(subwayLimit)
                )
            },
            busInput: request.bus.map {
                BusRouteStopInput(
                    route: $0.route,
                    stop: $0.stop,
                    destinationStops: $0.destinations.isEmpty ? .none : .some($0.destinations),
                    limit: .some(busLimit)
                )
            }
        )
        guard let response = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly),
              let data = response.data else { return nil }
        return BusAlternativeRoute.options(for: scenario, snapshot: snapshot(from: data, now: now))
    }

    static func snapshot(from data: BusAlternativeRouteQuery.Data, now: Foundation.Date) -> BusAlternativeSnapshot {
        let nowMinute = minuteOfDay(now)
        var snapshot = BusAlternativeSnapshot()
        for stop in data.shuttle.stops {
            snapshot.shuttle[stop.name] = stop.timetable.order.map { entry in
                var stops: [String: Int] = [:]
                for arrival in entry.stops {
                    if let minutes = minutesFromNow(clock: arrival.time, nowMinute: nowMinute) {
                        stops[arrival.stop] = minutes
                    }
                }
                return BusAlternativeSnapshot.ShuttleTrip(stops: stops)
            }
        }
        for station in data.subway {
            snapshot.stationMinutes[station.stationID] = station.minutes
            for group in station.arrival {
                snapshot.subway[BusAlternativeSnapshot.subwayKey(station.stationID, group.direction)] = group.entries.map { entry in
                    BusAlternativeSnapshot.SubwayDeparture(
                        minutes: entry.minutes, terminalID: entry.terminal.stationID, isRealtime: entry.isRealtime
                    )
                }
            }
        }
        for routeStop in data.bus {
            guard let route = Int32(exactly: routeStop.route.seq), let stop = Int32(exactly: routeStop.stop.seq) else { continue }
            snapshot.bus[BusAlternativeSnapshot.busKey(route: route, stop: stop), default: []] += routeStop.arrival.compactMap {
                busDeparture($0, stopOffset: routeStop.minutes, nowMinute: nowMinute)
            }
        }
        return snapshot
    }

    private static func busDeparture(
        _ arrival: BusAlternativeRouteQuery.Data.Bus.Arrival, stopOffset: Int, nowMinute: Int
    ) -> BusAlternativeSnapshot.BusDeparture? {
        let minutes: Int? = if arrival.isRealtime, let live = arrival.minutes {
            live
        } else if let arrivalTime = arrival.arrivalTime {
            minutesFromNow(clock: arrivalTime, nowMinute: nowMinute)
        } else if let time = arrival.time {
            // `time` leaves the start of the route; add the ride to this stop before checking it is still ahead.
            minutesFromNow(clock: time, nowMinute: nowMinute, offset: stopOffset)
        } else {
            nil
        }
        guard let minutes, minutes >= 0 else { return nil }
        var travel: [Int32: Int] = [:]
        for item in arrival.destinationTravelMinutes {
            if let id = Int32(exactly: item.destinationStopId) {
                travel[id] = item.minutes
            }
        }
        return BusAlternativeSnapshot.BusDeparture(minutes: minutes, isRealtime: arrival.isRealtime, travel: travel)
    }

    /// "HH:mm[:ss]" (hours may run past 24) plus `offset` minutes, as minutes from `nowMinute`. The difference is
    /// wrapped into a day starting 4 h back, so times from the last 4 h are dropped and the rest are the next occurrence.
    static func minutesFromNow(clock: String, nowMinute: Int, offset: Int = 0) -> Int? {
        let parts = clock.split(separator: ":")
        guard parts.count >= 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        let raw = hour * 60 + minute + offset - nowMinute
        let diff = ((raw + 240) % 1440 + 1440) % 1440 - 240
        return diff >= 0 ? diff : nil
    }

    private static var seoulCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return calendar
    }

    static func minuteOfDay(_ date: Foundation.Date) -> Int {
        let components = seoulCalendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    private static func clockString(_ date: Foundation.Date) -> String {
        let minute = minuteOfDay(date)
        return String(format: "%02d:%02d:00", minute / 60, minute % 60)
    }

    private static func weekday(_ date: Foundation.Date) -> String {
        let weekday = seoulCalendar.component(.weekday, from: date)
        return weekday == 1 || weekday == 7 ? "weekends" : "weekdays"
    }
}
