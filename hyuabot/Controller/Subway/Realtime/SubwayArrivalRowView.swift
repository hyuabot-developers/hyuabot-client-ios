//
//  SubwayArrivalRowView.swift
//  hyuabot
//
import SnapKit
import UIKit

final class SubwayArrivalRowView: UIView {
    private let destinationLabel = UILabel()
    private let lastTrainLabel = HYUPaddedLabel()
    private let subtitleLabel = UILabel()
    private let minutesLabel = UILabel()
    private let separator = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildView()
    }

    /// Android SubwayTrainRow: destination (+ last-train badge) on the left, minutes over a subtitle on the right.
    func configure(_ model: SubwayArrivalRowModel) {
        isAccessibilityElement = true
        accessibilityLabel = model.accessibilityLabel

        destinationLabel.font = SettingsStyle.font(16, bold: true)
        destinationLabel.textColor = SettingsStyle.Color.text
        destinationLabel.numberOfLines = 2
        destinationLabel.setKoreanTranslatedText(model.destination)
        destinationLabel.lineBreakMode = .byTruncatingTail
        destinationLabel.attributedText = SettingsStyle.attributedText(
            destinationLabel.text ?? model.destination,
            font: SettingsStyle.font(16, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 20,
            lineBreakMode: .byTruncatingTail
        )
        destinationLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        lastTrainLabel.text = String(localized: "subway.chip.last")
        lastTrainLabel.isHidden = !model.isLast

        subtitleLabel.font = SettingsStyle.font(13)
        subtitleLabel.textColor = SettingsStyle.Color.secondaryText
        subtitleLabel.text = model.subtitle
        subtitleLabel.isHidden = model.subtitle == nil
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.attributedText = model.subtitle.map {
            SettingsStyle.attributedText(
                $0,
                font: SettingsStyle.font(13),
                color: SettingsStyle.Color.secondaryText,
                lineHeight: 18,
                alignment: .right,
                lineBreakMode: .byTruncatingTail
            )
        }
        subtitleLabel.textAlignment = .right

        minutesLabel.text = model.minutesText
        minutesLabel.textAlignment = .right
        let minutesFont = model.isSoon
            ? SettingsStyle.font(17, bold: true)
            : SettingsStyle.monospacedDigitFont(20, bold: model.isRealtime)
        minutesLabel.font = minutesFont
        minutesLabel.textColor = model.isSoon
            ? SettingsStyle.Color.accentText
            : (model.isRealtime ? SettingsStyle.Color.text : SettingsStyle.Color.secondaryText)
        minutesLabel.attributedText = SettingsStyle.attributedText(
            model.minutesText,
            font: minutesFont,
            color: minutesLabel.textColor,
            lineHeight: 24,
            alignment: .right
        )
        minutesLabel.setContentHuggingPriority(.required, for: .horizontal)
        minutesLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    private func buildView() {
        lastTrainLabel.padding = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        lastTrainLabel.font = SettingsStyle.font(12, bold: true)
        lastTrainLabel.textColor = SettingsStyle.Color.error
        lastTrainLabel.backgroundColor = SettingsStyle.Color.background
        lastTrainLabel.layer.cornerRadius = 11
        lastTrainLabel.clipsToBounds = true
        lastTrainLabel.accessibilityIdentifier = "subway.row.last"
        lastTrainLabel.snp.makeConstraints { $0.height.greaterThanOrEqualTo(22) }
        lastTrainLabel.setContentHuggingPriority(.required, for: .horizontal)
        lastTrainLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let titleLine = UIStackView(arrangedSubviews: [destinationLabel, lastTrainLabel])
        titleLine.axis = .horizontal
        titleLine.alignment = .center
        titleLine.spacing = 6

        titleLine.setContentHuggingPriority(.defaultLow, for: .horizontal)
        titleLine.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let rightColumn = UIStackView(arrangedSubviews: [minutesLabel, subtitleLabel])
        rightColumn.axis = .vertical
        rightColumn.alignment = .trailing
        rightColumn.spacing = 2
        rightColumn.setContentHuggingPriority(.required, for: .horizontal)
        rightColumn.setContentCompressionResistancePriority(.required, for: .horizontal)

        let content = UIStackView(arrangedSubviews: [titleLine, rightColumn])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 12

        separator.backgroundColor = SettingsStyle.Color.separator
        addSubview(content)
        addSubview(separator)
        content.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(16)
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
            make.centerY.equalToSuperview()
        }
        minutesLabel.snp.makeConstraints { make in
            make.width.greaterThanOrEqualTo(52)
        }
        separator.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.trailing.equalToSuperview()
            make.height.equalTo(1 / UIScreen.main.scale)
        }
        snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(60)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
