//
//  BusArrivalRowView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// One arrival row on a bus stop card (Android BusArrivalRowItem): the route number on the left and,
/// on the right, the minutes over a "7 away · 38 seats · 14:56 arrival" subtitle. Every row has an inset divider above it.
final class BusArrivalRowView: UIView {
    private let routeLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let minutesLabel = UILabel()
    private let separator = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildView()
    }

    func configure(_ model: BusArrivalRowModel) {
        isAccessibilityElement = true
        routeLabel.text = model.route
        routeLabel.textColor = BusDisplayLogic.routeTextColor(model.route)
        configureMinutes(model.remaining, isRealtime: model.isRealtime)
        let subtitle = Self.subtitle(model)
        subtitleLabel.attributedText = subtitle
        subtitleLabel.isHidden = subtitle.length == 0
        accessibilityLabel = BusDisplayLogic.arrivalAccessibilityLabel(model)
    }

    /// "7전 · 38석 · 14:56 도착", with only a "0석" span in bold error red (Android rowSubtitle).
    static func subtitle(_ model: BusArrivalRowModel) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        paragraph.lineBreakMode = .byTruncatingTail
        let base: [NSAttributedString.Key: Any] = [
            .font: SettingsStyle.monospacedDigitFont(13),
            .foregroundColor: SettingsStyle.Color.secondaryText,
            .paragraphStyle: paragraph
        ]
        var parts: [NSAttributedString] = []
        if let stops = model.stopsBefore {
            parts.append(NSAttributedString(
                string: String(format: String(localized: "bus.realtime.stops_before.short.%lld"), stops),
                attributes: base
            ))
        }
        switch model.seats {
        case let .available(count):
            parts.append(NSAttributedString(string: String(format: String(localized: "bus.realtime.seats.%lld"), count), attributes: base))
        case .full:
            var full = base
            full[.font] = SettingsStyle.monospacedDigitFont(13, bold: true)
            full[.foregroundColor] = SettingsStyle.Color.error
            parts.append(NSAttributedString(string: String(format: String(localized: "bus.realtime.seats.%lld"), 0), attributes: full))
        case .unknown:
            break
        }
        if let arrival = model.destinationArrival {
            parts.append(NSAttributedString(
                string: String(format: String(localized: "bus.realtime.arrive_time.%@"), arrival),
                attributes: base
            ))
        }
        let result = NSMutableAttributedString()
        for (index, part) in parts.enumerated() {
            if index > 0 {
                result.append(NSAttributedString(string: " · ", attributes: base))
            }
            result.append(part)
        }
        return result
    }

    private func configureMinutes(_ remaining: BusArrivalRowModel.Remaining, isRealtime: Bool) {
        let value = BusDisplayLogic.remainingText(remaining)
        let isSoon = remaining == .soon
        let color = isSoon
            ? SettingsStyle.Color.accentText
            : (isRealtime ? SettingsStyle.Color.text : SettingsStyle.Color.secondaryText)
        minutesLabel.text = value
        minutesLabel.attributedText = SettingsStyle.attributedText(
            value,
            font: SettingsStyle.monospacedDigitFont(20, bold: isRealtime || isSoon),
            color: color,
            lineHeight: 24,
            alignment: .right
        )
        minutesLabel.adjustsFontForContentSizeCategory = true
    }

    private func buildView() {
        routeLabel.font = SettingsStyle.monospacedDigitFont(16, bold: true)
        routeLabel.adjustsFontForContentSizeCategory = true
        routeLabel.numberOfLines = 1
        routeLabel.accessibilityIdentifier = "bus.row.route"
        routeLabel.setContentHuggingPriority(.required, for: .horizontal)
        routeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        subtitleLabel.numberOfLines = 1
        subtitleLabel.textAlignment = .right
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        minutesLabel.textAlignment = .right
        minutesLabel.setContentHuggingPriority(.required, for: .horizontal)
        minutesLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let rightColumn = UIStackView(arrangedSubviews: [minutesLabel, subtitleLabel])
        rightColumn.axis = .vertical
        rightColumn.alignment = .trailing
        rightColumn.spacing = 2
        separator.backgroundColor = SettingsStyle.Color.separator
        addSubview(routeLabel)
        addSubview(rightColumn)
        addSubview(separator)
        routeLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        rightColumn.snp.makeConstraints { make in
            make.leading.greaterThanOrEqualTo(routeLabel.snp.trailing).offset(12)
            make.trailing.equalToSuperview().inset(16)
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
            make.centerY.equalToSuperview()
        }
        minutesLabel.snp.makeConstraints { $0.width.greaterThanOrEqualTo(52) }
        separator.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.trailing.equalToSuperview()
            make.height.equalTo(1 / UIScreen.main.scale)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(64) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
