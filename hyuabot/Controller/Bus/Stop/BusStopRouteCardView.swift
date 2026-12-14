//
//  BusStopRouteCardView.swift
//  hyuabot
//
//  Android BusSheets.kt RouteRunningCard: a sheet card with the route badge in a 44 header, then one divided
//  row per direction, "%s 방면" on the left and "HH:mm – HH:mm" on the right. The header also names the route
//  type, and a last row shows the operating company with a tappable phone number.
//

import Api
import SnapKit
import UIKit

struct BusStopRouteDirection: Equatable {
    let terminal: String
    let first: String
    let last: String
}

struct BusStopRouteOperator: Equatable {
    let name: String
    let telephone: String
}

extension BusDisplayLogic {
    /// GBIS route type codes. The server name is Korean-only, so known codes use client strings.
    static func routeTypeLabel(code: String, serverName: String) -> String? {
        let label: String
        switch code {
        case "11": label = String(localized: "bus.c.route_type_express_seat")
        case "12": label = String(localized: "bus.c.route_type_seat")
        case "13": label = String(localized: "bus.c.route_type_general")
        case "14": label = String(localized: "bus.c.route_type_metro_express")
        case "15": label = String(localized: "bus.c.route_type_ttabok")
        case "16": label = String(localized: "bus.c.route_type_gyeonggi_circular")
        case "30": label = String(localized: "bus.c.route_type_village")
        default: label = serverName.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return label.isEmpty ? nil : label
    }

    /// `tel:` URL with only digits and a leading +. Nil when the number is blank, or when it holds anything
    /// beyond phone formatting (extensions, ranges, a second number), so the shown text never dials something else.
    static func telephoneURL(_ telephone: String) -> URL? {
        let trimmed = telephone.trimmingCharacters(in: .whitespacesAndNewlines)
        let formatting: Set<Character> = ["-", " ", "(", ")", "."]
        var dial = ""
        for (index, character) in trimmed.enumerated() {
            if character.isASCII && character.isNumber {
                dial.append(character)
            } else if character == "+" && index == 0 {
                dial.append(character)
            } else if !formatting.contains(character) {
                return nil
            }
        }
        guard dial.contains(where: \.isNumber) else { return nil }
        return URL(string: "tel:\(dial)")
    }

    static func routeOperator(name: String, telephone: String) -> BusStopRouteOperator? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let telephone = telephone.trimmingCharacters(in: .whitespacesAndNewlines)
        // Same rule as Android: without a company name there is nothing to label the row with.
        guard !name.isEmpty else { return nil }
        return BusStopRouteOperator(name: name, telephone: telephoneURL(telephone) == nil ? "" : telephone)
    }
}

final class BusStopRouteCardView: UIView {
    private let badge = BusRouteBadgeView(size: .capsule)
    private let typeLabel = UILabel()
    private let info = UIStackView()
    private let body = UIStackView()
    private let operatorBody = UIStackView()
    private var telephoneURL: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Android.sheetCard
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        accessibilityIdentifier = "bus.stop.route_timetable"
        let header = UIView()
        header.addSubview(badge)
        header.addSubview(typeLabel)
        badge.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        typeLabel.numberOfLines = 1
        typeLabel.adjustsFontForContentSizeCategory = true
        typeLabel.lineBreakMode = .byTruncatingTail
        typeLabel.accessibilityIdentifier = "bus.stop.route_type"
        typeLabel.snp.makeConstraints { make in
            make.leading.equalTo(badge.snp.trailing).offset(8)
            make.trailing.lessThanOrEqualToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        body.axis = .vertical
        info.axis = .vertical
        info.addArrangedSubview(header)
        info.addArrangedSubview(body)
        info.isAccessibilityElement = true
        operatorBody.axis = .vertical
        let stack = UIStackView(arrangedSubviews: [info, operatorBody])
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

    func configure(
        route: String, routeType: String? = nil, routeOperator: BusStopRouteOperator? = nil,
        directions: [BusStopRouteDirection]
    ) {
        badge.configure(route: route)
        typeLabel.attributedText = routeType.map {
            SettingsStyle.attributedText(
                $0, font: SettingsStyle.font(13), color: SettingsStyle.Color.secondaryText, lineHeight: 18,
                lineBreakMode: .byTruncatingTail
            )
        }
        typeLabel.isHidden = routeType == nil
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
        info.accessibilityLabel = ([route] + [routeType].compactMap { $0 } + directions.map {
            String(format: String(localized: "bus.c.direction"), $0.terminal) + " \($0.first) – \($0.last)"
        }).joined(separator: ", ")
        configureOperator(routeOperator)
    }

    private func configureOperator(_ routeOperator: BusStopRouteOperator?) {
        operatorBody.arrangedSubviews.forEach { $0.removeFromSuperview() }
        telephoneURL = routeOperator.flatMap { BusDisplayLogic.telephoneURL($0.telephone) }
        var elements: [Any] = [info]
        defer { accessibilityElements = elements }
        guard let routeOperator else { return }
        let name = UILabel()
        name.numberOfLines = 1
        name.adjustsFontForContentSizeCategory = true
        name.lineBreakMode = .byTruncatingTail
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        name.accessibilityIdentifier = "bus.stop.route_operator"
        name.attributedText = SettingsStyle.attributedText(
            routeOperator.name, font: SettingsStyle.font(15), color: SettingsStyle.Color.text,
            lineHeight: 20, lineBreakMode: .byTruncatingTail
        )
        name.accessibilityLabel = String(format: String(localized: "bus.c.operator_a11y"), routeOperator.name)
        let line = UIStackView(arrangedSubviews: [name])
        line.alignment = .center
        line.spacing = 12
        elements.append(name)
        if telephoneURL != nil {
            let phone = UIButton(type: .system)
            var configuration = UIButton.Configuration.plain()
            configuration.image = UIImage(systemName: "phone.fill")
            configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            configuration.imagePadding = 4
            configuration.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)
            configuration.attributedTitle = AttributedString(
                routeOperator.telephone,
                attributes: AttributeContainer([.font: SettingsStyle.monospacedDigitFont(15, bold: true)])
            )
            configuration.baseForegroundColor = SettingsStyle.Color.accent
            phone.configuration = configuration
            phone.setContentHuggingPriority(.required, for: .horizontal)
            phone.setContentCompressionResistancePriority(.required, for: .horizontal)
            phone.accessibilityIdentifier = "bus.stop.route_operator_call"
            phone.accessibilityLabel = String(format: String(localized: "bus.c.operator_call_a11y"), routeOperator.name)
            phone.accessibilityValue = routeOperator.telephone
            phone.addTarget(self, action: #selector(callOperator), for: .touchUpInside)
            line.addArrangedSubview(phone)
            elements.append(phone)
        }
        let operatorRow = row(content: line)
        if telephoneURL != nil {
            // The whole 44pt row dials, like Android, so the short phone button is not the only target.
            operatorRow.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(callOperator)))
        }
        operatorBody.addArrangedSubview(operatorRow)
    }

    @objc
    private func callOperator() {
        guard let telephoneURL else { return }
        UIApplication.shared.open(telephoneURL)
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
