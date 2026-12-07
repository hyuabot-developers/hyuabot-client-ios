//
//  BusTimetableHourBlockCell.swift
//  hyuabot
//
//  Android BusTimetableScreen.kt HourBlock: an hour column (min 44, 16 down, "%d시" titleSmall tnum, in the route
//  theme colour when it holds the next bus, "자정 이후" under trips before 04:00) and a 4-column grid (3 in
//  large-font mode) of minute cells, 6 apart. Row padding 20 / 12, hour blocks split by a full-width divider.
//  iOS keeps white cells on the grey page (like the shuttle timetable); the next bus fills with the route's hero colour.
//

import SnapKit
import UIKit

final class BusTimetableHourBlockCell: UITableViewCell {
    static let reuseIdentifier = "BusTimetableHourBlockCell"
    static let cellMinHeight: CGFloat = 52
    static let gridSpacing: CGFloat = 6
    static let hourColumnWidth: CGFloat = 44

    private let divider = UIView()
    private let hourStack = UIStackView()
    private let hourLabel = UILabel()
    private let midnightLabel = UILabel()
    private let grid = UIStackView()
    private var topConstraint: Constraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        divider.backgroundColor = SettingsStyle.Color.separator
        contentView.addSubview(divider)
        divider.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.height.equalTo(1) }
        hourLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        hourLabel.adjustsFontForContentSizeCategory = true
        midnightLabel.numberOfLines = 1
        midnightLabel.adjustsFontForContentSizeCategory = true
        hourStack.axis = .vertical
        hourStack.alignment = .leading
        hourStack.addArrangedSubview(hourLabel)
        hourStack.addArrangedSubview(midnightLabel)
        hourStack.isAccessibilityElement = true
        hourStack.accessibilityTraits = .header
        hourStack.setContentHuggingPriority(.required, for: .horizontal)
        contentView.addSubview(hourStack)
        grid.axis = .vertical
        grid.spacing = Self.gridSpacing
        contentView.addSubview(grid)
        grid.snp.makeConstraints { make in
            make.leading.equalTo(hourStack.snp.trailing).offset(12)
            make.trailing.equalToSuperview().inset(20)
            topConstraint = make.top.equalToSuperview().inset(12).constraint
            make.bottom.equalToSuperview().inset(12)
        }
        hourStack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(20)
            make.top.equalTo(grid.snp.top).offset(16)
            make.width.greaterThanOrEqualTo(Self.hourColumnWidth)
            make.bottom.lessThanOrEqualToSuperview().inset(12)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    static func columns(for category: UIContentSizeCategory) -> Int {
        category >= .extraExtraExtraLarge ? 3 : 4
    }

    /// - Parameters:
    ///   - theme: the screen theme (selected route filter, else the first route): tints the hour of the next bus.
    ///   - stopID: origin stops announce "N분 후" for the next bus; elsewhere times are origin-based, so they don't.
    func configure(
        _ group: BusTimetableHourGroup, theme: SettingsStyle.Android.BusTheme, stopID: Int32,
        showsDivider: Bool, topGap: CGFloat
    ) {
        divider.isHidden = !showsDivider
        topConstraint?.update(inset: topGap)
        let afterMidnight = group.hour >= 24
        let displayHour = group.hour % 24
        let hasNext = group.rows.contains { if case .next = $0.state { return true } else { return false } }
        hourLabel.attributedText = SettingsStyle.attributedText(
            String(format: String(localized: "bus.c.tt_hour"), displayHour),
            font: SettingsStyle.monospacedDigitFont(15, bold: true),
            color: hasNext ? theme.text : SettingsStyle.Color.text, lineHeight: 20
        )
        midnightLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "bus.c.tt_midnight"), font: SettingsStyle.font(12),
            color: SettingsStyle.Color.secondaryText, lineHeight: 16
        )
        midnightLabel.isHidden = !afterMidnight
        hourStack.accessibilityLabel = String(
            format: String(localized: afterMidnight ? "bus.c.tt_hour_midnight_a11y" : "bus.c.tt_hour_a11y"), displayHour
        )
        grid.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let columns = Self.columns(for: traitCollection.preferredContentSizeCategory)
        var index = 0
        while index < group.rows.count {
            let slice = group.rows[index ..< min(index + columns, group.rows.count)]
            let line = UIStackView()
            line.axis = .horizontal
            line.distribution = .fillEqually
            line.alignment = .fill
            line.spacing = Self.gridSpacing
            slice.forEach { line.addArrangedSubview(BusTimetableMinuteCell(row: $0, stopID: stopID)) }
            // Pad the last line with spacers so every cell keeps the same width.
            for _ in slice.count ..< columns { line.addArrangedSubview(UIView()) }
            grid.addArrangedSubview(line)
            index += columns
        }
    }
}

/// Android TimetableCell: min 52, radius 12, padding 10 / 6, minute "%02d" 17/22 tnum (regular when past) over the
/// route 12/16. Next: the route's hero fill with onHero / heroSub (bold) text; past: outlined, secondary text;
/// upcoming: a white cell on the grey page.
final class BusTimetableMinuteCell: UIView {
    let row: BusTimetableRowModel

    init(row: BusTimetableRowModel, stopID: Int32) {
        self.row = row
        super.init(frame: .zero)
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        let theme = SettingsStyle.Android.busTheme(routeName: row.entry.route)
        let isNext: Bool
        if case .next = row.state { isNext = true } else { isNext = false }
        let isPast = row.state == .past
        let minuteColor: UIColor = isNext ? theme.onHero : (isPast ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text)
        let routeColor: UIColor = isNext ? theme.heroSub : SettingsStyle.Color.secondaryText
        let minute = UILabel()
        minute.adjustsFontForContentSizeCategory = true
        minute.attributedText = SettingsStyle.attributedText(
            String(format: "%02d", row.entry.minutes % 60),
            font: SettingsStyle.monospacedDigitFont(17, bold: !isPast), color: minuteColor, lineHeight: 22
        )
        let route = UILabel()
        route.adjustsFontForContentSizeCategory = true
        route.attributedText = SettingsStyle.attributedText(
            row.entry.route, font: SettingsStyle.font(12, bold: isNext), color: routeColor,
            lineHeight: 16, lineBreakMode: .byTruncatingTail
        )
        route.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [minute, route])
        stack.axis = .vertical
        stack.alignment = .leading
        stack.isUserInteractionEnabled = false
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(10)
            make.trailing.lessThanOrEqualToSuperview().inset(10)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(6)
            make.bottom.lessThanOrEqualToSuperview().inset(6)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(BusTimetableHourBlockCell.cellMinHeight) }
        isAccessibilityElement = true
        accessibilityLabel = Self.accessibilityText(row, stopID: stopID)
        accessibilityIdentifier = isNext ? "bus.timetable.next" : nil
        applyColors()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.applyColors()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Android: "06:55 10-1번, 다음 버스 19분 후, 막차".
    static func accessibilityText(_ row: BusTimetableRowModel, stopID: Int32) -> String {
        var text = String(format: String(localized: "bus.c.tt_cell_a11y"), row.entry.timeText, row.entry.route)
        switch row.state {
        case let .next(minutesUntil):
            text += isOriginStop(stopID, route: row.entry.route)
                ? String(format: String(localized: "bus.c.tt_cell_next_a11y"), minutesUntil)
                : String(localized: "bus.c.tt_cell_next_only_a11y")
        case .past:
            text += String(localized: "bus.c.tt_cell_past_a11y")
        case .upcoming:
            break
        }
        if row.entry.isLast { text += String(localized: "bus.c.tt_cell_last_a11y") }
        if row.entry.isFirst { text += String(localized: "bus.c.tt_cell_first_a11y") }
        return text
    }

    /// Android BusDisplayLogic.isOriginStop: 3102 at the ERICA convention centre, and every route at Gwangmyeong.
    static func isOriginStop(_ stopID: Int32, route: String) -> Bool {
        (stopID == 216_000_379 && route == "3102") || stopID == 213_000_487
    }

    private func applyColors() {
        switch row.state {
        case .next:
            backgroundColor = SettingsStyle.Android.busTheme(routeName: row.entry.route).hero
            layer.borderWidth = 0
        case .past:
            backgroundColor = .clear
            layer.borderWidth = 1
            layer.borderColor = SettingsStyle.Color.separator.resolvedColor(with: traitCollection).cgColor
        case .upcoming:
            backgroundColor = SettingsStyle.Color.card
            layer.borderWidth = 0
        }
    }
}
