//
//  BusQuickSettingsVC.swift
//  hyuabot
//

import SnapKit
import UIKit

final class BusQuickSettingsVC: UIViewController {
    var openHelp: (() -> Void)?
    var openInquiry: (() -> Void)?
    var updateShowSecondaryEta: ((Bool) -> Void)?
    var updateSeoulTarget: ((BusSeoulTargetStop) -> Void)?
#if DEBUG
    var updateDebugGroup: ((BusLocationGroup?) -> Void)?
    private let debugGroupButton = UIButton(type: .system)
    var debugGroup: BusLocationGroup?
#endif
    /// Measured once: re-measuring on every detent pass makes the sheet resize between taps.
    private var cachedSheetHeight: CGFloat?
    var preferredSheetHeight: CGFloat {
        if let cachedSheetHeight {
            return cachedSheetHeight
        }
        loadViewIfNeeded()
        view.layoutIfNeeded()
        let height = sheetView.contentHeight
        cachedSheetHeight = height
        return height
    }

    private let sheetView = HYUSheetView(title: String(localized: "bus.quick_settings.title"))
    private let showSecondaryEtaSwitch = UISwitch()
    private let seoulTargetButton = UIButton(type: .system)
    private var seoulTarget: BusSeoulTargetStop

    init(showSecondaryEta: Bool, seoulTarget: BusSeoulTargetStop) {
        self.seoulTarget = seoulTarget
        showSecondaryEtaSwitch.isOn = showSecondaryEta
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        updateSelectionMenu()
    }
}

extension BusQuickSettingsVC {
    private func setupUI() {
        view.addSubview(sheetView)
        sheetView.snp.makeConstraints { $0.edges.equalToSuperview() }
        sheetView.showsCloseButton(true, identifier: "bus.quick_settings.close")
        sheetView.closeButton.addTarget(self, action: #selector(onTapClose), for: .touchUpInside)
        configureControls()
        let stack = sheetView.contentStack
        stack.spacing = HYUMetrics.Layout.cardGap
        stack.addArrangedSubview(settingsGroup())
        stack.addArrangedSubview(actionButtonsRow())
    }

    @objc
    private func onTapClose() {
        dismissOrClearDuoDetail()
    }

    private func actionButtonsRow() -> UIStackView {
        let helpButton = actionButton(
            title: String(localized: "common.help"),
            image: "questionmark.circle",
            identifier: "bus.quick_settings.open_help",
            action: #selector(onTapHelp)
        )
        let inquiryButton = actionButton(
            title: String(localized: "inquiry.title"),
            image: "bubble.left.and.bubble.right",
            identifier: "bus.quick_settings.open_inquiry",
            action: #selector(onTapInquiry)
        )
        let row = UIStackView(arrangedSubviews: [helpButton, inquiryButton])
        row.axis = .horizontal
        row.spacing = 8
        row.distribution = .fillEqually
        return row
    }

    private func actionButton(title: String, image: String, identifier: String, action: Selector) -> UIButton {
        let button = HYUSheetView.actionButton(title: title, systemImage: image, identifier: identifier)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc
    private func onTapHelp() {
        dismissOrClearDuoDetail { [weak self] in
            self?.openHelp?()
        }
    }

    @objc
    private func onTapInquiry() {
        dismissOrClearDuoDetail { [weak self] in
            self?.openInquiry?()
        }
    }

    private func settingsGroup() -> UIView {
        let card = HYUSheetView.card()
        card.addArrangedSubview(switchSettingRow(
            title: String(localized: "bus.quick_settings.show_secondary_eta"),
            detail: String(localized: "bus.quick_settings.show_secondary_eta.detail"),
            control: showSecondaryEtaSwitch,
            identifier: "bus.quick_settings.show_secondary_eta_row"
        ))
        card.addArrangedSubview(HYUSheetView.separator())
        card.addArrangedSubview(valueSettingRow(
            title: String(localized: "bus.quick_settings.seoul_target"),
            detail: String(localized: "bus.quick_settings.seoul_target.detail"),
            control: seoulTargetButton,
            identifier: "bus.quick_settings.seoul_target_row"
        ))
#if DEBUG
        card.addArrangedSubview(HYUSheetView.separator())
        card.addArrangedSubview(valueSettingRow(
            title: "[DEBUG] 위치 그룹",
            detail: "GPS 대신 선택한 그룹으로 고정합니다",
            control: debugGroupButton,
            identifier: "bus.quick_settings.debug_group_row"
        ))
#endif
        return card
    }

    private func configureControls() {
        showSecondaryEtaSwitch.onTintColor = SettingsStyle.Color.accent
        showSecondaryEtaSwitch.addTarget(self, action: #selector(onChangeShowSecondaryEta), for: .valueChanged)
        configureMenuButton(seoulTargetButton)
        seoulTargetButton.isEnabled = showSecondaryEtaSwitch.isOn
#if DEBUG
        configureMenuButton(debugGroupButton)
#endif
    }

    private func configureMenuButton(_ button: UIButton) {
        var config = UIButton.Configuration.plain()
        // Same value style as the Settings dropdown rows: grey regular value + chevron.up.chevron.down.
        config.baseForegroundColor = SettingsStyle.Color.secondaryText
        config.image = UIImage(
            systemName: "chevron.up.chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        )
        config.imagePlacement = .trailing
        config.imagePadding = 4
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 0)
        button.configuration = config
        button.contentHorizontalAlignment = .trailing
        button.showsMenuAsPrimaryAction = true
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.snp.makeConstraints { $0.height.greaterThanOrEqualTo(HYUMetrics.Layout.headerButtonHitHeight) }
        // Dim title and chevron together when the row is disabled (an explicit title colour would otherwise stay blue).
        button.configurationUpdateHandler = { button in
            guard var config = button.configuration else { return }
            let color = button.isEnabled ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.chevron
            config.baseForegroundColor = color
            config.attributedTitle?.foregroundColor = color
            button.configuration = config
        }
    }

    private func switchSettingRow(title: String, detail: String, control: UISwitch, identifier: String) -> UIView {
        let row = horizontalSettingRow(title: title, detail: detail, control: control, identifier: identifier)
        control.accessibilityLabel = title
        control.accessibilityIdentifier = "\(identifier).switch"
        return row
    }

    private func valueSettingRow(title: String, detail: String, control: UIButton, identifier: String) -> UIView {
        let row = horizontalSettingRow(title: title, detail: detail, control: control, identifier: identifier)
        control.accessibilityLabel = title
        control.accessibilityIdentifier = "\(identifier).menu"
        return row
    }

    private func horizontalSettingRow(title: String, detail: String, control: UIView, identifier: String) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.layoutMargins = UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
        row.isLayoutMarginsRelativeArrangement = true
        row.accessibilityIdentifier = identifier
        row.isAccessibilityElement = false

        let titleLabel = UILabel()
        titleLabel.attributedText = SettingsStyle.attributedText(
            title,
            font: SettingsStyle.font(15, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 20
        )
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.85

        let detailLabel = UILabel()
        detailLabel.attributedText = SettingsStyle.attributedText(
            detail,
            font: SettingsStyle.font(13),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: 18
        )
        detailLabel.adjustsFontForContentSizeCategory = true
        let labels = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        labels.axis = .vertical
        labels.spacing = 2
        row.addArrangedSubview(labels)
        row.addArrangedSubview(control)
        row.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(64)
        }
        row.setContentHuggingPriority(.required, for: .vertical)
        row.setContentCompressionResistancePriority(.required, for: .vertical)
        return row
    }

    private func updateSelectionMenu() {
        seoulTargetButton.menu = UIMenu(children: BusSeoulTargetStop.allCases.map { target in
            UIAction(
                title: target.title,
                state: target == seoulTarget ? .on : .off
            ) { [weak self] _ in
                self?.selectSeoulTarget(target)
            }
        })
        updateMenuButtonTitle(seoulTargetButton, title: seoulTarget.title)
#if DEBUG
        let autoAction = UIAction(title: "자동 (GPS)", state: debugGroup == nil ? .on : .off) { [weak self] _ in
            self?.selectDebugGroup(nil)
        }
        let groupActions = BusLocationGroup.allCases.map { group in
            UIAction(title: group.rawValue, state: group == debugGroup ? .on : .off) { [weak self] _ in
                self?.selectDebugGroup(group)
            }
        }
        debugGroupButton.menu = UIMenu(children: [autoAction] + groupActions)
        updateMenuButtonTitle(debugGroupButton, title: debugGroup?.rawValue ?? "자동 (GPS)")
#endif
    }

#if DEBUG
    private func selectDebugGroup(_ group: BusLocationGroup?) {
        debugGroup = group
        updateSelectionMenu()
        updateDebugGroup?(group)
    }
#endif

    private func updateMenuButtonTitle(_ button: UIButton, title: String) {
        var config = button.configuration
        config?.attributedTitle = AttributedString(title, attributes: AttributeContainer([
            .font: SettingsStyle.font(16),
            .foregroundColor: button.isEnabled ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.chevron
        ]))
        button.configuration = config
        button.accessibilityValue = title
    }

    private func selectSeoulTarget(_ target: BusSeoulTargetStop) {
        seoulTarget = target
        updateSelectionMenu()
        updateSeoulTarget?(target)
    }

    @objc
    private func onChangeShowSecondaryEta() {
        seoulTargetButton.isEnabled = showSecondaryEtaSwitch.isOn
        updateShowSecondaryEta?(showSecondaryEtaSwitch.isOn)
    }
}
