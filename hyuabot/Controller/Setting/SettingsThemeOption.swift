//
//  SettingsThemeOption.swift
//  hyuabot
//
//  Theme choices for the settings theme dropdown (stored as `themeID`: 0 system, 1 light, 2 dark).
//

import Foundation

enum SettingsThemeOption {
    static let themeKeys = ["setting.c.theme_system", "setting.c.theme_light", "setting.c.theme_dark"]
    static let themeNames = ["system", "light", "dark"]

    static func title(for themeID: Int) -> String {
        let key = themeKeys.indices.contains(themeID) ? themeKeys[themeID] : themeKeys[0]
        return String(localized: String.LocalizationValue(key))
    }
}
