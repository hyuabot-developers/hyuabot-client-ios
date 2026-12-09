//
//  CafeteriaReportSheetRow.swift
//  hyuabot
//
//  One menu in the report sheet. Tapping it expands the report choices inline, in the app's own type, instead of a
//  system menu that covers the sheet and cannot take a custom font.
//

import SnapKit
import UIKit

final class CafeteriaReportSheetRow: UIView {
    var onToggle: ((CafeteriaReportSheetRow) -> Void)?

    private let headerButton = UIControl()
    private let chevron = UIImageView()
    private let optionsStack = UIStackView()
    private let tone = SettingsStyle.Android.brandTone

    private(set) var isExpanded = false

    init(row: CafeteriaMenuRowModel, cafeteria: String, actions: [CafeteriaReportMenu.Action]) {
        super.init(frame: .zero)
        let badges = CafeteriaDisplayLogic.reportBadges(row.report).map(\.text)
        buildHeader(row: row, badges: badges)
        buildOptions(actions)
        let stack = UIStackView(arrangedSubviews: [headerButton, optionsStack])
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }

        headerButton.isAccessibilityElement = true
        headerButton.accessibilityTraits = .button
        headerButton.accessibilityLabel = ([cafeteria, row.main, row.sides] + badges).compactMap { $0 }.joined(separator: ", ")
        headerButton.accessibilityIdentifier = "cafeteria.report.sheet.row"
        headerButton.accessibilityCustomActions = actions.map { action in
            UIAccessibilityCustomAction(name: action.title) { _ in action.perform(); return true }
        }
        headerButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            onToggle?(self)
        }, for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setExpanded(_ expanded: Bool) {
        guard expanded != isExpanded else { return }
        isExpanded = expanded
        optionsStack.isHidden = !expanded
        optionsStack.alpha = expanded ? 1 : 0
        chevron.transform = expanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        headerButton.accessibilityValue = expanded ? String(localized: "cafeteria.report.sheet.expanded") : nil
    }

    private func buildHeader(row: CafeteriaMenuRowModel, badges: [String]) {
        let title = UILabel()
        title.numberOfLines = 0
        title.font = SettingsStyle.font(15, bold: true)
        let soldOut = CafeteriaDisplayLogic.isSoldOut(row.report)
        title.textColor = soldOut ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text
        title.attributedText = NSAttributedString(string: row.main).struckThrough(soldOut)
        let detail = UILabel()
        detail.numberOfLines = 0
        detail.font = SettingsStyle.font(13)
        detail.textColor = SettingsStyle.Color.secondaryText
        detail.text = ([row.sides] + badges).compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        detail.isHidden = detail.text?.isEmpty ?? true
        let labels = UIStackView(arrangedSubviews: [title, detail])
        labels.axis = .vertical
        labels.spacing = 2
        labels.isUserInteractionEnabled = false
        let chevronSymbol = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        chevron.image = UIImage(systemName: "chevron.down", withConfiguration: chevronSymbol)
        chevron.tintColor = SettingsStyle.Color.commuterFaint
        chevron.contentMode = .center
        [labels, chevron].forEach(headerButton.addSubview)
        labels.snp.makeConstraints {
            $0.top.bottom.equalToSuperview().inset(12)
            $0.leading.equalToSuperview().inset(16)
        }
        chevron.snp.makeConstraints {
            $0.centerY.equalToSuperview()
            $0.leading.equalTo(labels.snp.trailing).offset(12)
            $0.trailing.equalToSuperview().inset(16)
            $0.size.equalTo(20)
        }
    }

    private func buildOptions(_ actions: [CafeteriaReportMenu.Action]) {
        optionsStack.axis = .horizontal
        optionsStack.distribution = .fillEqually
        optionsStack.spacing = 8
        optionsStack.isLayoutMarginsRelativeArrangement = true
        optionsStack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16)
        optionsStack.isHidden = true
        optionsStack.alpha = 0
        actions.forEach { optionsStack.addArrangedSubview(makeOptionButton($0)) }
    }

    private func makeOptionButton(_ action: CafeteriaReportMenu.Action) -> UIButton {
        let foreground = action.destructive ? SettingsStyle.Color.danger : tone.selected
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = action.destructive ? SettingsStyle.Color.segmentBackground : tone.track
        config.baseForegroundColor = foreground
        config.cornerStyle = .fixed
        config.background.cornerRadius = 12
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8)
        config.image = UIImage(systemName: action.image, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold))
        config.imagePadding = 6
        config.attributedTitle = AttributedString(action.title, attributes: AttributeContainer([
            .font: SettingsStyle.font(14, bold: true), .foregroundColor: foreground,
        ]))
        config.titleLineBreakMode = .byTruncatingTail
        let button = UIButton(configuration: config, primaryAction: UIAction { _ in action.perform() })
        button.accessibilityIdentifier = "cafeteria.report.sheet.option"
        return button
    }
}
