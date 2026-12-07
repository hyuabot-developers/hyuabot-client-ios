//
//  SettingVC.swift
//  hyuabot
//

import SnapKit
import UIKit

final class SettingVC: UIViewController, SettingsStyledScreen {
    private let scrollView = UIScrollView()
    private var scrollLeadingConstraint: Constraint?
    private var scrollTrailingConstraint: Constraint?
    private let contentStack = UIStackView()
    let campusCard = SettingsCampusCardView()
    private let analyticsSwitch = UISwitch()
    private(set) var themeRow: SettingsTileRowView?
    private(set) var languageRow: SettingsTileRowView?
    private(set) var startScreenRow: SettingsTileRowView?

    override func viewDidLoad() {
        super.viewDidLoad()
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        navigationItem.title = String(localized: "tabbar.setting")
        if UserDefaults.standard.integer(forKey: "campusID") == 0 {
            UserDefaults.standard.set(2, forKey: "campusID")
            UserDefaults(suiteName: "group.net.jaram.hyuabot")?.set(2, forKey: "campusID")
        }
        buildLayout()
        campusCard.setCampusID(UserDefaults.standard.integer(forKey: "campusID"))
        campusCard.onSelectCampus = { [weak self] in self?.applyCampus($0) }
        analyticsSwitch.accessibilityIdentifier = "setting.analytics_switch"
        analyticsSwitch.isOn = AnalyticsManager.isCollectionEnabled
        analyticsSwitch.addAction(UIAction { [weak self] action in
            guard let toggle = action.sender as? UISwitch else { return }
            self?.setAnalyticsConsent(toggle.isOn)
        }, for: .valueChanged)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.setting)
        if CoachMarkManager.shared.shouldShowPage("setting") {
            DispatchQueue.main.async { [weak self] in self?.presentSettingsCoachMarks() }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safe = duoHorizontalSafeInsets
        scrollLeadingConstraint?.update(offset: safe.left)
        scrollTrailingConstraint?.update(offset: -safe.right)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        SettingsNavigationStyle.screenWillAppear(self)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        SettingsToastView.dismiss(in: navigationController?.view ?? view)
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    private func buildLayout() {
        view.backgroundColor = SettingsStyle.Color.background
        scrollView.alwaysBounceVertical = true
        scrollView.alwaysBounceHorizontal = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.isDirectionalLockEnabled = true
        scrollView.clipsToBounds = true
        scrollView.accessibilityIdentifier = "setting.scroll"
        scrollView.contentInsetAdjustmentBehavior = .automatic
        view.addSubview(scrollView)
        scrollView.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            scrollLeadingConstraint = make.leading.equalToSuperview().constraint
            scrollTrailingConstraint = make.trailing.equalToSuperview().constraint
        }
        contentStack.axis = .vertical
        contentStack.spacing = 0
        scrollView.addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.edges.equalTo(scrollView.contentLayoutGuide)
            $0.width.equalTo(scrollView.frameLayoutGuide)
        }
        setContentScrollView(scrollView, for: .top)
        buildCampusSection()
        buildDisplaySection()
        buildPrivacySection()
        buildSupportSection()
        #if DEBUG
        buildDebugSection()
        #endif
        buildFooter()
    }

    private func buildCampusSection() {
        contentStack.addArrangedSubview(SettingsHeadingSpacerView(title: String(localized: "setting.c.campus_label")))
        contentStack.addArrangedSubview(inset(campusCard))
    }

    private func buildDisplaySection() {
        contentStack.addArrangedSubview(SettingsHeadingSpacerView(title: String(localized: "setting.c.section_display")))
        let card = SettingsTileCardView()
        let theme = SettingsTileRowView(
            symbolName: "circle.lefthalf.filled",
            title: String(localized: "setting.c.theme"),
            accessory: .dropdown(SettingsThemeOption.title(for: UserDefaults.standard.integer(forKey: "themeID"))),
            first: true
        )
        theme.accessibilityIdentifier = "setting.theme_row"
        theme.addAction(UIAction { _ in
            AnalyticsManager.logSelect(.settingSelectRow, type: .listItem, name: "setting.theme")
        }, for: .menuActionTriggered)
        themeRow = theme
        updateThemeMenu()
        card.addRow(theme)
        let startRow = SettingsTileRowView(
            symbolName: "house",
            title: String(localized: "setting.c.start_screen"),
            accessory: .dropdown(AppStartScreen.current().title),
            first: false
        )
        startRow.accessibilityIdentifier = "setting.start_screen"
        startRow.addAction(UIAction { _ in
            AnalyticsManager.logSelect(.settingSelectRow, type: .listItem, name: "setting.start_screen")
        }, for: .menuActionTriggered)
        startScreenRow = startRow
        updateStartScreenMenu()
        card.addRow(startRow)
        let locale = Locale.current.localizedString(forIdentifier: Bundle.main.preferredLocalizations.first ?? "ko") ?? ""
        let row = SettingsTileRowView(
            symbolName: "globe",
            title: String(localized: "setting.c.language"),
            accessory: .value(locale, external: true),
            first: false
        )
        row.setExternalHint(String(localized: "setting.c.open_in_system"))
        row.accessibilityIdentifier = "setting.language"
        row.onTap = {
            AnalyticsManager.logSelect(.settingSelectRow, type: .listItem, name: "setting.language")
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        }
        languageRow = row
        card.addRow(row)
        contentStack.addArrangedSubview(inset(card))
    }

    private func buildPrivacySection() {
        contentStack.addArrangedSubview(SettingsHeadingSpacerView(title: String(localized: "setting.c.section_privacy")))
        let card = SettingsTileCardView()
        card.addRow(SettingsTileRowView(
            symbolName: "chart.bar.xaxis",
            title: String(localized: "setting.c.analytics"),
            subtitle: String(localized: "setting.c.analytics_summary"),
            accessory: .toggle(analyticsSwitch),
            first: true,
            tall: true
        ))
        card.addRow(makeActionRow(
            "checkmark.shield", "setting.c.privacy_policy", .external, "setting.privacy_policy"
        ) { $0.openPrivacyPolicy() })
        contentStack.addArrangedSubview(inset(card))
    }

    private func buildSupportSection() {
        contentStack.addArrangedSubview(SettingsHeadingSpacerView(title: String(localized: "setting.c.section_help")))
        let card = SettingsTileCardView()
        card.addRow(makeActionRow(
            "questionmark.circle", "setting.c.help", .external, "setting.help", first: true
        ) { $0.openHelp() })
        card.addRow(makeActionRow(
            "sparkles", "setting.c.coachmark_reset",
            .action(String(localized: "setting.c.coachmark_reset_action")), "setting.coachmark.reset"
        ) { controller in
            controller.resetCoachMarks()
            SettingsToastView.show(
                message: String(localized: "setting.c.coachmark_reset_complete"),
                in: controller.navigationController?.view ?? controller.view
            )
        })
        card.addRow(makeActionRow(
            "doc.text", "setting.c.licenses", .none, "setting.open_source_licenses"
        ) { controller in
            let licenses = OpenSourceLicensesVC()
            licenses.hidesBottomBarWhenPushed = true
            controller.navigationController?.pushViewController(licenses, animated: true)
        })
        contentStack.addArrangedSubview(inset(card))
    }

    #if DEBUG
    /// iOS-only debug entry (no Android counterpart); kept after Help in its own card.
    private func buildDebugSection() {
        contentStack.addArrangedSubview(SettingsHeadingSpacerView(title: String(localized: "setting.section.debug")))
        let card = SettingsTileCardView()
        card.addRow(makeActionRow(
            "birthday.cake", "setting.debug.birthday", .none, "setting.debug.birthday", first: true
        ) { BirthdayVC.present(from: $0, ignoreHideFlag: true) })
        contentStack.addArrangedSubview(inset(card))
    }
    #endif

    private func buildFooter() {
        let info = Bundle.main.infoDictionary
        let localized = Bundle.main.localizedInfoDictionary
        let appName = (localized?["CFBundleDisplayName"] as? String)
            ?? (info?["CFBundleDisplayName"] as? String)
            ?? (info?["CFBundleName"] as? String) ?? ""
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        contentStack.addArrangedSubview(SettingsAppInfoFooterView(
            appName: appName,
            versionText: String(format: String(localized: "setting.c.version_format"), version),
            developerText: String(localized: "setting.c.developer_footer")
        ))
    }

    /// Cards sit 20pt in from the screen edges (SettingParts.kt SettingsCard).
    private func inset(_ content: UIView) -> UIView {
        let container = UIView()
        container.addSubview(content)
        content.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(20)
        }
        return container
    }

    private func makeActionRow(
        _ symbol: String,
        _ titleKey: String,
        _ accessory: SettingsTileRowAccessory,
        _ analyticsName: String,
        first: Bool = false,
        action: @escaping (SettingVC) -> Void
    ) -> SettingsTileRowView {
        let row = SettingsTileRowView(
            symbolName: symbol,
            title: String(localized: String.LocalizationValue(titleKey)),
            accessory: accessory,
            first: first
        )
        row.accessibilityIdentifier = analyticsName
        row.onTap = { [weak self] in
            guard let self else { return }
            AnalyticsManager.logSelect(.settingSelectRow, type: .listItem, name: analyticsName)
            action(self)
        }
        return row
    }
}
