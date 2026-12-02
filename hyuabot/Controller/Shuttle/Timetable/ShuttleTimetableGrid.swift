//
//  ShuttleTimetableGrid.swift
//  hyuabot
//

import UIKit

/// Builds the shuttle timetable hour blocks (Android ShuttleHourBlock and ShuttleTimetableCellView).
enum ShuttleTimetableGrid {
    struct Departure: Equatable {
        /// Service-day minutes (runs after midnight are 24:00 or later).
        let minutes: Int
        let chip: ShuttleDisplayLogic.RouteChip?
        let isFirst: Bool
        let isLast: Bool
    }

    /// One block per projection section. `nowMinutes` is set on today's tab only, for the "in N min" read-out.
    static func blocks(
        projection: ShuttleDisplayLogic.TimetableProjection,
        departures: [Departure],
        nowMinutes: Int?
    ) -> [TimetableHourBlock] {
        projection.sections.map { section in
            let cells = section.itemIndices.compactMap { index -> (Departure, ShuttleDisplayLogic.TimetableRowState)? in
                guard departures.indices.contains(index), projection.states.indices.contains(index) else { return nil }
                return (departures[index], projection.states[index])
            }
            let afterMidnight = (cells.first?.0.minutes ?? 0) >= 24 * 60
            return block(hour: section.hour, afterMidnight: afterMidnight, cells: cells, nowMinutes: nowMinutes)
        }
    }

    static func block(
        hour: Int,
        afterMidnight: Bool,
        cells: [(Departure, ShuttleDisplayLogic.TimetableRowState)],
        nowMinutes: Int?
    ) -> TimetableHourBlock {
        let displayHour = hour % 24
        let hasNext = cells.contains { $0.1 == .next }
        return TimetableHourBlock(
            hourText: String(format: String(localized: "bus.timetable.hour.%@"), String(displayHour)),
            hourColor: hasNext ? SettingsStyle.Color.link : SettingsStyle.Color.text,
            hourSubtitle: afterMidnight ? String(localized: "timetable.midnight") : nil,
            accessibilityLabel: String(
                format: String(localized: afterMidnight ? "shuttle.timetable.hour.midnight.a11y.%lld" : "shuttle.timetable.hour.a11y.%lld"),
                displayHour
            ),
            tiles: cells.map { tile($0.0, state: $0.1, nowMinutes: nowMinutes) }
        )
    }

    static func tile(_ departure: Departure, state: ShuttleDisplayLogic.TimetableRowState, nowMinutes: Int?) -> TimetableGridTile {
        let label = departure.chip?.label.text ?? ""
        let minuteColor: UIColor
        let captionColor: UIColor
        let surface: TimetableGridTile.Surface
        switch state {
        case .next:
            minuteColor = .white
            captionColor = .white
            surface = .filled(SettingsStyle.Color.brandDeep)
        case .past:
            minuteColor = SettingsStyle.Color.secondaryText
            captionColor = SettingsStyle.Color.secondaryText
            surface = .outlined
        case .upcoming:
            minuteColor = SettingsStyle.Color.text
            captionColor = departure.chip?.kind.inkColor ?? SettingsStyle.Color.secondaryText
            surface = .plain
        }
        return TimetableGridTile(
            minute: String(format: "%02d", departure.minutes % 60),
            caption: label,
            minuteColor: minuteColor,
            minuteBold: state != .past,
            captionColor: captionColor,
            captionBold: true,
            surface: surface,
            accessibilityLabel: accessibilityLabel(departure, label: label, state: state, nowMinutes: nowMinutes),
            accessibilityHint: String(localized: "shuttle.timetable.cell.hint")
        )
    }

    /// "08:30 직행, 다음 셔틀 5분 후, 첫차" (Android ShuttleTimetableCellView description); the tap hint is separate.
    static func accessibilityLabel(
        _ departure: Departure,
        label: String,
        state: ShuttleDisplayLogic.TimetableRowState,
        nowMinutes: Int?
    ) -> String {
        let clock = String(format: "%02d:%02d", (departure.minutes / 60) % 24, departure.minutes % 60)
        var text = [clock, label].filter { !$0.isEmpty }.joined(separator: " ")
        if state == .next, let nowMinutes {
            let minutesUntil = max(0, departure.minutes - nowMinutes)
            text += minutesUntil <= 1
                ? String(localized: "shuttle.timetable.cell.soon")
                : String(format: String(localized: "shuttle.timetable.cell.next.%lld"), minutesUntil)
        }
        if departure.isFirst { text += String(localized: "shuttle.timetable.cell.first") }
        if departure.isLast { text += String(localized: "shuttle.timetable.cell.last") }
        if state == .past { text += String(localized: "shuttle.timetable.cell.past") }
        return text
    }
}
