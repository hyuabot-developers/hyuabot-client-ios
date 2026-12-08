//
//  SubwayTimetableHourBlockCell.swift
//  hyuabot
//
//  Android SubwayTimetableScreen.kt HourBlockRow + TimetableCellBox: an hour column (min 44, 16 down) and a
//  4-column grid (3 in large-font mode) of minute cells, 6 apart. Blocks are split by a full-width divider.
//  iOS keeps white cells on the grey page; the next train fills with the line surface.
//
import SnapKit
import UIKit

final class SubwayTimetableHourBlockCell: UITableViewCell {
    static let reuseIdentifier = "SubwayTimetableHourBlockCell"
    static let cellMinHeight: CGFloat = 52
    static let gridSpacing: CGFloat = 6
    static let hourColumnWidth: CGFloat = 44

    private let divider = UIView()
    private let hourLabel = UILabel()
    private let grid = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        divider.backgroundColor = SettingsStyle.Color.separator
        contentView.addSubview(divider)
        divider.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.height.equalTo(1) }
        hourLabel.adjustsFontForContentSizeCategory = true
        hourLabel.accessibilityTraits = .header
        hourLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        hourLabel.setContentHuggingPriority(.required, for: .horizontal)
        contentView.addSubview(hourLabel)
        grid.axis = .vertical
        grid.spacing = Self.gridSpacing
        contentView.addSubview(grid)
        // Row padding 20 / 12, 12 between the hour column and the grid.
        hourLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(20)
            make.top.equalToSuperview().inset(12 + 16)
            make.width.greaterThanOrEqualTo(Self.hourColumnWidth)
        }
        grid.snp.makeConstraints { make in
            make.leading.equalTo(hourLabel.snp.trailing).offset(12)
            make.trailing.equalToSuperview().inset(20)
            make.top.bottom.equalToSuperview().inset(12)
            make.bottom.greaterThanOrEqualTo(hourLabel.snp.bottom)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func dotColor(_ line: SubwayLine) -> UIColor {
        line == .line4 ? SettingsStyle.Android.line4Surface : SettingsStyle.Android.suin
    }

    /// The hour that holds the next train takes that train's line colour (a readable ink, not the line fill).
    static func hourColor(for group: SubwayTimetableHourGroup) -> UIColor {
        guard group.hasNext else { return SettingsStyle.Color.text }
        return group.rows.first(where: \.isNext).map { SettingsStyle.Android.lineInk($0.line) } ?? SettingsStyle.Color.link
    }

    static func columns(for category: UIContentSizeCategory) -> Int {
        category >= .extraExtraExtraLarge ? 3 : 4
    }

    func configure(_ group: SubwayTimetableHourGroup, showsDivider: Bool, merged: Bool) {
        divider.isHidden = !showsDivider
        hourLabel.attributedText = SettingsStyle.attributedText(
            String(format: String(localized: "subway.c.timetable_hour"), String(format: "%02d", group.displayHour)),
            font: SettingsStyle.monospacedDigitFont(15, bold: true),
            color: Self.hourColor(for: group), lineHeight: 20
        )
        hourLabel.accessibilityLabel = group.accessibilityLabel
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
            slice.forEach { line.addArrangedSubview(SubwayTimetableMinuteCell(row: $0, merged: merged)) }
            // Pad the last row with spacers so every cell keeps the same width.
            for _ in slice.count ..< columns { line.addArrangedSubview(UIView()) }
            grid.addArrangedSubview(line)
            index += columns
        }
    }
}

/// Android TimetableCellBox: min 52, 6 padding, radius 12. Minute "%02d" in 17 tnum (regular when past),
/// then the destination without "행" in 12. Next train: line-surface fill; past: clear with a 1 border.
final class SubwayTimetableMinuteCell: UIView {
    private let row: SubwayTimetableRowModel
    private let merged: Bool

    init(row: SubwayTimetableRowModel, merged: Bool) {
        self.row = row
        self.merged = merged
        super.init(frame: .zero)
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityLabel = row.accessibilityLabel
        accessibilityIdentifier = row.isNext ? "subway.timetable.next" : nil
        let nextInk = Self.nextInk(for: row.line)
        let minuteColor: UIColor = row.isNext ? nextInk :
            (row.isPast ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text)
        let minute = UILabel()
        minute.adjustsFontForContentSizeCategory = true
        minute.attributedText = SettingsStyle.attributedText(
            row.minuteText, font: SettingsStyle.monospacedDigitFont(17, bold: !row.isPast), color: minuteColor, lineHeight: 22
        )
        let destination = UILabel()
        destination.adjustsFontForContentSizeCategory = true
        destination.attributedText = SettingsStyle.attributedText(
            row.terminalName.isEmpty ? row.destination : row.terminalName,
            font: SettingsStyle.font(12, bold: row.isNext),
            color: row.isNext ? nextInk : SettingsStyle.Color.secondaryText, lineHeight: 16, lineBreakMode: .byTruncatingTail
        )
        destination.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let destinationLine = UIStackView(arrangedSubviews: [destination])
        destinationLine.axis = .horizontal
        destinationLine.alignment = .center
        destinationLine.spacing = 4
        if merged {
            let dot = UIView()
            dot.backgroundColor = SubwayTimetableHourBlockCell.dotColor(row.line)
            dot.layer.cornerRadius = 3
            if row.isNext {
                dot.layer.borderWidth = 1.5
                dot.layer.borderColor = nextInk.cgColor
            }
            dot.snp.makeConstraints { $0.size.equalTo(6) }
            // The label's line-height baseline shift puts the glyphs about 1pt below the box centre.
            dot.transform = CGAffineTransform(translationX: 0, y: 1)
            destinationLine.insertArrangedSubview(dot, at: 0)
        }
        let stack = UIStackView(arrangedSubviews: [minute, destinationLine])
        stack.axis = .vertical
        stack.alignment = .leading
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(6)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(6)
            make.bottom.lessThanOrEqualToSuperview().inset(6)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(SubwayTimetableHourBlockCell.cellMinHeight) }
        applyColors()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.applyColors()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Next train: the line's own fill, like the line badge (4호선 blue with white, 수인분당선 yellow with brown).
    static func nextFill(for line: SubwayLine) -> UIColor {
        line == .suin ? SettingsStyle.Android.suin : SettingsStyle.Android.line4Surface
    }

    static func nextInk(for line: SubwayLine) -> UIColor {
        line == .suin ? SettingsStyle.Android.suinSurface : .white
    }

    private func applyColors() {
        if row.isNext {
            backgroundColor = Self.nextFill(for: row.line)
            layer.borderWidth = 0
        } else if row.isPast {
            backgroundColor = .clear
            layer.borderWidth = 1
            layer.borderColor = SettingsStyle.Color.separator.resolvedColor(with: traitCollection).cgColor
        } else {
            backgroundColor = SettingsStyle.Color.card
            layer.borderWidth = 0
        }
    }
}
