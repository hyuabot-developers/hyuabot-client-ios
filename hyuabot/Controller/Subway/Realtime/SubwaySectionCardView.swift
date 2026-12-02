//
//  SubwaySectionCardView.swift
//  hyuabot
//
import SnapKit
import UIKit

final class SubwaySectionCardView: UIView {
    var onTimetableTap: ((SubwayTimetableTarget) -> Void)?
    private let badgeView = SubwayLineBadgeView(size: .regular)
    private let transferIcon = SubwayTransferIconView()
    private lazy var leadingStack = UIStackView(arrangedSubviews: [badgeView, transferIcon])
    private let titleLabel = UILabel()
    private let header = UIView()
    private let bodyStack = UIStackView()
    private var timetableTarget: SubwayTimetableTarget?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = SettingsStyle.Metric.cardRadius
        clipsToBounds = true
        titleLabel.font = SettingsStyle.font(15, bold: true)
        titleLabel.textColor = SettingsStyle.Color.text
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.numberOfLines = 2
        titleLabel.accessibilityTraits = .header
        bodyStack.axis = .vertical
        bodyStack.spacing = 0
        [header, bodyStack].forEach(addSubview)
        header.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.height.greaterThanOrEqualTo(Self.headerMinHeight) }
        bodyStack.snp.makeConstraints { $0.top.equalTo(header.snp.bottom); $0.leading.trailing.bottom.equalToSuperview() }
        leadingStack.alignment = .center
        header.addSubview(leadingStack)
        header.addSubview(titleLabel)
        leadingStack.snp.makeConstraints { $0.leading.equalToSuperview().inset(16); $0.centerY.equalToSuperview() }
        transferIcon.snp.makeConstraints { $0.size.equalTo(SubwayTransferIconView.size) }
        transferIcon.isHidden = true
        remakeTitleConstraints(trailing: nil)
    }

    static let headerMinHeight: CGFloat = 48

    private func remakeTitleConstraints(trailing button: UIView?) {
        titleLabel.snp.remakeConstraints { make in
            make.leading.equalTo(leadingStack.snp.trailing).offset(10)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(6)
            make.bottom.lessThanOrEqualToSuperview().inset(6)
            if let button {
                make.trailing.lessThanOrEqualTo(button.snp.leading).offset(-10)
            } else {
                make.trailing.lessThanOrEqualToSuperview().inset(16)
            }
        }
    }

    func configure(_ content: SubwaySectionContent) {
        switch content.badge {
        case let .line(route):
            badgeView.configure(route)
            badgeView.isHidden = false
            transferIcon.isHidden = true
        case let .transfer(from, to):
            transferIcon.configure(from: from, to: to)
            badgeView.isHidden = true
            transferIcon.isHidden = false
        }
        titleLabel.text = content.title
        titleLabel.attributedText = SettingsStyle.attributedText(
            content.title,
            font: SettingsStyle.font(15, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 20,
            lineBreakMode: .byTruncatingTail
        )
        timetableTarget = content.timetable
        header.subviews.filter { $0 is UIButton }.forEach { $0.removeFromSuperview() }
        if let target = content.timetable {
            let button = timetableButton(target)
            header.addSubview(button)
            button.snp.makeConstraints { make in
                make.trailing.equalToSuperview().inset(8)
                make.centerY.equalToSuperview()
                make.height.equalTo(44)
            }
            remakeTitleConstraints(trailing: button)
        } else {
            remakeTitleConstraints(trailing: nil)
        }
        for view in bodyStack.arrangedSubviews {
            bodyStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        if content.isEmpty {
            bodyStack.addArrangedSubview(emptyView(message: content.emptyMessage))
            return
        }
        switch content.rows {
        case let .arrivals(rows):
            for model in rows {
                let row = SubwayArrivalRowView()
                row.configure(model)
                bodyStack.addArrangedSubview(row)
            }
        case let .transfers(rows):
            for model in rows {
                let row = SubwayTransferRouteView()
                row.configure(model)
                bodyStack.addArrangedSubview(row)
            }
        }
    }

    private func timetableButton(_ target: SubwayTimetableTarget) -> UIButton {
        var config = UIButton.Configuration.plain()
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        config.title = String(localized: "subway.realtime.timetable")
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var attributes = incoming
            attributes.font = SettingsStyle.font(13, bold: true)
            return attributes
        }
        config.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold))
        config.imagePlacement = .trailing
        config.imagePadding = 2
        config.baseForegroundColor = SettingsStyle.Color.link
        let button = UIButton(configuration: config)
        button.accessibilityLabel = target.accessibilityLabel
        button.addTarget(self, action: #selector(timetableTapped), for: .touchUpInside)
        return button
    }

    @objc
    private func timetableTapped() {
        guard let timetableTarget else { return }
        onTimetableTap?(timetableTarget)
    }

    /// Android SubwayEmptyRow: an inset divider and a single centred 13pt line, at least 60pt tall.
    private func emptyView(message: String) -> UIView {
        let container = UIView()
        container.accessibilityIdentifier = "subway.section.empty"
        let label = UILabel()
        label.numberOfLines = 0
        label.attributedText = SettingsStyle.attributedText(
            message,
            font: SettingsStyle.font(13),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: 18,
            alignment: .center
        )
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Color.separator
        container.addSubview(label)
        container.addSubview(divider)
        label.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
        }
        divider.snp.makeConstraints { make in
            make.top.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.height.equalTo(1 / UIScreen.main.scale)
        }
        container.snp.makeConstraints { $0.height.greaterThanOrEqualTo(60) }
        return container
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
