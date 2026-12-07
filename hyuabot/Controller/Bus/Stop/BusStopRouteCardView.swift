//
//  BusStopRouteCardView.swift
//  hyuabot
//
//  Android BusSheets.kt RouteRunningCard: a sheet card with the route badge in a 44 header, then one divided
//  row per direction, "%s 방면" on the left and "HH:mm – HH:mm" on the right.
//

import Api
import SnapKit
import UIKit

struct BusStopRouteDirection: Equatable {
    let terminal: String
    let first: String
    let last: String
}

final class BusStopRouteCardView: UIView {
    private let badge = BusRouteBadgeView(size: .capsule)
    private let body = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Android.sheetCard
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        accessibilityIdentifier = "bus.stop.route_timetable"
        let header = UIView()
        header.addSubview(badge)
        badge.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        body.axis = .vertical
        let stack = UIStackView(arrangedSubviews: [header, body])
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Android keeps a direction when its first and last differ or it names a terminal.
    static func directions(of item: BusStopDialogQuery.Data.Bus) -> [BusStopRouteDirection] {
        let running = item.route.runningTime
        return [
            (running.up.terminal.name, running.up.first, running.up.last),
            (running.down.terminal.name, running.down.first, running.down.last),
        ].map { terminal, first, last in
            BusStopRouteDirection(
                terminal: terminal,
                first: BusDisplayLogic.clockText(first),
                last: BusDisplayLogic.clockText(last)
            )
        }.filter { $0.first != $0.last || !$0.terminal.isEmpty }
    }

    func configure(route: String, directions: [BusStopRouteDirection]) {
        badge.configure(route: route)
        body.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if directions.isEmpty {
            let label = UILabel()
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
            label.attributedText = SettingsStyle.attributedText(
                String(localized: "bus.c.stop_no_timetable"), font: SettingsStyle.font(13),
                color: SettingsStyle.Color.secondaryText, lineHeight: 18
            )
            body.addArrangedSubview(row(content: label))
        }
        for direction in directions {
            let name = UILabel()
            name.numberOfLines = 1
            name.adjustsFontForContentSizeCategory = true
            name.lineBreakMode = .byTruncatingTail
            name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            setDirection(direction.terminal, on: name)
            let time = UILabel()
            time.adjustsFontForContentSizeCategory = true
            time.textAlignment = .right
            time.setContentHuggingPriority(.required, for: .horizontal)
            time.setContentCompressionResistancePriority(.required, for: .horizontal)
            time.attributedText = SettingsStyle.attributedText(
                "\(direction.first) – \(direction.last)", font: SettingsStyle.monospacedDigitFont(15, bold: true),
                color: SettingsStyle.Color.text, lineHeight: 20, alignment: .right
            )
            let line = UIStackView(arrangedSubviews: [name, time])
            line.alignment = .center
            line.spacing = 12
            body.addArrangedSubview(row(content: line))
        }
        isAccessibilityElement = true
        accessibilityLabel = ([route] + directions.map {
            String(format: String(localized: "bus.c.direction"), $0.terminal) + " \($0.first) – \($0.last)"
        }).joined(separator: ", ")
    }

    private func setDirection(_ terminal: String, on label: UILabel) {
        let format = String(localized: "bus.c.direction")
        func apply(_ name: String) {
            label.attributedText = SettingsStyle.attributedText(
                String(format: format, name), font: SettingsStyle.font(15), color: SettingsStyle.Color.text,
                lineHeight: 20, lineBreakMode: .byTruncatingTail
            )
        }
        apply(terminal)
        let shown = label.attributedText?.string
        Task { [weak label] in
            let translated = await KoreanTextTranslator.shared.translate(terminal)
            guard let label, label.attributedText?.string == shown else { return }
            apply(translated)
        }
    }

    /// A divider inset 16, then the content with min height 44 and padding 16/10.
    private func row(content: UIView) -> UIView {
        let row = UIView()
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Color.separator
        row.addSubview(divider)
        row.addSubview(content)
        divider.snp.makeConstraints { make in
            make.top.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.height.equalTo(1)
        }
        content.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(16)
            make.top.bottom.equalToSuperview().inset(10)
        }
        row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        return row
    }
}
