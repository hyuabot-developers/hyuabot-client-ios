//
//  ShuttleRouteChip.swift
//  hyuabot
//
import UIKit

/// Route chips on shuttle rows, ported from Android ShuttleDisplayLogic.chip and ShuttleTimetableLogic.cellChip.
extension ShuttleDisplayLogic {
    enum RouteChipKind: Equatable {
        case direct, circular, jungang, terminal, fallback
    }

    enum RouteChipLabel: Equatable {
        case direct, circular, jungang, terminal, station, shuttlecock, dormitory, shuttlecockFinish

        var text: String {
            switch self {
            case .direct: String(localized: "shuttle.type.direct")
            case .circular: String(localized: "shuttle.type.circular")
            case .jungang: String(localized: "shuttle.type.jungang_station")
            case .terminal: String(localized: "shuttle.chip.terminal")
            case .station: String(localized: "shuttle.chip.station")
            case .shuttlecock: String(localized: "shuttle.type.shuttlecock")
            case .dormitory: String(localized: "shuttle.type.dormitory")
            case .shuttlecockFinish: String(localized: "shuttle_type_shuttlecock_finishing")
            }
        }
    }

    struct RouteChip: Equatable {
        let kind: RouteChipKind
        let label: RouteChipLabel

        init(_ kind: RouteChipKind, _ label: RouteChipLabel) {
            self.kind = kind
            self.label = label
        }
    }

    /// Stops on the way back to campus; their chip comes from the route name's S/D suffix.
    private static let inboundStops: Set<String> = ["terminal", "jungang_stn", "shuttlecock_i"]

    /// Route chip on a realtime row (Android ShuttleDisplayLogic.chip). A nil destination means the departure-order list.
    static func realtimeChip(stopID: String, destinationKey: String?, routeTag: String, routeName: String) -> RouteChip {
        let toShuttlecock = routeName.hasSuffix("S")
        if inboundStops.contains(stopID) {
            if toShuttlecock, destinationKey == nil, stopID == "shuttlecock_i" {
                return RouteChip(.circular, .shuttlecockFinish)
            }
            return toShuttlecock ? RouteChip(.terminal, .shuttlecock) : RouteChip(.fallback, .dormitory)
        }
        guard let destinationKey else {
            switch routeTag {
            case "DH":
                return stopID == "station"
                    ? RouteChip(.direct, toShuttlecock ? .shuttlecock : .dormitory)
                    : RouteChip(.direct, .station)
            case "DY": return RouteChip(.terminal, .terminal)
            case "DJ": return RouteChip(.jungang, .jungang)
            case "CDS": return RouteChip(.circular, .shuttlecockFinish)
            case "C": return RouteChip(.circular, .circular)
            default: return RouteChip(.fallback, .direct)
            }
        }
        if routeTag == "C" || routeTag == "CDS" {
            return RouteChip(.circular, .circular)
        }
        if destinationKey == "JUNGANG" {
            return RouteChip(.jungang, .jungang)
        }
        if destinationKey == "CAMPUS", stopID == "station" {
            if routeTag == "DJ" {
                return RouteChip(.jungang, .jungang)
            }
            if routeTag == "DH" || routeTag == "DY" {
                return RouteChip(.direct, toShuttlecock ? .shuttlecock : .dormitory)
            }
        }
        switch routeTag {
        case "DY": return RouteChip(.terminal, .direct)
        case "DH", "DJ": return RouteChip(.direct, .direct)
        default: return RouteChip(.fallback, .direct)
        }
    }

    /// Route chip on a timetable row (Android ShuttleTimetableLogic.cellChip): station to Yesulin is always circular,
    /// and inbound stops treat CDS as Shuttlecock too. Everything else follows the realtime direction rules.
    static func timetableChip(stopID: String, destinationKey: String, routeTag: String, routeName: String) -> RouteChip {
        if stopID == "station", destinationKey == "TERMINAL" {
            return RouteChip(.circular, .circular)
        }
        if inboundStops.contains(stopID) {
            return routeTag == "CDS" || routeName.hasSuffix("S")
                ? RouteChip(.terminal, .shuttlecock)
                : RouteChip(.fallback, .dormitory)
        }
        return realtimeChip(stopID: stopID, destinationKey: destinationKey, routeTag: routeTag, routeName: routeName)
    }
}

extension ShuttleDisplayLogic.RouteChipKind {
    /// Text colour for chips drawn as plain text (Android ShuttleStyle inkColor). Filled chips keep `shuttleFill`.
    var inkColor: UIColor {
        switch self {
        case .direct: SettingsStyle.Color.shuttleRouteDirectInk
        case .circular: SettingsStyle.Color.shuttleRouteCircularInk
        case .jungang: SettingsStyle.Color.shuttleRouteJungangInk
        case .terminal: SettingsStyle.Color.shuttleRouteTerminalInk
        case .fallback: SettingsStyle.Color.shuttleRouteFallbackInk
        }
    }
}
