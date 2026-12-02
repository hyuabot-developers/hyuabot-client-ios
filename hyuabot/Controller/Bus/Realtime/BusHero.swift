//
//  BusHero.swift
//  hyuabot
//

import UIKit

/// One arrival on the bus summary card and the stop it is boarded at (Android BusHeroEntry).
struct BusHeroEntry: Equatable {
    let stopID: Int32
    let row: BusArrivalRowModel
}

/// The bus summary card logic (Android BusDisplayLogic.heroEntries and BusComponents BusHero).
enum BusHeroLogic {
    static let count = 2
    /// The placeholder while loading (Android BusHeroSkeleton).
    static let skeletonHeight: CGFloat = 136

    /// The two soonest buses of the tab: the next two of a single card, otherwise each card's soonest, soonest first.
    static func entries(_ sections: [(stopID: Int32, rows: [BusArrivalRowModel])]) -> [BusHeroEntry] {
        if sections.count == 1, let section = sections.first {
            return Array(sorted(section.rows.map { BusHeroEntry(stopID: section.stopID, row: $0) }).prefix(count))
        }
        let soonest = sections.compactMap { section in
            sorted(section.rows.map { BusHeroEntry(stopID: section.stopID, row: $0) }).first
        }
        return Array(sorted(soonest).prefix(count))
    }

    /// The boarding stop on a hero cell: its short name (Android busShortName), else its full name.
    static func stopName(_ stopID: Int32) -> String {
        let short = stopID == 216_000_379
            ? String(localized: "home.bus.stop.convention.short")
            : BusRealtimeSections.destinationName(for: stopID)
        return short.isEmpty ? BusStopName.title(for: stopID) : short
    }

    static func model(_ entries: [BusHeroEntry]) -> TransitHeroModel? {
        guard let first = entries.first else { return nil }
        let theme = BusThemeColors.of(route: first.row.route)
        return TransitHeroModel(
            background: theme.hero,
            divider: theme.heroDivider,
            header: nil,
            cells: entries.map(cell),
            accessibilityLabel: accessibilityLabel(entries)
        )
    }

    static func cell(_ entry: BusHeroEntry) -> TransitHeroCell {
        let row = entry.row
        let theme = BusThemeColors.of(route: row.route)
        let value: TransitHeroCell.Value = switch row.remaining {
        case .soon: .word(String(localized: "bus.realtime.arriving_soon"), size: 36)
        case let .minutes(minutes): .minutes(String(minutes), unit: String(localized: "bus.realtime.minutes.unit"))
        }
        return TransitHeroCell(
            label: stopName(entry.stopID),
            labelColor: theme.heroSub,
            value: value,
            valueColor: row.isRealtime ? theme.onHero : theme.heroFaint,
            badge: TransitHeroPill(
                text: row.route,
                background: theme.heroBadgeBackground,
                ink: theme.heroBadgeInk,
                horizontalPadding: row.route.count >= 4 ? 6 : 7
            ),
            detail: detail(row),
            detailColor: theme.onHero
        )
    }

    /// "7전 · 38석": the stops away and the free seats when known; a full bus shows no seat count here.
    static func detail(_ row: BusArrivalRowModel) -> String {
        var parts: [String] = []
        if let stops = row.stopsBefore {
            parts.append(String(format: String(localized: "bus.realtime.stops_before.short.%lld"), stops))
        }
        if case let .available(seats) = row.seats {
            parts.append(String(format: String(localized: "bus.realtime.seats.%lld"), seats))
        }
        return parts.joined(separator: " · ")
    }

    /// Reads only what the card shows: the stop and the row sentence, without the arrival time or a full bus.
    static func accessibilityLabel(_ entries: [BusHeroEntry]) -> String {
        entries.map { entry in
            let row = entry.row
            let seats: BusArrivalRowModel.Seats = if case .available = row.seats { row.seats } else { .unknown }
            let shown = BusArrivalRowModel(
                route: row.route, isRealtime: row.isRealtime, stopsBefore: row.stopsBefore,
                remaining: row.remaining, seats: seats, isLowFloor: row.isLowFloor,
                destinationArrival: nil, destinationName: nil
            )
            return BusStopName.title(for: entry.stopID) + " " + BusDisplayLogic.arrivalAccessibilityLabel(shown)
        }
        .joined(separator: ". ")
    }

    private static func minutes(_ row: BusArrivalRowModel) -> Int {
        switch row.remaining {
        case .soon: 0
        case let .minutes(minutes): minutes
        }
    }

    /// Soonest first, keeping the card order on ties.
    private static func sorted(_ entries: [BusHeroEntry]) -> [BusHeroEntry] {
        entries.enumerated()
            .sorted { (minutes($0.element.row), $0.offset) < (minutes($1.element.row), $1.offset) }
            .map(\.element)
    }
}
