//
//  ShuttleExpandedTransferCellView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Inline panel shown under an expanded shuttle row (Android ShuttleExpandedPanel): optional transfer rows,
/// then the "알림 받기" and "모든 정류장" actions, all inside one rounded panel.
final class ShuttleExpandedTransferCellView: UITableViewCell {
    static let reuseIdentifier = "ShuttleExpandedTransferCellView"
    static let actionHeight: CGFloat = 44
    static let verticalGap: CGFloat = 12
    static let panelInset: CGFloat = 12
    static let panelTopPadding: CGFloat = 14
    static let panelBottomPadding: CGFloat = 12

    private let cardView = UIView()
    private let panelView = UIView()
    private let panelStack = UIStackView()
    private let alarmButton = UIButton(type: .system)
    private let stopsButton = UIButton(type: .system)
    private var transferView: UIView?
    private var onAlarm: (() -> Void)?
    private var onStops: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        cardView.backgroundColor = SettingsStyle.Color.card
        contentView.addSubview(cardView)
        cardView.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(SettingsStyle.Metric.cardInset)
        }

        panelView.backgroundColor = SettingsStyle.Color.background
        panelView.layer.cornerRadius = 12
        panelView.layer.cornerCurve = .continuous
        panelView.layer.masksToBounds = true
        cardView.addSubview(panelView)
        panelView.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.leading.trailing.bottom.equalToSuperview().inset(Self.panelInset)
        }

        configureActionButton(alarmButton, symbol: "bell", title: String(localized: "shuttle.expand.alarm"))
        configureActionButton(stopsButton, symbol: "list.bullet", title: String(localized: "shuttle.expand.all_stops"))
        alarmButton.accessibilityIdentifier = "shuttle.expand.alarm"
        stopsButton.accessibilityIdentifier = "shuttle.expand.all_stops"
        alarmButton.addTarget(self, action: #selector(alarmTapped), for: .touchUpInside)
        stopsButton.addTarget(self, action: #selector(stopsTapped), for: .touchUpInside)
        let actions = UIStackView(arrangedSubviews: [alarmButton, stopsButton])
        actions.axis = .horizontal
        actions.distribution = .fillEqually
        actions.spacing = 8
        actions.snp.makeConstraints { make in
            make.height.equalTo(Self.actionHeight)
        }

        panelStack.axis = .vertical
        panelStack.spacing = Self.verticalGap
        panelStack.addArrangedSubview(actions)
        panelView.addSubview(panelStack)
        panelStack.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(Self.panelTopPadding)
            make.leading.trailing.equalToSuperview().inset(12)
            make.bottom.equalToSuperview().inset(Self.panelBottomPadding)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        clearContent()
    }

    func setCardBottomRounded(_ rounded: Bool) {
        cardView.layer.cornerRadius = rounded ? 16 : 0
        cardView.layer.cornerCurve = .continuous
        cardView.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardView.clipsToBounds = rounded
    }

    static func preferredHeight(transferView: ShuttleTransferInfoView?) -> CGFloat {
        let panel = panelTopPadding + actionHeight + panelBottomPadding + panelInset
        guard let transferView, transferView.preferredHeight > 0 else { return panel }
        return transferView.preferredHeight + verticalGap + panel
    }

    func setup(
        transferView: ShuttleTransferInfoView?,
        isAlarmActive: Bool,
        onAlarm: @escaping () -> Void,
        onStops: @escaping () -> Void
    ) {
        clearContent()
        self.onAlarm = onAlarm
        self.onStops = onStops
        updateAlarmButton(isActive: isAlarmActive)
        guard let transferView, transferView.preferredHeight > 0 else { return }
        self.transferView = transferView
        panelStack.insertArrangedSubview(transferView, at: 0)
    }

    private func clearContent() {
        if let transferView, transferView.superview === panelStack {
            panelStack.removeArrangedSubview(transferView)
            transferView.removeFromSuperview()
        }
        transferView = nil
        onAlarm = nil
        onStops = nil
    }

    private func updateAlarmButton(isActive: Bool) {
        configureActionButton(
            alarmButton,
            symbol: isActive ? "bell.fill" : "bell",
            title: String(localized: isActive ? "shuttle.expand.alarm.on" : "shuttle.expand.alarm")
        )
    }

    private func configureActionButton(_ button: UIButton, symbol: String, title: String) {
        var configuration = UIButton.Configuration.filled()
        configuration.image = UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        )
        configuration.imagePadding = 8
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        configuration.baseForegroundColor = SettingsStyle.Color.tonalInk
        configuration.baseBackgroundColor = SettingsStyle.Color.tonalFill
        configuration.cornerStyle = .fixed
        configuration.background.cornerRadius = 22
        configuration.titleLineBreakMode = .byWordWrapping
        configuration.titleAlignment = .center
        var attributed = AttributedString(title)
        attributed.font = SettingsStyle.font(15, bold: true)
        configuration.attributedTitle = attributed
        button.configuration = configuration
        button.titleLabel?.numberOfLines = 2
    }

    @objc
    private func alarmTapped() {
        onAlarm?()
    }

    @objc
    private func stopsTapped() {
        onStops?()
    }
}
