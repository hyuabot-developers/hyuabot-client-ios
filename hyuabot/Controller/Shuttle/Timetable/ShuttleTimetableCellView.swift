//
//  ShuttleTimetableCellView.swift
//  hyuabot
//

import Api
import SnapKit
import Then
import UIKit

/// A timetable row (Android ShuttleTimetableCellView content, kept as a list): the departure time and the route
/// chip as text on a 52pt tile. The next departure sits on the deep brand fill, past ones get an outline.
class ShuttleTimetableCellView: UITableViewCell {
    static let reuseIdentifier = "ShuttleTimetableCellView"
    static let tileHeight: CGFloat = 52
    static let tileVerticalInset: CGFloat = 2
    static let rowHeight: CGFloat = tileHeight + tileVerticalInset * 2

    var item: ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order?

    private let chipView = UILabel().then {
        $0.font = SettingsStyle.font(12, bold: true)
        $0.numberOfLines = 1
        $0.accessibilityIdentifier = "shuttle.timetable.chip"
    }

    private var chipText: String?
    private var chipKind: ShuttleDisplayLogic.RouteChipKind = .fallback
    private var state: ShuttleDisplayLogic.TimetableRowState = .upcoming
    private var nextText: String?
    private let shuttleTimeLabel = UILabel().then {
        $0.numberOfLines = 1
    }

    private let cardBackground = UIView()
    private let tileView = UIView().then {
        $0.layer.cornerRadius = 12
        $0.layer.cornerCurve = .continuous
        $0.accessibilityIdentifier = "shuttle.timetable.tile"
    }

    private let rowStack = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        contentView.addSubview(cardBackground)
        cardBackground.backgroundColor = SettingsStyle.Color.card
        cardBackground.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(16)
            make.height.equalTo(Self.rowHeight)
        }
        cardBackground.addSubview(tileView)
        tileView.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview().inset(Self.tileVerticalInset)
            make.leading.trailing.equalToSuperview().inset(8)
        }
        rowStack.axis = .horizontal
        rowStack.alignment = .center
        rowStack.spacing = 12
        rowStack.addArrangedSubview(shuttleTimeLabel)
        rowStack.addArrangedSubview(chipView)
        rowStack.addArrangedSubview(UIView())
        tileView.addSubview(rowStack)
        rowStack.snp.makeConstraints { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10))
        }
        shuttleTimeLabel.snp.makeConstraints { make in
            make.width.greaterThanOrEqualTo(52)
        }
        chipView.setContentHuggingPriority(.required, for: .horizontal)
        chipView.setContentCompressionResistancePriority(.required, for: .horizontal)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (cell: Self, _: UITraitCollection) in
            cell.render()
        }
    }

    func setupUI(
        option: ShuttleTimetableOptions,
        item: ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order
    ) {
        resetChip()
        let route = ShuttleDisplayLogic.timetableRoute(start: option.start, end: option.end)
        if let destinationKey = route.destinationKey {
            setChip(ShuttleDisplayLogic.timetableChip(
                stopID: route.stopID,
                destinationKey: destinationKey,
                routeTag: item.route.tag,
                routeName: item.route.name
            ))
        }
        let time = item.time.toLocalTimeOrNil().map {
            let components = Calendar.current.dateComponents([.hour, .minute], from: $0)
            return String(format: "%02d:%02d", components.hour ?? 0, components.minute ?? 0)
        } ?? item.time.substring(from: 0, to: 4)
        shuttleTimeLabel.text = time
        self.item = item
        render()
    }

    /// `minutesUntil` is set on the next departure only; it is read out by VoiceOver instead of a visible pill.
    func apply(state: ShuttleDisplayLogic.TimetableRowState, roundsBottom: Bool, minutesUntil: Int? = nil) {
        self.state = state
        nextText = minutesUntil.map {
            $0 <= 1
                ? String(localized: "shuttle.row.soon")
                : String(format: String(localized: "shuttle.row.after_minutes.%lld"), $0)
        }
        cardBackground.layer.cornerRadius = roundsBottom ? 16 : 0
        cardBackground.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardBackground.layer.cornerCurve = .continuous
        render()
    }

    private func render() {
        let timeColor: UIColor
        let chipColor: UIColor
        switch state {
        case .past:
            timeColor = SettingsStyle.Color.secondaryText
            chipColor = SettingsStyle.Color.secondaryText
            tileView.backgroundColor = .clear
            tileView.layer.borderWidth = 1
            tileView.layer.borderColor = SettingsStyle.Color.separator.resolvedColor(with: traitCollection).cgColor
        case .next:
            timeColor = .white
            chipColor = .white
            tileView.backgroundColor = SettingsStyle.Color.brandDeep
            tileView.layer.borderWidth = 0
        case .upcoming:
            timeColor = SettingsStyle.Color.text
            chipColor = chipKind.inkColor
            tileView.backgroundColor = SettingsStyle.Color.card
            tileView.layer.borderWidth = 0
        }
        shuttleTimeLabel.font = SettingsStyle.monospacedDigitFont(17, bold: state != .past)
        shuttleTimeLabel.textColor = timeColor
        chipView.textColor = chipColor
        updateAccessibilityLabel()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        item = nil
        resetChip()
        shuttleTimeLabel.text = nil
        apply(state: .upcoming, roundsBottom: false)
    }

    private func updateAccessibilityLabel() {
        accessibilityLabel = [shuttleTimeLabel.text, chipText, nextText]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
        isAccessibilityElement = true
    }

    private func resetChip() {
        chipText = nil
        chipKind = .fallback
        chipView.isHidden = true
    }

    private func setChip(_ chip: ShuttleDisplayLogic.RouteChip) {
        chipText = chip.label.text
        chipKind = chip.kind
        chipView.isHidden = false
        chipView.text = chip.label.text
    }
}
