//
//  ShuttleOrderCardViews.swift
//  hyuabot
//
//  Android ShuttleOrderCardView (departure-order mode): one card titled "%s 출발" (ShuttleCardHeader, minimum 56,
//  17/22 bold) with the departure rows, closed by one "%s 방면 시간표" link per direction (ShuttleCardLink:
//  full-width divider, centred clock 16 + labelLarge primary, 44 high).
//

import SnapKit
import UIKit

final class ShuttleOrderCardHeaderView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "ShuttleOrderCardHeaderView"
    static let height: CGFloat = 56

    private let card = UIView()
    private let titleLabel = UILabel()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        backgroundView = UIView()
        backgroundView?.backgroundColor = .clear
        contentView.backgroundColor = .clear
        card.backgroundColor = SettingsStyle.Color.card
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        contentView.addSubview(card)
        card.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.screenGutter)
            make.top.bottom.equalToSuperview()
        }
        titleLabel.numberOfLines = 1
        titleLabel.accessibilityTraits = .header
        card.addSubview(titleLabel)
        titleLabel.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(stopName: String) {
        titleLabel.attributedText = SettingsStyle.attributedText(
            String(format: String(localized: "shuttle.c.order_title"), stopName),
            font: SettingsStyle.font(17, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 22,
            lineBreakMode: .byTruncatingTail
        )
    }
}

final class ShuttleOrderCardFooterView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "ShuttleOrderCardFooterView"
    static let linkHeight: CGFloat = 44

    static func height(linkCount: Int) -> CGFloat {
        CGFloat(linkCount) * (1 + linkHeight) + ShuttleRealtimeFooterView.cardGap
    }

    private let card = UIView()
    private let stack = UIStackView()
    private var onTap: ((Int) -> Void)?

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        backgroundView = UIView()
        backgroundView?.backgroundColor = .clear
        contentView.backgroundColor = .clear
        card.backgroundColor = SettingsStyle.Color.card
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        card.clipsToBounds = true
        contentView.addSubview(card)
        card.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.screenGutter)
            make.top.equalToSuperview()
            make.bottom.equalToSuperview().offset(-ShuttleRealtimeFooterView.cardGap)
        }
        stack.axis = .vertical
        card.addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// `directions` are the bare direction names in section order; `onTap` receives the section.
    func configure(directions: [String], onTap: @escaping (Int) -> Void) {
        self.onTap = onTap
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, direction) in directions.enumerated() {
            let divider = UIView()
            divider.backgroundColor = SettingsStyle.Color.separator
            divider.snp.makeConstraints { $0.height.equalTo(1) }
            stack.addArrangedSubview(divider)
            let button = UIButton(type: .system)
            var configuration = UIButton.Configuration.plain()
            var title = AttributedString(String(format: String(localized: "shuttle.c.order_link"), direction))
            title.font = SettingsStyle.font(14, bold: true)
            title.foregroundColor = SettingsStyle.Color.link
            configuration.attributedTitle = title
            configuration.baseForegroundColor = SettingsStyle.Color.link
            configuration.image = UIImage(
                systemName: "clock",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            )
            configuration.imagePadding = 6
            configuration.contentInsets = .zero
            button.configuration = configuration
            button.tag = index
            button.addTarget(self, action: #selector(linkTapped(_:)), for: .touchUpInside)
            button.snp.makeConstraints { $0.height.equalTo(Self.linkHeight) }
            stack.addArrangedSubview(button)
        }
    }

    @objc
    private func linkTapped(_ sender: UIButton) {
        AnalyticsManager.logSelect(.shuttleShowEntireTimetable)
        onTap?(sender.tag)
    }
}
