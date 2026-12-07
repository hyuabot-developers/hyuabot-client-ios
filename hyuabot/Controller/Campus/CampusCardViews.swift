//
//  CampusCardViews.swift
//  hyuabot
//
//  Android CampusScreen.kt sections: SectionHeading, EventsSection, ToolsSection and SupportSection.
//

import SnapKit
import UIKit

/// SectionHeading: a 16pt gap that VoiceOver reads as a heading; nothing is drawn.
final class CampusSectionHeadingView: UIView {
    init(title: String) {
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityLabel = title
        accessibilityTraits = .header
        snp.makeConstraints { $0.height.equalTo(16) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// ToolTile: a card with a 24pt primary icon over a centered 14 bold label (up to two lines), at least 80 tall.
final class CampusToolTileControl: UIControl {
    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? SettingsStyle.Color.separator : SettingsStyle.Color.card }
    }

    init(title: String, symbol: String) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title

        let icon = UIImageView(image: UIImage(
            systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Color.link
        icon.contentMode = .center
        icon.snp.makeConstraints { $0.size.equalTo(24) }
        let label = campusLabel(title, font: SettingsStyle.font(14, bold: true), color: SettingsStyle.Color.text,
                                lineHeight: 18, lines: 2, alignment: .center)
        let column = UIStackView(arrangedSubviews: [icon, label])
        column.axis = .vertical
        column.alignment = .center
        column.spacing = 8
        column.isUserInteractionEnabled = false
        addSubview(column)
        column.snp.makeConstraints {
            $0.centerY.equalToSuperview()
            $0.top.greaterThanOrEqualToSuperview().offset(8)
            $0.leading.trailing.equalToSuperview().inset(4)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(80) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// A row of the support card: a 32pt brandTint tile with an 18pt primary icon and a 16/20 label.
/// Only donate has a trailing ↗; no row has a chevron.
final class CampusSupportRowControl: UIControl {
    let divider = UIView()

    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? SettingsStyle.Color.separator : .clear }
    }

    init(title: String, symbol: String, external: Bool = false) {
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title

        let tile = UIView()
        tile.backgroundColor = SettingsStyle.Android.brandTint
        tile.layer.cornerRadius = 9
        tile.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(
            systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Color.link
        icon.contentMode = .center
        tile.addSubview(icon)
        icon.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(18) }
        let label = campusLabel(title, font: SettingsStyle.font(16), color: SettingsStyle.Color.text, lineHeight: 20, lines: 2)
        let content = UIView()
        content.isUserInteractionEnabled = false
        [tile, label, divider].forEach(content.addSubview)
        addSubview(content)
        content.snp.makeConstraints { $0.edges.equalToSuperview() }
        divider.backgroundColor = SettingsStyle.Android.outlineVariant
        divider.snp.makeConstraints {
            $0.top.trailing.equalToSuperview()
            $0.leading.equalTo(label)
            $0.height.equalTo(1)
        }
        tile.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(16)
            $0.centerY.equalToSuperview()
            $0.size.equalTo(32)
        }
        var labelEnd = content.snp.trailing
        var trailingInset: CGFloat = 16
        if external {
            let arrow = UIImageView(image: UIImage(
                systemName: "arrow.up.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
            ))
            arrow.tintColor = SettingsStyle.Android.iconTertiary
            arrow.contentMode = .center
            content.addSubview(arrow)
            arrow.snp.makeConstraints {
                $0.trailing.equalToSuperview().inset(16)
                $0.centerY.equalToSuperview()
                $0.size.equalTo(14)
            }
            labelEnd = arrow.snp.leading
            trailingInset = 8
        }
        label.snp.makeConstraints {
            $0.leading.equalTo(tile.snp.trailing).offset(12)
            $0.trailing.lessThanOrEqualTo(labelEnd).offset(-trailingInset)
            $0.top.greaterThanOrEqualToSuperview().offset(12)
            $0.centerY.equalToSuperview()
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// The support card: rows stacked with a divider before every row except the first, starting where the text starts.
final class CampusSupportGroupView: UIView {
    init(rows: [CampusSupportRowControl]) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        let stack = UIStackView(arrangedSubviews: rows)
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
        rows.first?.divider.isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// EventRow: day number and weekday, then the title, meta and a brandTint badge pill.
final class CampusEventRowControl: UIControl {
    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? SettingsStyle.Color.separator : .clear }
    }

    init(event: CampusEvent, showsDivider: Bool, locale: Locale = .current) {
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = CampusText.rowDescription(event)

        let dateColumn = Self.makeDateColumn(event, locale: locale)
        let texts = Self.makeTexts(event)
        let pill = Self.makePill(event)

        let bodyRow = UIStackView(arrangedSubviews: [texts, pill])
        bodyRow.axis = .horizontal
        bodyRow.alignment = .center
        bodyRow.spacing = 12

        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Android.outlineVariant
        divider.isHidden = !showsDivider

        let content = UIView()
        content.isUserInteractionEnabled = false
        [dateColumn, divider, bodyRow].forEach(content.addSubview)
        addSubview(content)
        content.snp.makeConstraints { $0.edges.equalToSuperview() }
        dateColumn.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(16)
            $0.width.equalTo(26)
            $0.centerY.equalToSuperview()
        }
        divider.snp.makeConstraints {
            $0.top.trailing.equalToSuperview()
            $0.leading.equalTo(dateColumn.snp.trailing).offset(12)
            $0.height.equalTo(1)
        }
        bodyRow.snp.makeConstraints {
            $0.leading.equalTo(divider)
            $0.trailing.equalToSuperview().inset(16)
            $0.top.equalToSuperview().offset(10)
            $0.bottom.equalToSuperview().inset(10)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(56) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The day number over the short weekday.
    private static func makeDateColumn(_ event: CampusEvent, locale: Locale) -> UIStackView {
        let weekday: String = {
            guard let date = event.startDate else { return "" }
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.timeZone = CommuterBusLogic.timeZone
            formatter.setLocalizedDateFormatFromTemplate("EEE")
            return formatter.string(from: date)
        }()
        let day = campusLabel(String(event.startDay), font: SettingsStyle.monospacedDigitFont(17, bold: true),
                              color: SettingsStyle.Color.text, lineHeight: 22, lines: 1)
        let weekdayLabel = campusLabel(weekday, font: SettingsStyle.font(12), color: SettingsStyle.Color.secondaryText,
                                       lineHeight: 16, lines: 1)
        let dateColumn = UIStackView(arrangedSubviews: [day, weekdayLabel])
        dateColumn.axis = .vertical
        dateColumn.alignment = .leading
        return dateColumn
    }

    /// The title over the meta line; it gives way to the badge pill.
    private static func makeTexts(_ event: CampusEvent) -> UIStackView {
        let title = campusLabel(event.title, font: SettingsStyle.font(14, bold: true), color: SettingsStyle.Color.text,
                                lineHeight: 20, lines: 2)
        let meta = campusLabel(event.meta, font: SettingsStyle.monospacedDigitFont(13), color: SettingsStyle.Color.secondaryText,
                               lineHeight: 18, lines: 2)
        let texts = UIStackView(arrangedSubviews: [title, meta])
        texts.axis = .vertical
        texts.spacing = 2
        texts.setContentHuggingPriority(.init(1), for: .horizontal)
        texts.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return texts
    }

    /// The brandTint badge pill; it grows with the text.
    private static func makePill(_ event: CampusEvent) -> UIView {
        let pill = UIView()
        pill.backgroundColor = SettingsStyle.Android.brandTint
        pill.layer.cornerRadius = 11
        let pillLabel = campusLabel(CampusText.badge(event.badge), font: SettingsStyle.monospacedDigitFont(12, bold: true),
                                    color: SettingsStyle.Color.link, lineHeight: 22, lines: 1)
        pillLabel.setContentHuggingPriority(.required, for: .horizontal)
        pillLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        pill.addSubview(pillLabel)
        pillLabel.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(8)
        }
        pill.snp.makeConstraints { $0.height.greaterThanOrEqualTo(22) }
        pill.setContentHuggingPriority(.required, for: .horizontal)
        pill.setContentCompressionResistancePriority(.required, for: .horizontal)
        return pill
    }
}

/// The upcoming-events card (commuter campus only). Every row opens the calendar.
final class CampusEventsCardView: UIView {
    let rows: [CampusEventRowControl]

    init(events: [CampusEvent]) {
        rows = events.enumerated().map { CampusEventRowControl(event: $1, showsDivider: $0 > 0) }
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        let stack = UIStackView(arrangedSubviews: rows)
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
