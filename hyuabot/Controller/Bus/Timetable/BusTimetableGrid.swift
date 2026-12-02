//
//  BusTimetableGrid.swift
//  hyuabot
//

import UIKit

/// Builds the bus timetable hour blocks (Android BusTimetableScreen HourBlock and TimetableCell).
enum BusTimetableGrid {
    /// `themeRoute` is the filtered route, or the first route of the stop; it colours the hour of the next bus.
    static func block(_ group: BusTimetableHourGroup, stopID: Int32, themeRoute: String) -> TimetableHourBlock {
        let afterMidnight = group.hour >= 24
        let displayHour = group.hour % 24
        let hasNext = group.rows.contains { if case .next = $0.state { true } else { false } }
        return TimetableHourBlock(
            hourText: String(format: String(localized: "bus.timetable.hour.%@"), String(displayHour)),
            hourColor: hasNext ? BusThemeColors.of(route: themeRoute).text : SettingsStyle.Color.text,
            hourSubtitle: afterMidnight ? String(localized: "timetable.midnight") : nil,
            accessibilityLabel: String(
                format: String(localized: afterMidnight ? "bus.timetable.hour.midnight.a11y.%lld" : "bus.timetable.hour.a11y.%lld"),
                displayHour
            ),
            tiles: group.rows.map { tile($0, stopID: stopID) }
        )
    }

    static func tile(_ row: BusTimetableRowModel, stopID: Int32) -> TimetableGridTile {
        let colors = BusThemeColors.of(route: row.entry.route)
        let minuteColor: UIColor
        let captionColor: UIColor
        let surface: TimetableGridTile.Surface
        let isNext: Bool
        switch row.state {
        case .next:
            isNext = true
            minuteColor = colors.onHero
            captionColor = colors.heroSub
            surface = .filled(colors.hero)
        case .past:
            isNext = false
            minuteColor = SettingsStyle.Color.secondaryText
            captionColor = SettingsStyle.Color.secondaryText
            surface = .outlined
        case .upcoming:
            isNext = false
            minuteColor = SettingsStyle.Color.text
            captionColor = SettingsStyle.Color.secondaryText
            surface = .plain
        }
        return TimetableGridTile(
            minute: String(format: "%02d", row.entry.minutes % 60),
            caption: row.entry.route,
            minuteColor: minuteColor,
            minuteBold: row.state != .past,
            captionColor: captionColor,
            captionBold: isNext,
            surface: surface,
            accessibilityLabel: accessibilityLabel(row, stopID: stopID)
        )
    }

    /// "08:30 3102번, 다음 버스 5분 후, 첫차" (Android TimetableCell description).
    static func accessibilityLabel(_ row: BusTimetableRowModel, stopID: Int32) -> String {
        var text = String(format: String(localized: "bus.timetable.cell.a11y.%@.%@"), row.entry.timeText, row.entry.route)
        if case let .next(minutesUntil) = row.state {
            // Times away from the origin are origin-based, so the next bus does not say "in N min" there.
            text += BusDisplayLogic.isOriginStop(stopID: stopID, route: row.entry.route)
                ? String(format: String(localized: "bus.timetable.cell.next.%lld"), max(0, minutesUntil))
                : String(localized: "bus.timetable.cell.next_only")
        }
        if row.state == .past { text += String(localized: "bus.timetable.cell.past") }
        if row.entry.isLast { text += String(localized: "bus.timetable.cell.last") }
        if row.entry.isFirst { text += String(localized: "bus.timetable.cell.first") }
        return text
    }
}
