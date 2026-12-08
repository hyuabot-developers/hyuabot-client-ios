//
//  SubwayTimetableLogic.swift
//  hyuabot
//

import Foundation

struct SubwayTimetableDeparture: Equatable {
    let minutes: Int
    let terminalName: String
    let line: SubwayLine
    let isFirst: Bool
    let isLast: Bool
    /// The run's train number; matches `SubwayArrival.trainNumber`, which carries the delay.
    var trainNumber: String?
}

/// A running train that is behind the timetable: the cell sits at its expected time and keeps the scheduled one struck out.
struct SubwayTimetableDelay: Equatable {
    let minutes: Int
    /// "%02d" minute of the scheduled time.
    let scheduledMinuteText: String
    /// "HH:mm" of the scheduled time.
    let scheduledTimeText: String
    /// The scheduled time is in another hour than the expected one, so the struck text carries the hour.
    let crossesHour: Bool

    /// What the cell strikes out: just the minute within the same hour, "HH:mm" across hours.
    var struckText: String { crossesHour ? scheduledTimeText : scheduledMinuteText }
}

struct SubwayTimetableRowModel: Equatable {
    let timeText: String
    let destination: String
    let line: SubwayLine
    let isPast: Bool
    let isNext: Bool
    let nextText: String?
    let isFirst: Bool
    let isLast: Bool
    let accessibilityLabel: String
    /// Destination without the "행" suffix, for the narrow timetable grid cell.
    var terminalName: String = ""
    var delay: SubwayTimetableDelay?

    /// "%02d" minute shown in the grid cell.
    var minuteText: String { String(timeText.suffix(2)) }
}

struct SubwayTimetableHourGroup: Equatable {
    let hour: Int
    let title: String
    let accessibilityLabel: String
    let rows: [SubwayTimetableRowModel]

    /// Hour shown in the hour column: after-midnight blocks read as "00시" (Android hour % 24).
    var displayHour: Int { hour % 24 }
    var hasNext: Bool { rows.contains(where: \.isNext) }
}

struct SubwayTimetableLayout: Equatable { let hiddenPastCount: Int; let groups: [SubwayTimetableHourGroup] }

/// How a cell reads right now: already gone, the next train, and the minutes until it.
struct SubwayTimetableCellState {
    let past: Bool
    let next: Bool
    let untilNext: Int
}

/// One raw timetable row: the time, where it goes and the run's train number (nil when the backend has none).
struct SubwayTimetableInput {
    let time: String
    let terminalName: String
    let trainNumber: String?
}

extension SubwayDisplayLogic {
    fileprivate struct IndexedDeparture {
        let minutes: Int
        let index: Int
        let terminalName: String
        let trainNumber: String?
    }

    static func departures(_ items: [(time: String, terminalName: String)], line: SubwayLine) -> [SubwayTimetableDeparture] {
        departures(
            withTrainNumbers: items.map { SubwayTimetableInput(time: $0.time, terminalName: $0.terminalName, trainNumber: nil) },
            line: line
        )
    }

    static func departures(
        withTrainNumbers items: [SubwayTimetableInput],
        line: SubwayLine
    ) -> [SubwayTimetableDeparture] {
        let sorted = items.enumerated().compactMap { index, item -> IndexedDeparture? in
            sortableMinutes(item.time).map {
                IndexedDeparture(minutes: $0, index: index, terminalName: item.terminalName, trainNumber: item.trainNumber)
            }
        }.sorted { $0.minutes == $1.minutes ? $0.index < $1.index : $0.minutes < $1.minutes }
        return sorted.enumerated().map { index, item in
            SubwayTimetableDeparture(
                minutes: item.minutes,
                terminalName: item.terminalName,
                line: line,
                isFirst: index == 0,
                isLast: index == sorted.count - 1,
                trainNumber: item.trainNumber
            )
        }
    }

    static func merged(_ lists: [[SubwayTimetableDeparture]]) -> [SubwayTimetableDeparture] {
        let sorted = lists.flatMap { $0 }.enumerated().sorted {
            $0.element.minutes == $1.element.minutes ? $0.offset < $1.offset : $0.element.minutes < $1.element.minutes
        }.map(\.element)
        return sorted.enumerated().map { index, departure in
            SubwayTimetableDeparture(
                minutes: departure.minutes,
                terminalName: departure.terminalName,
                line: departure.line,
                isFirst: index == 0,
                isLast: index == sorted.count - 1,
                trainNumber: departure.trainNumber
            )
        }
    }

    private static func hourHeading(_ hour: Int) -> (title: String, accessibility: String) {
        let title = hour >= 24 ? String(
            format: String(localized: "subway.timetable.hour.after.midnight.%@"),
            String(format: "%02d", hour - 24)
        ) : String(format: String(localized: "subway.timetable.hour.%@"), String(format: "%02d", hour))
        return (title, String(format: String(localized: "subway.timetable.hour.a11y.%lld"), hour % 24))
    }

    private static func timetableLabel(
        _ departure: SubwayTimetableDeparture,
        timeText: String,
        destination: String,
        merged: Bool,
        state: SubwayTimetableCellState,
        delay: SubwayTimetableDelay?
    ) -> String {
        let linePrefix = merged ? departure.line == .line4 ? String(localized: "subway.line.name.line4") + " " :
            String(localized: "subway.line.name.suin") + " " : ""
        return "\(timeText) \(linePrefix)\(destination)" +
            (state.past ? ", " + String(localized: "subway.timetable.a11y.past") : "") +
            (delay.map {
                ", " + String(format: String(localized: "subway.timetable.a11y.delay.%lld.%@"), $0.minutes, $0.scheduledTimeText)
            } ?? "") +
            (state.next ? ", " + String(format: String(localized: "subway.timetable.a11y.next.%lld"), state.untilNext) : "") +
            (departure.isLast ? ", " + String(localized: "subway.chip.last") : "") +
            (departure.isFirst ? ", " + String(localized: "subway.chip.first") : "")
    }

    /// Minutes behind the timetable for each departure that has a running train behind it (index-aligned).
    private static func timetableDelays(
        _ departures: [SubwayTimetableDeparture],
        delays: [String: Int],
        applies: Bool
    ) -> [Int] {
        departures.map { departure in
            guard applies, let number = departure.trainNumber, let delay = delays[number], delay >= delayThresholdMinutes else {
                return 0
            }
            return delay
        }
    }

    private struct TimetableItem {
        let departure: SubwayTimetableDeparture
        let delay: Int
        var expected: Int { departure.minutes + delay }
    }

    private static func timetableRow(
        _ item: TimetableItem,
        nowMinutes: Int?,
        isNext: Bool,
        merged: Bool
    ) -> SubwayTimetableRowModel {
        let departure = item.departure
        let timeText = String(format: "%02d:%02d", (item.expected / 60) % 24, item.expected % 60)
        let destination = String(format: String(localized: "subway.transfer.destination.%@"), departure.terminalName)
        let past = nowMinutes.map { item.expected < $0 } ?? false
        let untilNext = max(0, item.expected - (nowMinutes ?? item.expected))
        let nextText: String? = isNext ? (untilNext <= 0 ?
            String(localized: "subway.transfer.soon") :
            String(format: String(localized: "subway.minutes.after.%lld"), untilNext)) : nil
        let delay = item.delay > 0 ? SubwayTimetableDelay(
            minutes: item.delay,
            scheduledMinuteText: String(format: "%02d", departure.minutes % 60),
            scheduledTimeText: String(format: "%02d:%02d", (departure.minutes / 60) % 24, departure.minutes % 60),
            crossesHour: departure.minutes / 60 != item.expected / 60
        ) : nil
        let label = timetableLabel(
            departure, timeText: timeText, destination: destination, merged: merged,
            state: SubwayTimetableCellState(past: past, next: isNext, untilNext: untilNext), delay: delay
        )
        return SubwayTimetableRowModel(
            timeText: timeText,
            destination: destination,
            line: departure.line,
            isPast: past,
            isNext: isNext,
            nextText: nextText,
            isFirst: departure.isFirst,
            isLast: departure.isLast,
            accessibilityLabel: label,
            terminalName: departure.terminalName,
            delay: delay
        )
    }

    /// The list follows the expected times: a delayed train moves behind the trains that now arrive before it, into the
    /// hour it will really come in. Past / next follow the expected time too, so a late train is not "past" yet.
    static func timetableLayout(
        _ departures: [SubwayTimetableDeparture],
        nowMinutes: Int?,
        expanded: Bool,
        merged: Bool,
        delays: [String: Int] = [:]
    ) -> SubwayTimetableLayout {
        let departures = merged ? self.merged([departures]) : departures
        let delayMinutes = timetableDelays(departures, delays: delays, applies: nowMinutes != nil)
        var items: [TimetableItem] = []
        for (index, departure) in departures.enumerated() {
            items.append(TimetableItem(departure: departure, delay: delayMinutes[index]))
        }
        // Stable: equal expected times keep the timetable order.
        let order = items.indices.sorted { lhs, rhs in
            items[lhs].expected == items[rhs].expected ? lhs < rhs : items[lhs].expected < items[rhs].expected
        }
        items = order.map { items[$0] }
        let next = nowMinutes.flatMap { now in items.firstIndex { $0.expected >= now } }
        let hidden = nowMinutes != nil && !expanded ? max(0, next ?? (items.count - 1)) : 0
        var groups: [SubwayTimetableHourGroup] = []
        for (index, item) in items.enumerated() where index >= hidden {
            let row = timetableRow(item, nowMinutes: nowMinutes, isNext: index == next, merged: merged)
            let hour = item.expected / 60
            let heading = hourHeading(hour)
            let rows = (groups.last?.hour == hour ? groups.removeLast().rows : []) + [row]
            groups.append(SubwayTimetableHourGroup(
                hour: hour, title: heading.title, accessibilityLabel: heading.accessibility, rows: rows
            ))
        }
        return SubwayTimetableLayout(hiddenPastCount: hidden, groups: groups)
    }
}
