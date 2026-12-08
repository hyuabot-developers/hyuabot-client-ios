//
//  SubwayArrivalRowView.swift
//  hyuabot
//
import SnapKit
import UIKit

final class SubwayArrivalRowView: UIView {
    /// 16 side padding, the content 10 from top and bottom; min height 52 (user feedback: tighter rows than
    /// Android's 60).
    static let minimumHeight: CGFloat = 52

    private let destinationLabel = UILabel()
    private let lastTrainLabel = HYUPaddedLabel()
    private let delayLabel = HYUPaddedLabel()
    private let subtitleLabel = UILabel()
    private let minutesLabel = UILabel()
    private let separator = UIView()
    private var titleBadgeLine: SubwayTitleBadgeLine?

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildView()
    }

    /// Merged 안산·오이도 방면: a dot in the line colour tells 4호선 from 수인분당선 (like the timetable page).
    private static func destinationText(_ text: String, line: SubwayLine?) -> NSAttributedString {
        let destination = SettingsStyle.attributedText(
            text, font: SettingsStyle.font(17, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 22, lineBreakMode: .byTruncatingTail
        )
        guard let line else { return destination }
        let result = NSMutableAttributedString(string: "● ", attributes: [
            .font: SettingsStyle.font(11, bold: true),
            .foregroundColor: SubwayTimetableHourBlockCell.dotColor(line),
            .baselineOffset: 2
        ])
        result.append(destination)
        return result
    }

    func configure(_ model: SubwayArrivalRowModel, showsSeparator: Bool) {
        isAccessibilityElement = true
        accessibilityLabel = model.accessibilityLabel

        destinationLabel.font = SettingsStyle.font(17, bold: true)
        destinationLabel.textColor = SettingsStyle.Color.text
        destinationLabel.setKoreanTranslatedText(model.destination)
        destinationLabel.lineBreakMode = .byTruncatingTail
        destinationLabel.attributedText = Self.destinationText(destinationLabel.text ?? model.destination, line: model.line)
        destinationLabel.numberOfLines = 2
        destinationLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        lastTrainLabel.text = String(localized: "subway.chip.last")
        lastTrainLabel.isHidden = !model.isLast

        delayLabel.text = model.delayText
        delayLabel.isHidden = model.delayText == nil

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
                lineHeight: 16,
                alignment: .right,
                lineBreakMode: .byTruncatingTail
            )
        }
        subtitleLabel.textAlignment = .right

        minutesLabel.text = model.minutesText
        minutesLabel.textAlignment = .right
        minutesLabel.font = SettingsStyle.monospacedDigitFont(20, bold: model.isRealtime)
        // Android: "곧 도착" in accentText; realtime bold onSurface; timetable-sourced regular onSurfaceVariant.
        minutesLabel.textColor = model.isSoon
            ? SettingsStyle.Android.accentText
            : (model.isRealtime ? SettingsStyle.Color.text : SettingsStyle.Color.secondaryText)
        minutesLabel.attributedText = SettingsStyle.attributedText(
            model.minutesText,
            font: model.isSoon ? SettingsStyle.font(20, bold: true) : SettingsStyle.monospacedDigitFont(20, bold: model.isRealtime),
            color: minutesLabel.textColor,
            lineHeight: 22,
            alignment: .right
        )
        minutesLabel.setContentHuggingPriority(.required, for: .horizontal)
        minutesLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        separator.isHidden = !showsSeparator
        titleBadgeLine?.setNeedsLayout()
    }

    private func buildView() {
        // Android SubwayCardLastBadge: the page colour behind error-colour text, 22 high, radius 11, 8 padding.
        lastTrainLabel.padding = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        lastTrainLabel.font = SettingsStyle.font(12, bold: true)
        lastTrainLabel.textColor = SettingsStyle.Android.error
        lastTrainLabel.backgroundColor = SettingsStyle.Color.background
        lastTrainLabel.layer.cornerRadius = 11
        lastTrainLabel.clipsToBounds = true
        lastTrainLabel.snp.makeConstraints { $0.height.greaterThanOrEqualTo(22) }
        lastTrainLabel.setContentHuggingPriority(.required, for: .horizontal)
        lastTrainLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        // Delay badge: a tinted warning pill, apart from the plain last-train pill and the "곧 도착" accent text.
        delayLabel.padding = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        delayLabel.font = SettingsStyle.font(12, bold: true)
        delayLabel.textColor = SettingsStyle.Android.delayBadgeText
        delayLabel.backgroundColor = SettingsStyle.Android.delayBadgeBackground
        delayLabel.layer.cornerRadius = 11
        delayLabel.clipsToBounds = true
        delayLabel.snp.makeConstraints { $0.height.greaterThanOrEqualTo(22) }
        delayLabel.setContentHuggingPriority(.required, for: .horizontal)
        delayLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let titleLine = SubwayTitleBadgeLine(destination: destinationLabel, lastBadge: lastTrainLabel, delayBadge: delayLabel)
        titleBadgeLine = titleLine

        titleLine.setContentHuggingPriority(.defaultLow, for: .horizontal)
        titleLine.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let rightColumn = UIStackView(arrangedSubviews: [minutesLabel, subtitleLabel])
        rightColumn.axis = .vertical
        rightColumn.alignment = .trailing
        rightColumn.spacing = 1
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
        separator.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.trailing.equalToSuperview()
            make.height.equalTo(1)
        }
        snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(Self.minimumHeight)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
