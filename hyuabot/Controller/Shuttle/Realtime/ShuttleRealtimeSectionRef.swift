//
//  ShuttleRealtimeSectionRef.swift
//  hyuabot
//

import Api

/// One direction card on the realtime screen: a boarding stop and the index of its direction
/// (`ShuttleDisplayLogic.destinationKey(stopID:section:)` order). A stop tab shows every card of its stop;
/// other tabs can mix cards from several stops.
struct ShuttleRealtimeSectionRef: Equatable {
    typealias Entry = ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry

    let stop: ShuttleStopEnum
    let section: Int

    /// Every direction card of a stop, in card order.
    static func sections(of stop: ShuttleStopEnum) -> [ShuttleRealtimeSectionRef] {
        let count = switch stop {
        case .dormiotryOut, .shuttlecockOut, .station: 3
        case .terminal, .jungangStation, .shuttlecockIn: 1
        }
        return (0 ..< count).map { ShuttleRealtimeSectionRef(stop: stop, section: $0) }
    }

    var stopKey: String {
        ShuttleDisplayLogic.stopKey(stop)
    }

    /// The API destination value of this card: STATION, TERMINAL, JUNGANG or CAMPUS.
    var destinationKey: String? {
        ShuttleDisplayLogic.destinationKey(stopID: stopKey, section: section)
    }

    /// The "… 방면" card title.
    var titleKey: String.LocalizationValue {
        switch destinationKey {
        case "STATION": "shuttle.desination.subway"
        case "TERMINAL": "shuttle.desination.terminal"
        case "JUNGANG": "shuttle.desination.jungang_station"
        default: "shuttle.desination.dormitory"
        }
    }

    /// Rows shown at most: 7 on the cards that run back to campus from terminal, Jungang and the shuttlecock
    /// (inbound) stops, otherwise 3.
    var rowLimit: Int {
        destinationKey == "CAMPUS" && stop != .station ? 7 : 3
    }

    var skeletonRowCount: Int {
        switch stop {
        case .terminal, .jungangStation, .shuttlecockIn: 4
        default: section == 0 ? 3 : 2
        }
    }

    /// Only the campus departures show the transfer panel under an expanded row.
    var transferDestination: ShuttleTransferDestination? {
        guard stop == .dormiotryOut || stop == .shuttlecockOut else { return nil }
        return switch destinationKey {
        case "STATION": .station
        case "TERMINAL": .terminal
        case "JUNGANG": .jungangStation
        default: nil
        }
    }

    var busAlternativeKey: String {
        switch (stop, section) {
        case (.dormiotryOut, 0): "dormitory_station"
        case (.dormiotryOut, 1): "dormitory_terminal"
        case (.dormiotryOut, 2): "dormitory_jungang"
        case (.shuttlecockOut, 0): "shuttlecock_station"
        case (.shuttlecockOut, 1): "shuttlecock_terminal"
        case (.shuttlecockOut, 2): "shuttlecock_jungang"
        case (.station, 0): "station_dormitory"
        case (.terminal, 0): "terminal_dormitory"
        case (.jungangStation, 0): "jungang_dormitory"
        default: ""
        }
    }

    /// The upcoming departures of this card from the shared realtime data.
    @MainActor var entries: [Entry] {
        let data = ShuttleRealtimeData.shared
        return switch (stop, section) {
        case (.dormiotryOut, 0): data.shuttleDormitoryToStationData.value
        case (.dormiotryOut, 1): data.shuttleDormitoryToTerminalData.value
        case (.dormiotryOut, 2): data.shuttleDormitoryToJungangStationData.value
        case (.shuttlecockOut, 0): data.shuttleShuttlecockToStationData.value
        case (.shuttlecockOut, 1): data.shuttleShuttlecockToTerminalData.value
        case (.shuttlecockOut, 2): data.shuttleShuttlecockToJungangStationData.value
        case (.station, 0): data.shuttleStationToCampusData.value
        case (.station, 1): data.shuttleStationToTerminalData.value
        case (.station, 2): data.shuttleStationToJungangStationData.value
        case (.terminal, 0): data.shuttleTerminalToCampusData.value
        case (.jungangStation, 0): data.shuttleJungangStationToCampusData.value
        case (.shuttlecockIn, 0): data.shuttleShuttlecockInToDormitoryData.value
        default: []
        }
    }

    /// Maps a deep-link `to` value (lowercased, `-` → `_`) to a destination key.
    static func destinationKey(deepLink value: String) -> String? {
        switch value.lowercased().replacingOccurrences(of: "-", with: "_") {
        case "station", "subway": "STATION"
        case "terminal": "TERMINAL"
        case "jungang", "jungang_stn", "jungang_station": "JUNGANG"
        case "campus", "dormitory", "dormitory_i": "CAMPUS"
        default: nil
        }
    }
}
