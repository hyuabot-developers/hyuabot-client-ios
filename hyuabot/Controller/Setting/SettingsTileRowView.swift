//
//  SettingsTileRowView.swift
//  hyuabot
//
//  Settings rows drawn like Android's SettingParts.kt: a 32pt brandTint tile, the text area with a
//  1pt divider on top (except the first row), and a trailing accessory.
//

import SnapKit
import UIKit

/// Icon tile (SettingParts.kt IconTile): 32, radius 9, brandTint, 18pt glyph in primary.
final class SettingsBrandTileView: UIView {
    init(symbolName: String, size: CGFloat = 32, glyphSize: CGFloat = 18) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Android.brandTint
        layer.cornerRadius = 9
        layer.cornerCurve = .continuous
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        let image = UIImageView(image: UIImage(
            systemName: symbolName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: glyphSize - 2, weight: .regular)
        ))
        image.tintColor = SettingsStyle.Color.accent
        image.contentMode = .scaleAspectFit
        addSubview(image)
        snp.makeConstraints { $0.size.equalTo(size) }
        image.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.size.equalTo(glyphSize)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// M3 radio mark (SettingParts.kt RadioMark): 20 circle, 2 border, 10 inner dot. Decorative.
final class SettingsRadioMarkView: UIView {
    private let dot = UIView()

    var isSelected = false {
        didSet { updateColors() }
    }

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        layer.cornerRadius = 10
        layer.borderWidth = 2
        dot.layer.cornerRadius = 5
        addSubview(dot)
        snp.makeConstraints { $0.size.equalTo(20) }
        dot.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.size.equalTo(10)
        }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.updateColors() }
        updateColors()
    }

    private func updateColors() {
        let color = isSelected ? SettingsStyle.Color.accent : SettingsStyle.Android.outline
        layer.borderColor = color.resolvedColor(with: traitCollection).cgColor
        dot.backgroundColor = color
        dot.isHidden = !isSelected
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

enum SettingsTileRowAccessory {
    case none
    /// ↗ (14, iconTertiary).
    case external
    /// Value in bodyLarge onSurfaceVariant, then ↗ when `external`.
    case value(String, external: Bool)
    /// Value plus chevron.up.chevron.down; the row opens its `menu` (iOS pop-up button style).
    case dropdown(String)
    /// Bold primary label such as "초기화".
    case action(String)
    case toggle(UISwitch)
}

/// One settings row (SettingParts.kt SettingRow): minimum 44 (60 when tall), 16 leading, tile 32, gap 12,
/// text area with 4 top/bottom and 16 trailing padding, items 8 apart.
final class SettingsTileRowView: UIButton {
    var onTap: (() -> Void)?
    private let accessory: SettingsTileRowAccessory
    private let titleText: String
    private var rowValueLabel: UILabel?
    private var rowSubtitleLabel: UILabel?
    /// Value or action text on the trailing side; it truncates before the title does.
    private var trailingTextLabel: UILabel?
    private let separator = UIView()
    private let row = UIStackView()
    /// Clear point at the trailing chevron that the dropdown menu opens from, so the row itself stays visible
    /// while the menu is shown (a UIButton menu otherwise lifts the whole button out of the card).
    private let menuAnchor = UIView()

    init(
        symbolName: String,
        title: String,
        subtitle: String? = nil,
        accessory: SettingsTileRowAccessory = .none,
        first: Bool,
        tall: Bool = false
    ) {
        self.accessory = accessory
        titleText = title
        super.init(frame: .zero)
        let textArea = makeTextArea(symbolName: symbolName, minHeight: tall ? 60 : 44, first: first)
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isUserInteractionEnabled = false
        textArea.addSubview(row)
        row.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview().inset(4)
            make.leading.equalToSuperview()
            make.trailing.equalToSuperview().inset(16)
        }
        row.addArrangedSubview(makeLabels(title: title, subtitle: subtitle))
        appendAccessory(to: row)
        reserveTrailingTextWidth()
        isAccessibilityElement = true
        accessibilityTraits = .button
        updateAccessibilityLabel()
        addTarget(self, action: #selector(didTap), for: .touchUpInside)
        if case let .toggle(toggle) = accessory {
            isAccessibilityElement = false
            accessibilityElements = [toggle]
            toggle.onTintColor = SettingsStyle.Color.accent
            toggle.accessibilityLabel = title
            toggle.accessibilityHint = subtitle
        }
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            self.updateAxis()
        }
        updateAxis()
    }

    /// Leading brand tile plus the text area (top divider unless `first`) that holds the row content.
    private func makeTextArea(symbolName: String, minHeight: CGFloat, first: Bool) -> UIView {
        let tile = SettingsBrandTileView(symbolName: symbolName)
        addSubview(tile)
        tile.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        let textArea = UIView()
        textArea.isUserInteractionEnabled = false
        addSubview(textArea)
        textArea.snp.makeConstraints { make in
            make.leading.equalTo(tile.snp.trailing).offset(12)
            make.top.bottom.trailing.equalToSuperview()
            make.height.greaterThanOrEqualTo(minHeight)
        }
        separator.backgroundColor = SettingsStyle.Android.outlineVariant
        separator.isHidden = first
        textArea.addSubview(separator)
        separator.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.height.equalTo(1)
        }
        return textArea
    }

    /// Title (and optional subtitle). The title outranks a trailing value in compression resistance, so a long
    /// value truncates instead of squeezing the title to nothing.
    private func makeLabels(title: String, subtitle: String?) -> UIStackView {
        let labels = UIStackView()
        labels.axis = .vertical
        labels.spacing = 2
        let titleLabel = makeLabel(title, font: SettingsStyle.font(16), color: SettingsStyle.Color.text)
        titleLabel.numberOfLines = 0
        titleLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        labels.addArrangedSubview(titleLabel)
        if let subtitle {
            let label = makeLabel(subtitle, font: SettingsStyle.font(13), color: SettingsStyle.Color.secondaryText)
            label.numberOfLines = 0
            rowSubtitleLabel = label
            labels.addArrangedSubview(label)
        }
        labels.setContentHuggingPriority(.defaultLow, for: .horizontal)
        labels.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        return labels
    }

    /// Keeps at least 40% of the row for the trailing text (or its full width if shorter), just above the title's
    /// compression resistance, so a long title wraps rather than hiding the value completely.
    private func reserveTrailingTextWidth() {
        trailingTextLabel?.snp.makeConstraints { make in
            make.width.greaterThanOrEqualTo(row.snp.width).multipliedBy(0.4).priority(760)
        }
    }

    /// At accessibility text sizes a value / dropdown / action accessory moves under the title so both stay
    /// readable (like SettingsCampusCardView); toggles and the bare ↗ mark stay trailing.
    private func updateAxis() {
        let stacks: Bool
        switch accessory {
        case .value, .dropdown, .action: stacks = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        case .none, .external, .toggle: stacks = false
        }
        row.axis = stacks ? .vertical : .horizontal
        row.alignment = stacks ? .leading : .center
        row.spacing = stacks ? 2 : 8
        rowValueLabel?.numberOfLines = stacks ? 0 : 1
    }

    /// Updates the trailing value (dropdown / value rows) or the subtitle (theme row).
    func setValueText(_ text: String) {
        rowValueLabel?.text = text
        updateAccessibilityLabel()
    }

    func setSubtitleText(_ text: String) {
        rowSubtitleLabel?.text = text
        updateAccessibilityLabel()
    }

    private func updateAccessibilityLabel() {
        var parts = [titleText]
        if let subtitle = rowSubtitleLabel?.text { parts.append(subtitle) }
        if let value = rowValueLabel?.text { parts.append(value) }
        switch accessory {
        case .external, .value(_, external: true):
            parts.append(String(localized: "setting.c.open_in_browser"))
        case let .action(text):
            parts.append(text)
        default:
            break
        }
        accessibilityLabel = parts.joined(separator: ", ")
    }

    /// Replaces the default "open in browser" hint (the language row opens iOS Settings).
    func setExternalHint(_ hint: String) {
        var parts = [titleText]
        if let value = rowValueLabel?.text { parts.append(value) }
        parts.append(hint)
        accessibilityLabel = parts.joined(separator: ", ")
    }

    private func appendAccessory(to row: UIStackView) {
        switch accessory {
        case .none:
            break
        case .external:
            row.addArrangedSubview(externalMark())
        case let .value(text, external):
            let label = trailingLabel(text)
            rowValueLabel = label
            row.addArrangedSubview(external ? trailingGroup([label, externalMark()]) : label)
        case let .dropdown(text):
            let label = trailingLabel(text)
            rowValueLabel = label
            let arrow = UIImageView(image: UIImage(
                systemName: "chevron.up.chevron.down",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
            ))
            arrow.tintColor = SettingsStyle.Color.secondaryText
            arrow.contentMode = .center
            arrow.isUserInteractionEnabled = false
            arrow.snp.makeConstraints { $0.size.equalTo(16) }
            row.addArrangedSubview(trailingGroup([label, arrow]))
            menuAnchor.isUserInteractionEnabled = false
            addSubview(menuAnchor)
            menuAnchor.snp.makeConstraints { make in
                make.center.equalTo(arrow)
                make.size.equalTo(1)
            }
            showsMenuAsPrimaryAction = true
        case let .action(text):
            let label = trailingLabel(text)
            label.font = SettingsStyle.font(16, bold: true)
            label.textColor = SettingsStyle.Color.accent
            row.addArrangedSubview(label)
        case let .toggle(toggle):
            toggle.setContentHuggingPriority(.required, for: .horizontal)
            toggle.setContentCompressionResistancePriority(.required, for: .horizontal)
            row.addArrangedSubview(toggle)
        }
    }

    private func makeLabel(_ text: String, font: UIFont, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.adjustsFontForContentSizeCategory = true
        label.isUserInteractionEnabled = false
        return label
    }

    /// Trailing value: hugs its text but gives way to the title (tail truncation) when space runs out.
    private func trailingLabel(_ text: String) -> UILabel {
        let label = makeLabel(text, font: SettingsStyle.font(16), color: SettingsStyle.Color.secondaryText)
        label.lineBreakMode = .byTruncatingTail
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        trailingTextLabel = label
        return label
    }

    /// Value label plus its trailing glyph, kept together on one line.
    private func trailingGroup(_ views: [UIView]) -> UIStackView {
        let group = UIStackView(arrangedSubviews: views)
        group.spacing = 4
        group.alignment = .center
        group.setContentHuggingPriority(.required, for: .horizontal)
        group.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return group
    }

    private func externalMark() -> UIImageView {
        let view = UIImageView(image: UIImage(
            systemName: "arrow.up.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        ))
        view.tintColor = SettingsStyle.Android.iconTertiary
        view.contentMode = .center
        view.isUserInteractionEnabled = false
        view.setContentHuggingPriority(.required, for: .horizontal)
        view.setContentCompressionResistancePriority(.required, for: .horizontal)
        view.snp.makeConstraints { $0.size.equalTo(14) }
        return view
    }

    override func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        previewForHighlightingMenuWithConfiguration configuration: UIContextMenuConfiguration
    ) -> UITargetedPreview? {
        anchoredMenuPreview() ?? super.contextMenuInteraction(
            interaction, previewForHighlightingMenuWithConfiguration: configuration
        )
    }

    override func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        previewForDismissingMenuWithConfiguration configuration: UIContextMenuConfiguration
    ) -> UITargetedPreview? {
        anchoredMenuPreview() ?? super.contextMenuInteraction(
            interaction, previewForDismissingMenuWithConfiguration: configuration
        )
    }

    private func anchoredMenuPreview() -> UITargetedPreview? {
        guard case .dropdown = accessory, menuAnchor.window != nil else { return nil }
        let parameters = UIPreviewParameters()
        parameters.backgroundColor = .clear
        return UITargetedPreview(view: menuAnchor, parameters: parameters)
    }

    @objc
    private func didTap() {
        onTap?()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if case let .toggle(toggle) = accessory {
            let togglePoint = convert(point, to: toggle)
            if toggle.bounds.contains(togglePoint) {
                return toggle.hitTest(togglePoint, with: event)
            }
        }
        return super.hitTest(point, with: event)
    }

    override var isHighlighted: Bool {
        didSet {
            if case .toggle = accessory {
                backgroundColor = .clear
            } else {
                backgroundColor = isHighlighted ? SettingsStyle.Color.separator.withAlphaComponent(0.6) : .clear
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// Card that stacks `SettingsTileRowView`s (SettingParts.kt SettingsCard): radius 16, no inner dividers
/// (each row draws its own).
final class SettingsTileCardView: UIView {
    private let stack = UIStackView()

    init() {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    func addRow(_ row: UIView) {
        stack.addArrangedSubview(row)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// Invisible section heading (StateBlocks.kt SectionHeading): a 16pt gap that VoiceOver reads as a header.
final class SettingsHeadingSpacerView: UIView {
    init(title: String, height: CGFloat = 16) {
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityLabel = title
        accessibilityTraits = .header
        snp.makeConstraints { $0.height.equalTo(height) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
