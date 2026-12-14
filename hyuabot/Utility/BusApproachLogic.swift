//
//  BusApproachLogic.swift
//  hyuabot
//
//  The "버스 위치" sheet: which upstream stops to show, in what order, and how each row reads.
//  The server lists stops nearest-first without the user's stop; element i is i + 1 stops before it.
//

import Foundation

struct BusApproachVehicleInput: Equatable {
    let seats: Int?
}

struct BusApproachStationInput: Equatable {
    /// Station order on the route. Names repeat on loop routes, so this is the identity.
    let sequence: Int
    let name: String
    let vehicles: [BusApproachVehicleInput]
}

/// "3전" and a detail: "22석" when one bus's seats are known (`isFull` for the 0-seat style), or "2대" for several buses.
struct BusApproachTrailing: Equatable {
    let stops: String
    let detail: String?
    let isFull: Bool
}

struct BusApproachRowModel: Equatable {
    enum Identity: Hashable {
        case station(sequence: Int)
        /// A run of omitted stops, keyed by its farthest stop.
        case collapsed(firstSequence: Int)
        case currentStop
    }

    enum Kind: Equatable {
        case stop
        /// `vehicles` buses at the stop; with two or more, `seats` is `.unknown` (which bus's seats would be ambiguous).
        case bus(stopsBefore: Int, seats: BusArrivalRowModel.Seats, vehicles: Int = 1)
        /// Two or more consecutive stops without a bus, shown as one "⋮" row.
        case collapsed(count: Int)
        case currentStop

        var isCollapsed: Bool {
            if case .collapsed = self { return true }
            return false
        }
    }

    let id: Identity
    let name: String
    let kind: Kind

    /// "(미정차)" / "(경유)" stops are drawn in gray; a bus there still gets its marker.
    var isNonStop: Bool { BusApproachLogic.isNonStop(name) }
}

struct BusApproachLayout: Equatable {
    /// Farthest stop first; the user's stop is the last row.
    let rows: [BusApproachRowModel]
    let hasVehicles: Bool
}

enum BusApproachLogic {
    static let refreshInterval: TimeInterval = 30
    /// A list older than this (every refetch since has failed) is replaced by the error state.
    static let staleAfter: TimeInterval = 90

    /// How many of the nearest-first stations to consider: up to the stop just beyond the second-nearest bus
    /// (or all when fewer). Without buses, only the stop right before the user's.
    static func windowCount(_ stations: [BusApproachStationInput]) -> Int {
        let busIndexes = stations.enumerated().flatMap { index, station in
            Array(repeating: index, count: station.vehicles.count)
        }
        let cutOff = busIndexes.count >= 2 ? busIndexes[1] + 2 : (busIndexes.first.map { $0 + 2 } ?? 1)
        return min(stations.count, cutOff)
    }

    /// The error state shows when nothing has loaded yet or the last good list is stale.
    static func showsError(loadedAt: Foundation.Date?, now: Foundation.Date) -> Bool {
        guard let loadedAt else { return true }
        return now.timeIntervalSince(loadedAt) > staleAfter
    }

    /// A realtime arrival row opens the sheet when its route ID is known and the bus is still on the way.
    static func opensApproach(_ row: BusArrivalRowModel) -> Bool {
        guard row.isRealtime, row.routeID != nil, case let .stopsBefore(stops) = row.primary else { return false }
        return stops > 0
    }

    /// Nil when the server had no approach list (shown as the error state).
    static func layout(stations: [BusApproachStationInput]?, stopName: String) -> BusApproachLayout? {
        guard let stations else { return nil }
        let shown = Array(stations.prefix(windowCount(stations)))
        let rows = displayRows(shown).reversed() + [BusApproachRowModel(id: .currentStop, name: stopName, kind: .currentStop)]
        return BusApproachLayout(rows: Array(rows), hasVehicles: shown.contains { !$0.vehicles.isEmpty })
    }

    /// Nearest-first rows for the window. Kept: the stop right before the user's (index 0), every stop with a bus,
    /// and the stop on each side of a bus. Between kept stops, a run of two or more stops becomes one collapsed row
    /// and a run of one stays a normal stop row; a run past the farthest kept stop is dropped.
    /// Counts keep the real index, so a bus at index i still reads "i + 1전".
    static func displayRows(_ shown: [BusApproachStationInput]) -> [BusApproachRowModel] {
        var kept: Set<Int> = [0]
        for (index, station) in shown.enumerated() where !station.vehicles.isEmpty {
            kept.formUnion([index - 1, index, index + 1])
        }
        var rows: [BusApproachRowModel] = []
        var run: [(index: Int, station: BusApproachStationInput)] = []
        func flush() {
            if run.count >= 2, let farthest = run.last {
                rows.append(BusApproachRowModel(
                    id: .collapsed(firstSequence: farthest.station.sequence), name: "", kind: .collapsed(count: run.count)
                ))
            } else {
                rows += run.map { stationRow($0.station, index: $0.index) }
            }
            run = []
        }
        for (index, station) in shown.enumerated() {
            if kept.contains(index) {
                flush()
                rows.append(stationRow(station, index: index))
            } else {
                run.append((index, station))
            }
        }
        return rows
    }

    private static func stationRow(_ station: BusApproachStationInput, index: Int) -> BusApproachRowModel {
        BusApproachRowModel(id: .station(sequence: station.sequence), name: station.name, kind: kind(station, index: index))
    }

    /// Stops the bus passes without stopping: "경기테크노파크(미정차)", "협성연립삼거리(경유)".
    static func isNonStop(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasSuffix("(미정차)") || trimmed.hasSuffix("(경유)")
    }

    private static func kind(_ station: BusApproachStationInput, index: Int) -> BusApproachRowModel.Kind {
        guard let vehicle = station.vehicles.first else { return .stop }
        let count = station.vehicles.count
        return .bus(stopsBefore: index + 1, seats: count > 1 ? .unknown : seats(vehicle.seats), vehicles: count)
    }

    /// Same mapping as the arrival rows: unknown (nil or negative) hides, 0 is full.
    static func seats(_ count: Int?) -> BusArrivalRowModel.Seats {
        guard let count, count >= 0 else { return .unknown }
        return count == 0 ? .full : .available(count)
    }

    /// "N정류장 전", the same wording as the arrival rows' VoiceOver text.
    static func stopsBeforeText(_ count: Int) -> String {
        String(format: String(localized: "bus.realtime.stops_before.%lld"), count)
    }

    /// "M대" for several buses at one stop.
    static func vehiclesText(_ count: Int) -> String {
        String(format: String(localized: "bus.approach.vehicles"), count)
    }

    /// "N전" (the arrival rows' short form) with " · M대" for several buses, else " · 22석" when the seat count is known.
    static func trailingParts(_ row: BusApproachRowModel) -> BusApproachTrailing? {
        guard case let .bus(stopsBefore, seats, vehicles) = row.kind else { return nil }
        let stops = String(format: String(localized: "bus.c.stops_before"), stopsBefore)
        if vehicles > 1 {
            return BusApproachTrailing(stops: stops, detail: vehiclesText(vehicles), isFull: false)
        }
        switch seats {
        case let .available(count):
            return BusApproachTrailing(stops: stops, detail: String(format: String(localized: "bus.c.seats"), count), isFull: false)
        case .full:
            return BusApproachTrailing(stops: stops, detail: String(format: String(localized: "bus.c.seats"), 0), isFull: true)
        case .unknown:
            return BusApproachTrailing(stops: stops, detail: nil, isFull: false)
        }
    }

    /// One VoiceOver element per row: "{name}, 버스, {n}정류장 전[, 잔여 M석 | , M대]" / "{name}, 이 정류장" / "정류장 N개 생략".
    static func accessibilityText(_ row: BusApproachRowModel) -> String {
        switch row.kind {
        case .stop:
            return row.name
        case let .collapsed(count):
            return String(format: String(localized: "bus.approach.collapsed_a11y"), count)
        case .currentStop:
            return String(format: String(localized: "bus.approach.current_a11y"), row.name)
        case let .bus(stopsBefore, seats, vehicles):
            var text = String(format: String(localized: "bus.approach.row_a11y"), row.name) + ", " + stopsBeforeText(stopsBefore)
            if vehicles > 1 { return text + ", " + vehiclesText(vehicles) }
            switch seats {
            case let .available(count): text += ", " + String(format: String(localized: "bus.realtime.seats_left.%lld"), count)
            case .full: text += ", " + String(format: String(localized: "bus.realtime.seats_left.%lld"), 0)
            case .unknown: break
            }
            return text
        }
    }
}
