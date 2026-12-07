//
//  ShuttleRouteText.swift
//  hyuabot
//
//  The route name a departure row shows ("직행", "순환", …). The realtime row and the hero card share it,
//  so both always name a departure the same way.
//

import Api
import Foundation

enum ShuttleRouteText {
    typealias Entry = ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry
    typealias Order = ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order

    /// Route name of a per-direction row; `section` is the direction index within the stop.
    static func name(stopID: ShuttleStopEnum, section: Int, routeTag: String, routeName: String) -> String? {
        switch stopID {
        case .dormiotryOut, .shuttlecockOut:
            campusDeparture(section: section, routeTag: routeTag)
        case .station:
            stationDeparture(section: section, routeTag: routeTag, routeName: routeName)
        case .terminal, .jungangStation, .shuttlecockIn:
            if routeName.hasSuffix("S") {
                String(localized: "shuttle.type.shuttlecock")
            } else if routeName.hasSuffix("D") {
                String(localized: "shuttle.type.dormitory")
            } else {
                nil
            }
        }
    }

    static func name(stopID: ShuttleStopEnum, section: Int, item: Entry) -> String? {
        name(stopID: stopID, section: section, routeTag: item.route.tag, routeName: item.route.name)
    }

    /// Route name of a row in the departure-order list.
    static func orderName(stopID: ShuttleStopEnum, routeTag: String, routeName: String) -> String? {
        switch stopID {
        case .dormiotryOut, .shuttlecockOut:
            switch routeTag {
            case "DH": String(localized: "shuttle_type_school_station")
            case "DY": String(localized: "shuttle_type_school_terminal")
            case "DJ": String(localized: "shuttle_type_school_jungang_station")
            case "C": String(localized: "shuttle_type_school_circular")
            default: nil
            }
        case .station:
            switch routeTag {
            case "DH": suffixName(routeName, shuttlecock: "shuttle_type_shuttlecock", dormitory: "shuttle_type_dormitory")
            case "DJ": String(localized: "shuttle_type_jungang_station")
            case "C":
                suffixName(
                    routeName,
                    shuttlecock: "shuttle_type_station_circular_shuttlecock",
                    dormitory: "shuttle_type_station_circular_dormitory"
                )
            default: nil
            }
        case .terminal:
            suffixName(routeName, shuttlecock: "shuttle_type_shuttlecock", dormitory: "shuttle_type_dormitory")
        case .jungangStation:
            String(localized: "shuttle_type_dormitory")
        case .shuttlecockIn:
            suffixName(routeName, shuttlecock: "shuttle_type_shuttlecock_finishing", dormitory: "shuttle_type_dormitory")
        }
    }

    static func orderName(stopID: ShuttleStopEnum, item: Order) -> String? {
        orderName(stopID: stopID, routeTag: item.route.tag, routeName: item.route.name)
    }

    private static func campusDeparture(section: Int, routeTag: String) -> String? {
        switch (section, routeTag) {
        case (0, "DH"), (0, "DJ"), (1, "DY"): String(localized: "shuttle.type.direct")
        case (0, "C"), (1, "C"): String(localized: "shuttle.type.circular")
        case (2, _): String(localized: "shuttle.type.jungang_station")
        default: nil
        }
    }

    private static func stationDeparture(section: Int, routeTag: String, routeName: String) -> String? {
        switch section {
        case 0:
            switch routeTag {
            case "DH":
                suffixName(routeName, shuttlecock: "shuttle.type.direct.shuttlecock", dormitory: "shuttle.type.direct.dormitory")
            case "DJ":
                String(localized: "shuttle.type.jungang_station")
            case "C":
                suffixName(routeName, shuttlecock: "shuttle.type.circular.shuttlecock", dormitory: "shuttle.type.circular.dormitory")
            default:
                nil
            }
        case 1:
            suffixName(routeName, shuttlecock: "shuttle.type.circular.shuttlecock", dormitory: "shuttle.type.circular.dormitory")
        case 2:
            String(localized: "shuttle.type.jungang_station")
        default:
            nil
        }
    }

    /// The order-mode helpers check "S" first and the per-direction ones "D" first; a route name never ends in both.
    private static func suffixName(
        _ routeName: String,
        shuttlecock: String.LocalizationValue,
        dormitory: String.LocalizationValue
    ) -> String? {
        if routeName.hasSuffix("S") { return String(localized: shuttlecock) }
        if routeName.hasSuffix("D") { return String(localized: dormitory) }
        return nil
    }
}
