//
//  ShuttleCompactTransferRowView.swift
//  hyuabot
//

import SnapKit
import Then
import UIKit

/// One transfer row in the expanded shuttle panel (Android ShuttleTransferBox): a short line badge,
/// the destination, and "+N min" from the shuttle's arrival to the train or bus.
final class ShuttleCompactTransferRowView: UIView {
    static let rowHeight: CGFloat = 44
    static let rowSpacing: CGFloat = 4
    static let badgeSize = CGSize(width: 40, height: 24)

    private let badge = UIView().then {
        $0.layer.cornerRadius = 12
        $0.layer.cornerCurve = .continuous
    }

    private let badgeLabel = UILabel().then {
        $0.font = SettingsStyle.font(12, bold: true)
        $0.textAlignment = .center
        $0.numberOfLines = 1
        $0.adjustsFontSizeToFitWidth = true
        $0.minimumScaleFactor = 0.7
    }

    private let routeLabel = UILabel().then {
        $0.font = SettingsStyle.font(15, bold: true)
        $0.textColor = SettingsStyle.Color.text
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
    }

    private let arrivalLabel = UILabel().then {
        $0.font = SettingsStyle.monospacedDigitFont(15, bold: true)
        $0.textAlignment = .right
        $0.numberOfLines = 2
    }

    init(row: TransferRow) {
        super.init(frame: .zero)
        backgroundColor = .clear
        badge.backgroundColor = row.color
        badgeLabel.text = row.shortName ?? row.name
        badgeLabel.textColor = Self.badgeTextColor(on: row.color)
        badgeLabel.accessibilityIdentifier = "shuttle.transfer.badge"
        routeLabel.text = Self.routeText(row: row)
        arrivalLabel.text = Self.arrivalText(row: row)
        arrivalLabel.textColor = row.timeline.first?.source == .realtime
            ? SettingsStyle.Color.text
            : SettingsStyle.Color.secondaryText

        addSubview(badge)
        badge.addSubview(badgeLabel)
        addSubview(routeLabel)
        addSubview(arrivalLabel)
        badge.snp.makeConstraints { make in
            make.leading.equalToSuperview()
            make.centerY.equalToSuperview()
            make.size.equalTo(Self.badgeSize)
        }
        badgeLabel.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(4)
            make.centerY.equalToSuperview()
        }
        routeLabel.snp.makeConstraints { make in
            make.leading.equalTo(badge.snp.trailing).offset(10)
            make.centerY.equalToSuperview()
        }
        arrivalLabel.snp.makeConstraints { make in
            make.leading.greaterThanOrEqualTo(routeLabel.snp.trailing).offset(10)
            make.trailing.equalToSuperview()
            make.centerY.equalToSuperview()
        }
        routeLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        arrivalLabel.setContentHuggingPriority(.required, for: .horizontal)
        arrivalLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        isAccessibilityElement = true
        accessibilityLabel = [badgeLabel.text, routeLabel.text, arrivalLabel.text]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Rows plus the connectors between legs, as laid out in the inline stack.
    static func inlineHeight(rows: [TransferRow]) -> CGFloat {
        guard !rows.isEmpty else { return 0 }
        let connectors = rows.enumerated().filter { $0.offset > 0 && $0.element.connectorTitle != nil }.count
        let views = rows.count + connectors
        return CGFloat(rows.count) * rowHeight
            + CGFloat(connectors) * ShuttleTransferConnectorView.height
            + CGFloat(views - 1) * rowSpacing
    }

    /// Near-black text on light line colours (Seohae, bus 50), white otherwise, as Android picks by luminance.
    static func badgeTextColor(on fill: UIColor) -> UIColor {
        UIColor { traits in
            let resolved = fill.resolvedColor(with: traits)
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            var alpha: CGFloat = 0
            guard resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return .white }
            func linear(_ value: CGFloat) -> CGFloat {
                value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            let luminance = 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
            return luminance > 0.4
                ? UIColor(red: 0x0B / 255, green: 0x0F / 255, blue: 0x14 / 255, alpha: 1)
                : .white
        }
    }

    private static func arrivalText(row: TransferRow) -> String {
        guard let entry = row.timeline.first else { return "" }
        if let plusMinutes = entry.plusMinutes {
            return String(format: String(localized: "shuttle.route.plus.%lld"), locale: Locale.current, plusMinutes)
        }
        return detailText(entry, vehicleType: row.vehicleType)
    }

    /// Shown when the shuttle's arrival at the transfer stop is unknown (Android falls back to the row detail).
    private static func detailText(_ entry: TransferTimelineEntry, vehicleType: TransferVehicleType) -> String {
        if let scheduledArrivalText = entry.scheduledArrivalText {
            return scheduledArrivalText
        }
        if let stops = entry.stops {
            let key: String.LocalizationValue = vehicleType == .subway
                ? "home.transfer.subway.realtime.stops"
                : "home.transfer.bus50.realtime.stops"
            return String(format: String(localized: key), locale: Locale.current, stops)
        }
        if let minutes = entry.minutes {
            return String(format: String(localized: "home.minutes"), locale: Locale.current, minutes)
        }
        return ""
    }

    private static func routeText(row: TransferRow) -> String {
        switch row.vehicleType {
        case .bus:
            row.name
        case .subway:
            if let destination = row.timeline.first?.destination {
                String(format: String(localized: "shuttle.transfer.subway.title.%@"), locale: Locale.current, destination)
            } else {
                row.name
            }
        }
    }
}

/// The link between two legs of a transfer (Android ShuttleTransferBox middle row): a dashed line under the
/// badges with "Transfer at Choji · 8 min needed", or a bold "Transfer at Oido" when no time is given.
final class ShuttleTransferConnectorView: UIView {
    static let height: CGFloat = 22
    private let label = UILabel().then {
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
    }

    private let dashLayer = CAShapeLayer()

    init?(row: TransferRow) {
        guard let title = row.connectorTitle else { return nil }
        super.init(frame: .zero)
        if let minutes = row.connectorTravelMinutes {
            label.text = String(format: String(localized: "shuttle.transfer.middle.%@.%lld"), locale: Locale.current, title, minutes)
            label.font = SettingsStyle.font(12)
            label.textColor = SettingsStyle.Color.secondaryText
            dashLayer.strokeColor = SettingsStyle.Color.secondaryText.resolvedColor(with: traitCollection).cgColor
            dashLayer.fillColor = nil
            dashLayer.lineWidth = 1.5
            dashLayer.lineDashPattern = [3, 3]
            layer.addSublayer(dashLayer)
            addSubview(label)
            label.snp.makeConstraints { make in
                make.leading.equalToSuperview().inset(ShuttleCompactTransferRowView.badgeSize.width / 2 + 9)
                make.trailing.lessThanOrEqualToSuperview()
                make.centerY.equalToSuperview()
            }
        } else {
            label.text = String(format: String(localized: "shuttle.connection.transfer.%@"), locale: Locale.current, title)
            label.font = SettingsStyle.font(13, bold: true)
            label.textColor = SettingsStyle.Color.text
            addSubview(label)
            label.snp.makeConstraints { make in
                make.leading.equalToSuperview()
                make.trailing.lessThanOrEqualToSuperview()
                make.centerY.equalToSuperview()
            }
        }
        accessibilityIdentifier = "shuttle.transfer.connector"
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.dashLayer.strokeColor = SettingsStyle.Color.secondaryText.resolvedColor(with: view.traitCollection).cgColor
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let x = ShuttleCompactTransferRowView.badgeSize.width / 2
        let path = UIBezierPath()
        path.move(to: CGPoint(x: x, y: 0))
        path.addLine(to: CGPoint(x: x, y: bounds.height))
        dashLayer.path = path.cgPath
    }
}
