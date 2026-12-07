//
//  SettingVC+Actions.swift
//  hyuabot
//
//  SettingVC's menus and row actions: theme / start-screen menus, campus and theme changes, help and
//  privacy pages, and the settings coach marks.
//

import SafariServices
import UIKit
import WidgetKit

extension SettingVC {
    func updateThemeMenu() {
        let current = UserDefaults.standard.integer(forKey: "themeID")
        themeRow?.setValueText(SettingsThemeOption.title(for: current))
        let actions = SettingsThemeOption.themeKeys.indices.map { themeID in
            let identifier = "setting.theme_option.\(SettingsThemeOption.themeNames[themeID])"
            let action = UIAction(
                title: SettingsThemeOption.title(for: themeID),
                identifier: UIAction.Identifier(identifier),
                state: themeID == current ? .on : .off
            ) { [weak self] _ in
                self?.applyTheme(themeID)
            }
            action.accessibilityIdentifier = identifier
            return action
        }
        themeRow?.menu = UIMenu(children: actions)
    }

    func updateStartScreenMenu() {
        let current = AppStartScreen.current()
        startScreenRow?.setValueText(current.title)
        // Android order: shuttle, bus, subway, cafeteria.
        let order: [AppStartScreen] = [.shuttle, .bus, .subway, .cafeteria]
        let actions = order.map { screen in
            let identifier = "setting.start_screen_option.\(screen)"
            let action = UIAction(
                title: screen.title,
                identifier: UIAction.Identifier(identifier),
                state: screen == current ? .on : .off
            ) { [weak self] _ in
                AppStartScreen.save(screen)
                self?.updateStartScreenMenu()
            }
            action.accessibilityIdentifier = identifier
            return action
        }
        startScreenRow?.menu = UIMenu(children: actions)
    }

    func applyCampus(_ campusID: Int) {
        let campusName = campusID == 1 ? String(localized: "campus.seoul") : String(localized: "campus.erica")
        AnalyticsManager.logSelect(.settingSelectCampus, type: .menu, name: campusID == 1 ? "seoul" : "erica")
        UserDefaults.standard.set(campusID, forKey: "campusID")
        UserDefaults(suiteName: "group.net.jaram.hyuabot")?.set(campusID, forKey: "campusID")
        WidgetCenter.shared.reloadTimelines(ofKind: "CafeteriaWidget")
        SettingsToastView.show(
            message: String(format: String(localized: "setting.c.campus_changed"), campusName),
            in: navigationController?.view ?? view,
            icon: .none
        )
    }

    func applyTheme(_ themeID: Int) {
        let name = ["system", "light", "dark"].indices.contains(themeID) ? ["system", "light", "dark"][themeID] : "system"
        AnalyticsManager.logSelect(.settingSelectTheme, type: .menu, name: name)
        UserDefaults.standard.set(themeID, forKey: "themeID")
        updateThemeMenu()
        let style: UIUserInterfaceStyle = themeID == 1 ? .light : themeID == 2 ? .dark : .unspecified
        view.window?.overrideUserInterfaceStyle = style
        tabBarController?.setNeedsStatusBarAppearanceUpdate()
    }

    func setAnalyticsConsent(_ isEnabled: Bool) { AnalyticsManager.setCollectionEnabled(isEnabled) }

    func openHelp() {
        let lang = Bundle.main.preferredLocalizations.first ?? "ko"
        let localePath = lang.hasPrefix("en") ? "en/" : lang.hasPrefix("ja") ? "ja/" : lang.hasPrefix("zh") ? "zh-Hans/" : ""
        guard let url = URL(string: "https://hyuabot-developers.github.io/\(localePath)docs/ios") else { return }
        let safari = SFSafariViewController(url: url)
        safari.dismissButtonStyle = .close
        present(safari, animated: true)
    }

    func openPrivacyPolicy() {
        guard let url = URL(string: "https://hyuabot-developers.github.io/privacy-policy") else { return }
        let safari = SFSafariViewController(url: url)
        safari.dismissButtonStyle = .close
        present(safari, animated: true)
    }

    func resetCoachMarks() { CoachMarkManager.shared.resetAll() }

    func presentSettingsCoachMarks() {
        let items = [
            CoachMarkItem(
                id: "setting.0",
                targetView: campusCard,
                title: String(localized: "coach.setting.campus.title"),
                message: String(localized: "coach.setting.campus.message")
            ),
            CoachMarkItem(
                id: "setting.1",
                targetView: themeRow ?? campusCard,
                title: String(localized: "coach.setting.theme.title"),
                message: String(localized: "coach.setting.theme.message")
            ),
            CoachMarkItem(
                id: "setting.2",
                targetView: languageRow ?? campusCard,
                title: String(localized: "coach.setting.language.title"),
                message: String(localized: "coach.setting.language.message")
            )
        ]
        presentCoachMarks(pageId: "setting", items: items)
    }
}
