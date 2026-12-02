//
//  BusThemeColors.swift
//  hyuabot
//

import UIKit

/// The colour set a bus route's theme uses on its hero card and its next timetable tile (Android BusThemeColors).
/// Green is the city buses, red the intercity routes. In dark mode the green hero turns mint with dark ink.
struct BusThemeColors {
    let hero: UIColor
    let onHero: UIColor
    /// Secondary text on the hero (stop names, the route on the next tile).
    let heroSub: UIColor
    /// The big value of a timetable-based (not realtime) arrival.
    let heroFaint: UIColor
    let heroDivider: UIColor
    let heroBadgeBackground: UIColor
    let heroBadgeInk: UIColor
    /// Text in the page colours: the fold button and the hour that holds the next bus.
    let text: UIColor

    private static let ink = UIColor(red: 0x0B / 255, green: 0x0F / 255, blue: 0x14 / 255, alpha: 1)

    static func of(route: String) -> BusThemeColors {
        BusDisplayLogic.isRedRoute(route) ? red : green
    }

    static let green = BusThemeColors(
        hero: SettingsStyle.Color.busHeroGreen,
        onHero: dynamic(light: .white, dark: ink),
        heroSub: dynamic(light: UIColor.white.withAlphaComponent(0.8), dark: ink.withAlphaComponent(0.8)),
        heroFaint: dynamic(light: UIColor.white.withAlphaComponent(0.7), dark: ink.withAlphaComponent(0.6)),
        heroDivider: dynamic(light: UIColor.white.withAlphaComponent(0.35), dark: ink.withAlphaComponent(0.22)),
        heroBadgeBackground: dynamic(light: .white, dark: ink),
        heroBadgeInk: SettingsStyle.Color.busHeroGreen,
        text: SettingsStyle.Color.busRouteTextGreen
    )

    static let red = BusThemeColors(
        hero: SettingsStyle.Color.busHeroRed,
        onHero: .white,
        heroSub: UIColor.white.withAlphaComponent(0.8),
        heroFaint: UIColor.white.withAlphaComponent(0.7),
        heroDivider: dynamic(light: UIColor.white.withAlphaComponent(0.35), dark: UIColor.white.withAlphaComponent(0.32)),
        heroBadgeBackground: .white,
        heroBadgeInk: SettingsStyle.Color.busHeroRed,
        text: SettingsStyle.Color.busRouteTextRed
    )

    private static func dynamic(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
}
