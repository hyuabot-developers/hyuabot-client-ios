//
//  BusArrivalRowView.swift
//  hyuabot
//
//  Android BusComponents.kt BusArrivalRowItem: padding 16/10 (min 52 on iOS: user feedback), route number as plain text in the
//  theme colour on the left, minutes over "2전 · 22석 · 상록수역 15:05 도착" on the right.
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
    private let chevron = UIImageView(image: UIImage(
        systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
    ))
    private var trailingToEdge: Constraint?
    private var trailingToChevron: Constraint?
    private var onTap: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildView()
    }

    /// `onTap` makes the row a button with a trailing chevron (realtime rows open the bus location sheet).
    func configure(_ model: BusArrivalRowModel, showsSeparator: Bool = true, onTap: (() -> Void)? = nil) {
        isAccessibilityElement = true
        self.onTap = onTap
        let tappable = onTap != nil
        chevron.isHidden = !tappable
        if tappable { trailingToEdge?.deactivate(); trailingToChevron?.activate() } else {
            trailingToChevron?.deactivate(); trailingToEdge?.activate()
        }
        accessibilityTraits = tappable ? .button : .none
        accessibilityHint = tappable ? String(localized: "bus.approach.row_hint") : nil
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

    /// "7전 · 38석 · 상록수역 14:56 도착". "0석" is bold in the error colour. Timetable-based rows show only the arrival time.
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
        if let eta = BusDisplayLogic.destinationETA(model) {
            parts.append(NSAttributedString(string: eta, attributes: base))
        } else if let arrival = model.destinationArrival {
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
        chevron.tintColor = SettingsStyle.Color.chevron
        chevron.isHidden = true
        chevron.isAccessibilityElement = false
        chevron.accessibilityIdentifier = "bus.arrival.chevron"
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)
        [routeLabel, rightColumn, chevron, separator].forEach(addSubview)
        chevron.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(12)
            make.centerY.equalToSuperview()
        }
        routeLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        rightColumn.snp.makeConstraints { make in
            trailingToEdge = make.trailing.equalToSuperview().inset(16).constraint
            trailingToChevron = make.trailing.equalTo(chevron.snp.leading).offset(-8).constraint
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
        trailingToChevron?.deactivate()
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(Self.minHeight) }
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        // Let touchesEnded run so the pressed highlight shows and fades instead of being cancelled at once.
        tap.cancelsTouchesInView = false
        addGestureRecognizer(tap)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.subtitleLabel.numberOfLines = view.traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge ? 2 : 1
        }
    }

    @objc
    private func tapped() {
        onTap?()
    }

    override func accessibilityActivate() -> Bool {
        guard let onTap else { return false }
        onTap()
        return true
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if onTap != nil { backgroundColor = SettingsStyle.Color.segmentBackground.withAlphaComponent(0.6) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        UIView.animate(withDuration: 0.2) { self.backgroundColor = nil }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        backgroundColor = nil
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
