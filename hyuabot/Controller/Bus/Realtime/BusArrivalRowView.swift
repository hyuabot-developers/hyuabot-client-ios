//
//  BusArrivalRowView.swift
//  hyuabot
//
//  Android BusComponents.kt BusArrivalRowItem: padding 16/10 (min 52 on iOS: user feedback), route number as plain text in the
//  theme colour on the left, minutes over "2전 · 22석 · 15:05 도착" on the right.
//

import SnapKit
import UIKit

final class BusArrivalRowView: UIView {
    /// Minimum row height. Two-line rows size to 10 + 22 + 1 + 16 + 10 = 59.
    static let minHeight: CGFloat = 52

    private let routeLabel = UILabel()
    private let minutesLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let separator = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildView()
    }

    func configure(_ model: BusArrivalRowModel, showsSeparator: Bool = true) {
        isAccessibilityElement = true
        routeLabel.attributedText = SettingsStyle.attributedText(
            model.route, font: SettingsStyle.monospacedDigitFont(17, bold: true),
            color: SettingsStyle.Android.busTheme(routeName: model.route).text, lineHeight: 22
        )
        configureMinutes(model)
        let subtitle = Self.subtitle(model)
        subtitleLabel.attributedText = subtitle
        subtitleLabel.isHidden = subtitle.length == 0
        separator.isHidden = !showsSeparator
        accessibilityLabel = Self.accessibilityText(model)
    }

    /// "7전 · 38석 · 14:56 도착". "0석" is bold in the error colour. Timetable-based rows show only the arrival time.
    static func subtitle(_ model: BusArrivalRowModel) -> NSAttributedString {
        let base = SettingsStyle.attributedText(
            " ", font: SettingsStyle.monospacedDigitFont(13), color: SettingsStyle.Color.secondaryText,
            lineHeight: 16, alignment: .right
        ).attributes(at: 0, effectiveRange: nil)
        var full = base
        full[.font] = SettingsStyle.monospacedDigitFont(13, bold: true)
        full[.foregroundColor] = SettingsStyle.Android.error
        var parts: [NSAttributedString] = []
        if model.isRealtime, case let .stopsBefore(count) = model.primary {
            parts.append(NSAttributedString(string: String(format: String(localized: "bus.c.stops_before"), count), attributes: base))
        }
        if model.isRealtime {
            switch model.seats {
            case let .available(count):
                parts.append(NSAttributedString(string: String(format: String(localized: "bus.c.seats"), count), attributes: base))
            case .full:
                parts.append(NSAttributedString(string: String(format: String(localized: "bus.c.seats"), 0), attributes: full))
            case .unknown:
                break
            }
        }
        if let arrival = model.destinationArrival {
            parts.append(NSAttributedString(string: String(format: String(localized: "bus.c.arrive_time"), arrival), attributes: base))
        }
        let result = NSMutableAttributedString()
        for (index, part) in parts.enumerated() {
            if index > 0 { result.append(NSAttributedString(string: " · ", attributes: base)) }
            result.append(part)
        }
        return result
    }

    /// Android `busRowA11y`: "3101번 10분, 7정류장 전, 잔여 41석, 강남역 15:11 도착", plus "시간표 기준" for timetable rows.
    static func accessibilityText(_ model: BusArrivalRowModel) -> String {
        var parts: [String] = []
        switch model.remaining {
        case .soon:
            parts.append(String(format: String(localized: "bus.c.row_a11y_soon"), model.route))
        case let .minutes(minutes):
            parts.append(String(format: String(localized: "bus.c.row_a11y_minutes"), model.route, minutes))
        }
        if model.isRealtime, case let .stopsBefore(count) = model.primary {
            parts.append(String(format: String(localized: "bus.realtime.stops_before.%lld"), count))
        }
        if model.isRealtime {
            switch model.seats {
            case let .available(count):
                parts.append(String(format: String(localized: "bus.realtime.seats_left.%lld"), count))
            case .full:
                parts.append(String(format: String(localized: "bus.realtime.seats_left.%lld"), 0))
            case .unknown:
                break
            }
        }
        if let eta = BusDisplayLogic.destinationETA(model) {
            parts.append(eta)
        }
        if !model.isRealtime {
            parts.append(String(localized: "bus.c.a11y_timetable_based"))
        }
        return parts.joined(separator: ", ")
    }

    private func configureMinutes(_ model: BusArrivalRowModel) {
        let text: String
        let color: UIColor
        let bold: Bool
        switch model.remaining {
        case .soon:
            text = String(localized: "bus.c.soon_arrival")
            color = SettingsStyle.Android.accentText
            bold = true
        case let .minutes(minutes):
            text = String(format: String(localized: "bus.realtime.minutes.%lld"), minutes)
            color = model.isRealtime ? SettingsStyle.Color.text : SettingsStyle.Color.secondaryText
            bold = model.isRealtime
        }
        minutesLabel.attributedText = SettingsStyle.attributedText(
            text, font: SettingsStyle.monospacedDigitFont(20, bold: bold), color: color,
            lineHeight: 22, alignment: .right
        )
    }

    private func buildView() {
        [routeLabel, minutesLabel, subtitleLabel].forEach {
            $0.adjustsFontForContentSizeCategory = true
            $0.numberOfLines = 1
        }
        routeLabel.setContentHuggingPriority(.required, for: .horizontal)
        routeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        minutesLabel.textAlignment = .right
        subtitleLabel.textAlignment = .right
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let rightColumn = UIStackView(arrangedSubviews: [minutesLabel, subtitleLabel])
        rightColumn.axis = .vertical
        rightColumn.alignment = .trailing
        rightColumn.spacing = 1
        separator.backgroundColor = SettingsStyle.Color.separator
        [routeLabel, rightColumn, separator].forEach(addSubview)
        routeLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        rightColumn.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(16)
            make.leading.greaterThanOrEqualTo(routeLabel.snp.trailing).offset(12)
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
            make.centerY.equalToSuperview()
        }
        minutesLabel.snp.makeConstraints { $0.width.greaterThanOrEqualTo(52) }
        separator.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.trailing.equalToSuperview()
            make.height.equalTo(1)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(Self.minHeight) }
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.subtitleLabel.numberOfLines = view.traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge ? 2 : 1
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
