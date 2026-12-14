//
//  BusArrivalItem.swift
//  hyuabot
//

import Api
import Foundation

struct BusArrivalItem {
    var route: String
    var item: BusRealtimePageQuery.Data.Bus.Arrival
    var secondaryArrivalTime: Api.LocalTime?
    var scheduledTime: Api.LocalTime?
    var destinationStopID: Int32?
    /// The route's ID from the realtime response; opens the bus location sheet for this route.
    var routeID: Int32?
    var convertedTime: String? {
        guard let time = scheduledTime ?? item.arrivalTime else { return nil }
        let components = Calendar.current.dateComponents([.hour, .minute], from: time.toLocalTime())
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        if hour < 4 {
            return String(format: "%02d:%02d", hour + 24, minute)
        }
        return String(format: "%02d:%02d", hour, minute)
    }

    var secondaryConvertedTime: String? {
        guard let time = secondaryArrivalTime else { return nil }
        let components = Calendar.current.dateComponents([.hour, .minute], from: time.toLocalTime())
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        return String(format: "%02d:%02d", hour, minute)
    }
}

extension BusArrivalItem: Comparable {
    static func < (lhs: BusArrivalItem, rhs: BusArrivalItem) -> Bool {
        guard let lhsMinutes = lhs.remainingMinutes, let rhsMinutes = rhs.remainingMinutes else {
            return lhs.item.isRealtime && !rhs.item.isRealtime
        }
        return lhsMinutes < rhsMinutes
    }

    /// Minutes from now until arrival, computed the same way regardless of whether the estimate came
    /// from live GPS (`minutes`) or a historical-log/timetable clock time (`arrivalTime`), so merging
    /// realtime and scheduled entries from multiple routes (e.g. Suwon's 7070/9090) sorts chronologically
    /// instead of grouping all realtime entries before all scheduled ones.
    private var remainingMinutes: Double? {
        if let scheduledTime {
            return Double(scheduledTime.toLocalTime().busServiceSeconds - Foundation.Date().busServiceSeconds) / 60
        }
        if item.isRealtime {
            guard let minutes = item.minutes else { return nil }
            return Double(minutes)
        }
        guard let arrivalTime = item.arrivalTime else { return nil }
        return Double(arrivalTime.toLocalTime().busServiceSeconds - Foundation.Date().busServiceSeconds) / 60
    }
}
