//
//  SettingsStyle+Android.swift
//  hyuabot
//
//  Colour tokens shared with the Android app (res/values{,-night}/colors.xml, BusStyle.kt,
//  SubwayStyle.kt, SelectionColors.kt) so the two platforms draw the same surfaces.
//

import UIKit

extension SettingsStyle {
    enum Android {
        // MARK: Material roles

        static let brandDeep = adaptive(light: 0x0E4A84, dark: 0x14304D)
        /// #E7EFF8, or #7FB2E5 at 16% in dark mode.
        static let brandTint = UIColor { traits in
            traits.userInterfaceStyle == .dark ? hex(0x7FB2E5, alpha: 0x29 / 255) : hex(0xE7EFF8)
        }
        static let accentText = adaptive(light: 0xA85600, dark: 0xFFB259)
        /// Delay badge: a peach pill with dark amber text (light) / a dark brown pill with light amber text (dark).
        static let delayBadgeText = adaptive(light: 0x7A3300, dark: 0xFFC999)
        static let delayBadgeBackground = adaptive(light: 0xFFE3CC, dark: 0x4A2A12)
        static let error = adaptive(light: 0xD70015, dark: 0xFF453A)
        static let iconTertiary = adaptive(light: 0x9AA1AA, dark: 0x6C6C72)
        static let sheetCard = adaptive(light: 0xFFFFFF, dark: 0x2A2C31)
        /// Dividers on `sheetCard`. `Color.separator` is tuned for the page background and disappears on the
        /// dark card (#262D36 on #2A2C31, 1.01:1); this keeps the light value and lifts dark to 1.38:1.
        static let sheetCardDivider = adaptive(light: 0xE5E8EC, dark: 0x3E4249)
        /// A connecting line drawn on `sheetCard` (the bus location rail): a little stronger than a divider (1.86:1 dark).
        static let sheetCardRail = adaptive(light: 0xE5E8EC, dark: 0x50555E)
        static let primaryContainer = adaptive(light: 0xD6E3F7, dark: 0x1F3D63)
        static let onPrimaryContainer = adaptive(light: 0x0E4A84, dark: 0xD6E3FF)
        static let outline = adaptive(light: 0x7C828A, dark: 0x8E9099)
        static let outlineVariant = adaptive(light: 0xE4E6EA, dark: 0x2E3035)
        /// Orange accent (colors.xml `accent`): status dots and the bus ping.
        static let accent = adaptive(light: 0xF08100, dark: 0xFF9F2E)
        /// A timeline rail or dot the bus has already passed (colors.xml `md_rail_done`).
        static let railDone = adaptive(light: 0xD3D7DD, dark: 0x3A3A3C)
        /// Dialogs and dropdown menus (colors.xml `md_popup`).
        static let popup = adaptive(light: 0xF3F5F8, dark: 0x2A2C31)
        /// Full license text (colors.xml `md_license_text`).
        static let licenseText = adaptive(light: 0x2E343B, dark: 0xD1D1D6)

        // MARK: Commuter bus (CommuterScreen.kt), same in light and dark

        /// Text and dots on the brandDeep hero: white at 72%.
        static let heroSecondary = UIColor.white.withAlphaComponent(0.72)
        /// Ring around the running dot on the hero (#47F08100).
        static let commuterHeroDotRing = hex(0xF08100, alpha: 0x47 / 255)
        /// Route badge text on the white hero badge.
        static let commuterHeroBadgeText = hex(0x0E4A84)
        /// Estimated bus marker on the timeline rail.
        static let commuterBusMarker = hex(0xA85600)

        // MARK: Campus tab (CampusScreen.kt)

        /// Loading skeleton and error icon tile (colors.xml `surfaceContainerHighest`).
        static let surfaceContainerHighest = adaptive(light: 0xE4E6EA, dark: 0x2A2C31)
        /// Chevron on the brandDeep hero: white at 60%, same in both modes.
        static let heroChevron = UIColor.white.withAlphaComponent(0.6)
        /// Divider inside the brandDeep hero: white at 16%, same in both modes.
        static let heroDivider = UIColor.white.withAlphaComponent(0.16)

        // MARK: Filled-capsule segment tones (track / selected / onSelected / inactive text)

        static let brandTone = tone(light: ToneHex(0xE3EBF4, 0x0E4A84, 0xFFFFFF, 0x3F5368),
                                    dark: ToneHex(0x1D2A3A, 0x7FB2E5, 0x0B1A2A, 0xB4C4D6))
        static let busGreenTone = tone(light: ToneHex(0xE3EFE9, 0x007A52, 0xFFFFFF, 0x3F5A4E),
                                       dark: ToneHex(0x1B2C25, 0x33CC99, 0x0B0F14, 0xA9C4B8))
        static let busRedTone = tone(light: ToneHex(0xF5E6E5, 0xB71C1C, 0xFFFFFF, 0x6B4443),
                                     dark: ToneHex(0x301E1E, 0xFF8A80, 0x3A0A07, 0xD8B4B1))
        static let line4Tone = tone(light: ToneHex(0xE0EEF5, 0x0078A8, 0xFFFFFF, 0x3B5766),
                                    dark: ToneHex(0x1B2B35, 0x4FB8E6, 0x00263A, 0xA9C0CC))
        static let suinTone = tone(light: ToneHex(0xF6EED3, 0x3D2A00, 0xFABE00, 0x5E5030),
                                   dark: ToneHex(0x2D2813, 0xFABE00, 0x3D2A00, 0xCDBF8E))

        // MARK: Bus theme (BusStyle.kt). Red routes: 3100, 3100N, 3101, 3102, 7070, 9090.

        static let busGreen = BusTheme(
            hero: adaptive(light: 0x00875A, dark: 0x33CC99),
            onHero: adaptive(light: 0xFFFFFF, dark: 0x0B0F14),
            heroSub: adaptive(light: 0xFFFFFF, dark: 0x0B0F14, lightAlpha: 0.8, darkAlpha: 0.8),
            heroFaint: adaptive(light: 0xFFFFFF, dark: 0x0B0F14, lightAlpha: 0.7, darkAlpha: 0.6),
            heroDivider: adaptive(light: 0xFFFFFF, dark: 0x0B0F14, lightAlpha: 0.35, darkAlpha: 0.22),
            heroBadgeBackground: adaptive(light: 0xFFFFFF, dark: 0x0B0F14),
            heroBadgeText: adaptive(light: 0x00875A, dark: 0x33CC99),
            text: adaptive(light: 0x007A52, dark: 0x33CC99),
            tone: busGreenTone
        )

        static let busRed = BusTheme(
            hero: adaptive(light: 0xB71C1C, dark: 0xB3261E),
            onHero: adaptive(light: 0xFFFFFF, dark: 0xFFFFFF),
            heroSub: adaptive(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.8, darkAlpha: 0.8),
            heroFaint: adaptive(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.7, darkAlpha: 0.7),
            heroDivider: adaptive(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.35, darkAlpha: 0.32),
            heroBadgeBackground: adaptive(light: 0xFFFFFF, dark: 0xFFFFFF),
            heroBadgeText: adaptive(light: 0xB71C1C, dark: 0xB3261E),
            text: adaptive(light: 0xC8000F, dark: 0xFF453A),
            tone: busRedTone
        )

        static let busRedRoutes: Set<String> = ["3100", "3100N", "3101", "3102", "7070", "9090"]

        static func busTheme(routeName: String) -> BusTheme {
            busRedRoutes.contains(routeName) ? busRed : busGreen
        }

        /// Filled route badge (BusStyle.kt busBadgeBackground), same in light and dark, white text.
        static let busBadgeGreen = hex(0x00875A)
        static let busBadgeRed = hex(0xE60012)

        static func busBadgeFill(routeName: String) -> UIColor {
            busRedRoutes.contains(routeName) ? busBadgeRed : busBadgeGreen
        }

        // MARK: Subway (SubwayStyle.kt), same in light and dark

        static let line4 = hex(0x00A4E3)
        static let suin = hex(0xFABE00)
        static let line4Surface = hex(0x0078A8)
        /// Line colours as text on the page background (the yellow itself is too light to read there).
        static let line4Ink = adaptive(light: 0x0078A8, dark: 0x4FB8E6)
        static let suinInk = adaptive(light: 0x8A5A00, dark: 0xFABE00)

        static func lineInk(_ line: SubwayLine) -> UIColor {
            line == .suin ? suinInk : line4Ink
        }
        static let suinSurface = hex(0x3D2A00)
        static let heroLastInk = hex(0xD70015)
        static let heroDelayInk = hex(0x8F4A00)

        // MARK: Shuttle (ShuttleStyle.kt)

        /// Route name drawn as text on a card (ShuttleChipKind.inkColor): the chip colour in light, lifted in dark.
        static let shuttleInkDirect = adaptive(light: 0xD1001C, dark: 0xFF7A7A)
        static let shuttleInkCircular = adaptive(light: 0x1D4ED8, dark: 0x8AB4FF)
        static let shuttleInkJungang = adaptive(light: 0x15803D, dark: 0x5BD48A)
        static let shuttleInkTerminal = adaptive(light: 0xC2410C, dark: 0xFF9F6B)
        static let shuttleInkFallback = adaptive(light: 0x5B6472, dark: 0xA1A1A8)
        /// City bus number drawn as text (ShuttleAltTone.inkColor): General and Trunk.
        static let shuttleAltInkGeneral = adaptive(light: 0x00875A, dark: 0x2FCB94)
        static let shuttleAltInkTrunk = adaptive(light: 0x0068B7, dark: 0x5AAEF0)
        /// "막차" flag (lastRunFlagColors) and the boarding-check warning (warnFlagColors).
        static let shuttleLastFill = adaptive(light: 0xFDECEC, dark: 0xFF453A, darkAlpha: 0.18)
        static let shuttleLastText = adaptive(light: 0xB3001A, dark: 0xFF8A80)
        static let shuttleWarnFill = adaptive(light: 0xFFF1E6, dark: 0xFF9F2E, darkAlpha: 0.16)
        static let shuttleWarnText = adaptive(light: 0x9A3412, dark: 0xFFB259)

        static func shuttleInk(_ kind: ShuttleDisplayLogic.RouteChipKind) -> UIColor {
            switch kind {
            case .direct: shuttleInkDirect
            case .circular: shuttleInkCircular
            case .jungang: shuttleInkJungang
            case .terminal: shuttleInkTerminal
            case .fallback: shuttleInkFallback
            }
        }

        // MARK: Helpers

        private static func tone(
            light: ToneHex, dark: ToneHex
        ) -> SegmentTone {
            SegmentTone(
                track: adaptive(light: light.track, dark: dark.track),
                selected: adaptive(light: light.selected, dark: dark.selected),
                onSelected: adaptive(light: light.onSelected, dark: dark.onSelected),
                inactiveText: adaptive(light: light.inactiveText, dark: dark.inactiveText)
            )
        }

        private static func adaptive(
            light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1
        ) -> UIColor {
            UIColor { traits in
                traits.userInterfaceStyle == .dark ? hex(dark, alpha: darkAlpha) : hex(light, alpha: lightAlpha)
            }
        }

        private static func hex(_ value: UInt32, alpha: CGFloat = 1) -> UIColor {
            UIColor(
                red: CGFloat((value >> 16) & 0xFF) / 255,
                green: CGFloat((value >> 8) & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255,
                alpha: alpha
            )
        }
    }
}

// Declared at file scope (SwiftLint nesting) and re-exported under their SettingsStyle.Android names.
extension SettingsStyle.Android {
    typealias SegmentTone = SettingsSegmentTone
    typealias BusTheme = SettingsBusTheme
}

/// Filled-capsule segment tone (`SettingsStyle.Android.SegmentTone`): track / selected / onSelected / inactive text.
struct SettingsSegmentTone {
    let track: UIColor
    let selected: UIColor
    let onSelected: UIColor
    let inactiveText: UIColor
}

/// Bus hero and timetable colours (`SettingsStyle.Android.BusTheme`, BusStyle.kt).
struct SettingsBusTheme {
    let hero: UIColor
    let onHero: UIColor
    let heroSub: UIColor
    let heroFaint: UIColor
    let heroDivider: UIColor
    let heroBadgeBackground: UIColor
    let heroBadgeText: UIColor
    /// Route number in rows, fold button, hour label.
    let text: UIColor
    let tone: SettingsSegmentTone
}

/// One mode's hex values for a `SettingsSegmentTone`, in track / selected / onSelected / inactive order.
private struct ToneHex {
    let track: UInt32
    let selected: UInt32
    let onSelected: UInt32
    let inactiveText: UInt32

    init(_ track: UInt32, _ selected: UInt32, _ onSelected: UInt32, _ inactiveText: UInt32) {
        self.track = track
        self.selected = selected
        self.onSelected = onSelected
        self.inactiveText = inactiveText
    }
}
