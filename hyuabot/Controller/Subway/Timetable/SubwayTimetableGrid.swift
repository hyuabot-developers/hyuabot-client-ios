//
//  SubwayTimetableGrid.swift
//  hyuabot
//

import UIKit

/// Builds the subway timetable hour blocks (Android SubwayTimetableScreen HourBlockRow and TimetableCellBox).
enum SubwayTimetableGrid {
    /// The gap above every hour block: Android pads each block by 12 above and below.
    static let blockTopInset: CGFloat = 12

    /// The line colour of the legend and merged-view dots: #0078A8 for Line 4, #FABE00 for Suin (Android dotColor).
    static func dotColor(_ line: SubwayLine) -> UIColor {
        line == .line4 ? SettingsStyle.Color.subwayLine4Surface : SettingsStyle.Color.subwaySuinBadge
    }

    static func block(_ group: SubwayTimetableHourGroup, merged: Bool) -> TimetableHourBlock {
        TimetableHourBlock(
            hourText: group.title,
            hourColor: group.rows.contains(where: \.isNext) ? SettingsStyle.Color.link : SettingsStyle.Color.text,
            accessibilityLabel: group.accessibilityLabel,
            tiles: group.rows.map { tile($0, merged: merged) }
        )
    }

    static func tile(_ row: SubwayTimetableRowModel, merged: Bool) -> TimetableGridTile {
        let minuteColor: UIColor
        let surface: TimetableGridTile.Surface
        if row.isNext {
            minuteColor = row.line == .line4 ? .white : SettingsStyle.Color.subwaySuinBadge
            surface = .filled(row.line == .line4 ? SettingsStyle.Color.subwayLine4Surface : SettingsStyle.Color.subwaySuinSurface)
        } else if row.isPast {
            minuteColor = SettingsStyle.Color.secondaryText
            surface = .outlined
        } else {
            minuteColor = SettingsStyle.Color.text
            surface = .plain
        }
        return TimetableGridTile(
            minute: String(row.timeText.suffix(2)),
            caption: row.terminalName,
            minuteColor: minuteColor,
            minuteBold: !row.isPast,
            captionColor: row.isNext ? .white : SettingsStyle.Color.secondaryText,
            captionBold: row.isNext,
            surface: surface,
            accessibilityLabel: row.accessibilityLabel,
            dot: merged ? .init(color: dotColor(row.line), ringed: row.isNext) : nil,
            horizontalPadding: 6,
            translatesCaption: true
        )
    }
}
