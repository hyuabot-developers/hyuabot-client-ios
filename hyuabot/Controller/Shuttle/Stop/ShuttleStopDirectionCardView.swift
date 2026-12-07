//
//  ShuttleStopDirectionCardView.swift
//  hyuabot
//
//  Android ShuttleStopSheets.kt DirectionSpanCard: a sheet card (radius 16) with a 44 header row
//  ("%s 방면" titleSmall, then "시간표" bodySmall bold and a 12 chevron in primary) that opens the timetable,
//  then "평일" and "주말·공휴일" rows (44, divider from 16) with "07:30 – 22:05" in titleSmall tnum or "운행 안 함".
//

import SnapKit
import UIKit

final class ShuttleStopDirectionCardView: UIView {
    var onTimetable: (() -> Void)?

    init(title: String, weekday: String?, weekend: String?) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Android.sheetCard
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true

        let header = UIControl()
        header.accessibilityIdentifier = "shuttle.stop.timetable"
        header.addTarget(self, action: #selector(headerTapped), for: .touchUpInside)
        let titleLabel = UILabel()
        titleLabel.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(15, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 20, lineBreakMode: .byTruncatingTail
        )
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let linkLabel = UILabel()
        linkLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "shuttle.c.stop_timetable"), font: SettingsStyle.font(13, bold: true),
            color: SettingsStyle.Color.link, lineHeight: 18
        )
        linkLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let chevron = UIImageView(image: UIImage(
            systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)
        ))
        chevron.tintColor = SettingsStyle.Color.link
        chevron.contentMode = .scaleAspectFit
        let headerStack = UIStackView(arrangedSubviews: [titleLabel, linkLabel, chevron])
        headerStack.axis = .horizontal
        headerStack.alignment = .center
        headerStack.spacing = 4
        headerStack.setCustomSpacing(8, after: titleLabel)
        headerStack.isUserInteractionEnabled = false
        header.addSubview(headerStack)
        chevron.snp.makeConstraints { $0.size.equalTo(12) }
        headerStack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.trailing.equalToSuperview().inset(12)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(10)
        }
        header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }

        let weekdayText = weekday ?? String(localized: "shuttle.c.stop_none")
        let weekendText = weekend ?? String(localized: "shuttle.c.stop_none")
        let stack = UIStackView(arrangedSubviews: [
            header,
            Self.divider(),
            Self.spanRow(label: String(localized: "shuttle.c.stop_weekday"), span: weekday),
            Self.divider(),
            Self.spanRow(label: String(localized: "shuttle.c.stop_weekend"), span: weekend)
        ])
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = String(format: String(localized: "shuttle.c.stop_card_a11y"), title, weekdayText, weekendText)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func accessibilityActivate() -> Bool {
        onTimetable?()
        return true
    }

    @objc
    private func headerTapped() {
        onTimetable?()
    }

    private static func divider() -> UIView {
        let container = UIView()
        let line = UIView()
        line.backgroundColor = SettingsStyle.Color.separator
        container.addSubview(line)
        line.snp.makeConstraints { make in
            make.top.bottom.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
        }
        container.snp.makeConstraints { $0.height.equalTo(1) }
        return container
    }

    private static func spanRow(label: String, span: String?) -> UIView {
        let row = UIView()
        let labelView = UILabel()
        labelView.attributedText = SettingsStyle.attributedText(
            label, font: SettingsStyle.font(15), color: SettingsStyle.Color.text, lineHeight: 20
        )
        let spanView = UILabel()
        spanView.attributedText = SettingsStyle.attributedText(
            span ?? String(localized: "shuttle.c.stop_none"),
            font: span == nil ? SettingsStyle.font(15) : SettingsStyle.monospacedDigitFont(15, bold: true),
            color: span == nil ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text,
            lineHeight: 20
        )
        spanView.setContentCompressionResistancePriority(.required, for: .horizontal)
        row.addSubview(labelView)
        row.addSubview(spanView)
        labelView.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.trailing.lessThanOrEqualTo(spanView.snp.leading).offset(-12)
        }
        spanView.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
        row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        return row
    }
}
