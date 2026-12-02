//
//  SubwayHero.swift
//  hyuabot
//

import UIKit

/// The subway summary card on the line tabs: 한대앞, then the first train each way (Android SubwayHero).
enum SubwayHeroLogic {
    /// The placeholder while loading (Android SubwayHeroSkeleton).
    static let skeletonHeight: CGFloat = 194

    /// The hero colours of a line; the line colours are the same in light and dark (Android SubwayHeroPalette).
    struct Palette: Equatable {
        let background: UIColor
        let text: UIColor
        let sub: UIColor
        let faint: UIColor
        let divider: UIColor
        let badgeBackground: UIColor
        let badgeInk: UIColor
        let big: UIColor
    }

    /// The last-train mark on the hero: white with #D70015 in both themes.
    static let lastInk = UIColor(red: 0xD7 / 255, green: 0, blue: 0x15 / 255, alpha: 1)

    /// 20pt high, 7pt sides, 12/20 bold (Android SubwayHeroLastBadge).
    static var lastPill: TransitHeroPill {
        TransitHeroPill(text: String(localized: "subway.chip.last"), background: .white, ink: lastInk, horizontalPadding: 7, height: 20)
    }

    static func palette(_ line: SubwayLine) -> Palette {
        switch line {
        case .line4:
            Palette(
                background: SettingsStyle.Color.subwayLine4Surface,
                text: .white,
                sub: .white,
                faint: .white,
                divider: UIColor.white.withAlphaComponent(0.35),
                badgeBackground: .white,
                badgeInk: SettingsStyle.Color.subwayLine4Surface,
                big: .white
            )
        case .suin:
            Palette(
                background: SettingsStyle.Color.subwaySuinSurface,
                text: .white,
                sub: UIColor.white.withAlphaComponent(0.78),
                faint: UIColor.white.withAlphaComponent(0.6),
                divider: SettingsStyle.Color.subwaySuinBadge.withAlphaComponent(0.35),
                badgeBackground: SettingsStyle.Color.subwaySuinBadge,
                badgeInk: SettingsStyle.Color.subwaySuinSurface,
                big: SettingsStyle.Color.subwaySuinBadge
            )
        }
    }

    static func model(line: SubwayLine, up: [SubwayArrivalInfo], down: [SubwayArrivalInfo]) -> TransitHeroModel {
        let palette = palette(line)
        let badge = SubwayDisplayLogic.routeLine(line).badgeText
        let halves: [(SubwayHeadingEnum, SubwayArrivalInfo?)] = [(.up, up.first), (.down, down.first)]
        let ended = String(localized: "subway.service.ended")
        let sentences = halves.map { heading, info in
            let title = SubwayDisplayLogic.title(line: line, heading: heading)
            return "\(title) \(info.map { SubwayDisplayLogic.arrivalRow($0).accessibilityLabel } ?? ended)"
        }
        return TransitHeroModel(
            background: palette.background,
            divider: palette.divider,
            header: .init(
                pill: TransitHeroPill(
                    text: badge,
                    background: palette.badgeBackground,
                    ink: palette.badgeInk,
                    horizontalPadding: badge.count > 1 ? 6 : 0
                ),
                title: String(localized: "subway.hero.station"),
                color: palette.sub
            ),
            cells: halves.map { cell(line: line, heading: $0, info: $1, palette: palette) },
            accessibilityLabel: String(format: String(localized: "subway.hero.a11y.%@"), sentences.joined(separator: ". "))
        )
    }

    static func cell(line: SubwayLine, heading: SubwayHeadingEnum, info: SubwayArrivalInfo?, palette: Palette) -> TransitHeroCell {
        let title = SubwayDisplayLogic.title(line: line, heading: heading)
        guard let info else {
            return TransitHeroCell(
                label: title,
                labelColor: palette.sub,
                value: .word(String(localized: "subway.service.ended"), size: 28),
                valueColor: palette.text
            )
        }
        let row = SubwayDisplayLogic.arrivalRow(info)
        return TransitHeroCell(
            label: title,
            labelColor: palette.sub,
            value: row.isSoon
                ? .word(String(localized: "subway.realtime.soon"), size: 28)
                : .minutes(String(info.minutes), unit: String(localized: "subway.realtime.minutes.unit")),
            valueColor: row.isRealtime ? palette.big : palette.faint,
            detail: row.destination,
            detailColor: palette.text,
            trailingPill: row.isLast ? lastPill : nil,
            subtitle: row.subtitle,
            subtitleColor: palette.sub
        )
    }
}
