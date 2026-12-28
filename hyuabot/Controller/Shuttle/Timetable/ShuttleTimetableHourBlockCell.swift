//
//  ShuttleTimetableHourBlockCell.swift
//  hyuabot
//
//  Android ShuttleTimetableScreen.kt ShuttleHourBlock: an hour column (min 44, 16 down, "%d시" titleSmall tnum,
//  primary when it holds the next shuttle, "자정 이후" under trips before 04:00) and a 4-column grid
//  (3 in large-font mode) of minute chips, 6 apart. Blocks are split by a full-width divider.
//  iOS keeps white chips on the grey page; the next shuttle fills with brandDeep.
//

import SnapKit
import UIKit

struct ShuttleTimetableChipModel: Equatable {
    let itemIndex: Int
    let clock: String
    let minute: String
    let chip: ShuttleDisplayLogic.TimetableChip
    let state: ShuttleDisplayLogic.TimetableRowState
    /// Runs on certain dates only; gets an "임시" line under the route label.
    var isTemporary = false
}

struct ShuttleTimetableHourModel: Equatable {
    let hour: Int
    let afterMidnight: Bool
    let chips: [ShuttleTimetableChipModel]

    var hasNext: Bool { chips.contains { $0.state == .next } }
}

final class ShuttleTimetableHourBlockCell: UITableViewCell {
    static let reuseIdentifier = "ShuttleTimetableHourBlockCell"
    static let cellMinHeight: CGFloat = 52
    static let gridSpacing: CGFloat = 6
    static let hourColumnWidth: CGFloat = 44

    var onSelect: ((Int) -> Void)?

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
        midnightLabel.numberOfLines = 1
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
        // Row padding 20 / 12, 12 between the hour column and the grid.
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
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func columns(for category: UIContentSizeCategory) -> Int {
        category >= .extraExtraExtraLarge ? 3 : 4
    }

    func configure(_ model: ShuttleTimetableHourModel, showsDivider: Bool, topGap: CGFloat) {
        divider.isHidden = !showsDivider
        topConstraint?.update(inset: topGap)
        let hourText = String(format: String(localized: "shuttle.c.tt_hour"), model.hour)
        hourLabel.attributedText = SettingsStyle.attributedText(
            hourText, font: SettingsStyle.monospacedDigitFont(15, bold: true),
            color: model.hasNext ? SettingsStyle.Color.link : SettingsStyle.Color.text, lineHeight: 20
        )
        midnightLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "shuttle.c.tt_midnight"), font: SettingsStyle.font(12),
            color: SettingsStyle.Color.secondaryText, lineHeight: 16
        )
        midnightLabel.isHidden = !model.afterMidnight
        hourStack.accessibilityLabel = model.afterMidnight
            ? "\(hourText), \(String(localized: "shuttle.c.tt_midnight"))" : hourText
        grid.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let columns = Self.columns(for: traitCollection.preferredContentSizeCategory)
        var index = 0
        while index < model.chips.count {
            let slice = model.chips[index ..< min(index + columns, model.chips.count)]
            let line = UIStackView()
            line.axis = .horizontal
            line.distribution = .fillEqually
            line.alignment = .fill
            line.spacing = Self.gridSpacing
            slice.forEach { chip in
                let view = ShuttleTimetableMinuteChip(model: chip)
                view.addAction(UIAction { [weak self] _ in self?.onSelect?(chip.itemIndex) }, for: .touchUpInside)
                line.addArrangedSubview(view)
            }
            // Pad the last row with spacers so every chip keeps the same width.
            for _ in slice.count ..< columns { line.addArrangedSubview(UIView()) }
            grid.addArrangedSubview(line)
            index += columns
        }
    }
}

/// Android ShuttleTimetableCellView: min 52, radius 12, padding 10 / 6, minute "%02d" 17/22 tnum (regular when past)
/// over the route label 12/16 bold in its ink. Next: brandDeep fill, white text; past: outlined, secondary text.
final class ShuttleTimetableMinuteChip: UIControl {
    private let model: ShuttleTimetableChipModel

    init(model: ShuttleTimetableChipModel) {
        self.model = model
        super.init(frame: .zero)
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityTraits = .button
        let temporaryText = String(localized: "shuttle.c.flag_temporary")
        accessibilityLabel = [model.clock, model.chip.label, model.isTemporary ? temporaryText : nil]
            .compactMap(\.self).joined(separator: ", ")
        accessibilityIdentifier = model.state == .next ? "shuttle.timetable.next" : nil
        let isNext = model.state == .next
        let isPast = model.state == .past
        let minuteColor: UIColor = isNext ? .white : (isPast ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text)
        let labelColor: UIColor = isNext ? .white
            : (isPast ? SettingsStyle.Color.secondaryText : SettingsStyle.Android.shuttleInk(model.chip.kind))
        let minute = UILabel()
        minute.attributedText = SettingsStyle.attributedText(
            model.minute, font: SettingsStyle.monospacedDigitFont(17, bold: !isPast), color: minuteColor, lineHeight: 22
        )
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            model.chip.label, font: SettingsStyle.font(12, bold: true), color: labelColor,
            lineHeight: 16, lineBreakMode: .byTruncatingTail
        )
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [minute, label])
        stack.axis = .vertical
        stack.alignment = .leading
        stack.spacing = 1
        stack.isUserInteractionEnabled = false
        if model.isTemporary {
            let temporary = UILabel()
            temporary.attributedText = SettingsStyle.attributedText(
                temporaryText, font: SettingsStyle.font(12),
                color: isNext ? .white : SettingsStyle.Color.secondaryText,
                lineHeight: 16, lineBreakMode: .byTruncatingTail
            )
            temporary.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            stack.addArrangedSubview(temporary)
        }
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(10)
            make.trailing.lessThanOrEqualToSuperview().inset(10)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(6)
            make.bottom.lessThanOrEqualToSuperview().inset(6)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(ShuttleTimetableHourBlockCell.cellMinHeight) }
        applyColors()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.applyColors()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.6 : 1 }
    }

    private func applyColors() {
        switch model.state {
        case .next:
            backgroundColor = SettingsStyle.Android.brandDeep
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
