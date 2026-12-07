//
//  BusHeroView.swift
//  hyuabot
//
//  Android BusComponents.kt BusHero: the earliest bus of each card (at most two) on the theme colour,
//  plus the no-service card (ServiceEndedCard.kt) and the realtime error block (BusCommon.kt BusErrorBlock).
//

import SnapKit
import UIKit

final class BusHeroView: UIView {
    private let stack = UIStackView()
    private var entries: [BusHeroEntry] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityIdentifier = "bus.hero"
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(20) }
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.rebuild()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ entries: [BusHeroEntry]) {
        self.entries = Array(entries.prefix(BusDisplayLogic.heroCount))
        rebuild()
    }

    private var isLargeFont: Bool {
        traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let first = entries.first else { return }
        let theme = SettingsStyle.Android.busTheme(routeName: first.row.route)
        backgroundColor = theme.hero
        let vertical = isLargeFont && entries.count == 2
        stack.axis = vertical ? .vertical : .horizontal
        stack.alignment = .fill
        stack.distribution = .fill
        stack.spacing = 16
        for (index, entry) in entries.enumerated() {
            if index > 0 {
                let divider = UIView()
                divider.backgroundColor = theme.heroDivider
                stack.addArrangedSubview(divider)
                divider.snp.makeConstraints { vertical ? $0.height.equalTo(1) : $0.width.equalTo(1) }
            }
            stack.addArrangedSubview(makeCell(entry))
        }
        if entries.count == 2, !vertical, let firstCell = stack.arrangedSubviews.first,
           let lastCell = stack.arrangedSubviews.last {
            firstCell.snp.makeConstraints { $0.width.equalTo(lastCell) }
        }
        accessibilityLabel = entries.map { entry in
            // Only what the hero shows: no arrival time and no full-bus seats.
            let row = entry.row
            let shown = BusArrivalRowModel(
                route: row.route, isRealtime: row.isRealtime, primary: row.primary, remaining: row.remaining,
                seats: row.seats.isAvailable ? row.seats : .unknown, isLowFloor: row.isLowFloor,
                destinationArrival: nil, minutes: row.minutes
            )
            return BusStopName.title(for: entry.stopID) + " " + BusArrivalRowView.accessibilityText(shown)
        }.joined(separator: ". ")
    }

    private func makeCell(_ entry: BusHeroEntry) -> UIView {
        let row = entry.row
        let theme = SettingsStyle.Android.busTheme(routeName: row.route)
        let bigColor = row.isRealtime ? theme.onHero : theme.heroFaint
        let shortName = BusRealtimeSections.shortName(for: entry.stopID)
        let stop = UILabel()
        stop.numberOfLines = isLargeFont ? 2 : 1
        stop.adjustsFontForContentSizeCategory = true
        stop.attributedText = SettingsStyle.attributedText(
            shortName.isEmpty ? BusStopName.title(for: entry.stopID) : shortName,
            font: SettingsStyle.font(13, bold: true), color: theme.heroSub, lineHeight: 18,
            lineBreakMode: .byTruncatingTail
        )
        let big = UILabel()
        big.numberOfLines = 1
        big.adjustsFontForContentSizeCategory = true
        big.adjustsFontSizeToFitWidth = true
        big.minimumScaleFactor = 0.6
        big.attributedText = Self.bigText(row, color: bigColor)
        big.snp.makeConstraints { $0.height.greaterThanOrEqualTo(48) }

        let badge = BusHeroBadgeView(route: row.route, theme: theme)
        let detailLine = UIStackView(arrangedSubviews: [badge])
        detailLine.axis = .horizontal
        detailLine.alignment = .center
        detailLine.spacing = 6
        let detailText = Self.detailText(row)
        if !detailText.isEmpty {
            let detail = UILabel()
            detail.numberOfLines = 1
            detail.adjustsFontForContentSizeCategory = true
            detail.attributedText = SettingsStyle.attributedText(
                detailText, font: SettingsStyle.monospacedDigitFont(15, bold: true), color: theme.onHero,
                lineHeight: 20, lineBreakMode: .byTruncatingTail
            )
            detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            detailLine.addArrangedSubview(detail)
        }
        let cell = UIStackView(arrangedSubviews: [stop, big, detailLine])
        cell.axis = .vertical
        cell.alignment = .leading
        cell.spacing = 4
        let wrapper = UIView()
        wrapper.addSubview(cell)
        cell.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.lessThanOrEqualToSuperview()
            // Hug the content when nothing taller sits beside it, so the wrapper's height is not ambiguous.
            make.bottom.equalToSuperview().priority(.low)
        }
        return wrapper
    }

    /// "4" at 40/48 bold tnum (−0.5 tracking), a 2 gap, then "분" at 20 bold on the same baseline. Soon: "곧 도착" at 32.
    static func bigText(_ row: BusArrivalRowModel, color: UIColor) -> NSAttributedString {
        if row.remaining == .soon {
            return SettingsStyle.attributedText(
                String(localized: "bus.c.soon_arrival"), font: SettingsStyle.font(32, bold: true), color: color, lineHeight: 48
            )
        }
        let minutes = if case let .minutes(value) = row.remaining { value } else { row.minutes }
        let text = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
            "\(minutes)", font: SettingsStyle.monospacedDigitFont(40, bold: true), color: color, lineHeight: 48
        ))
        let digits = NSRange(location: 0, length: text.length)
        text.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: max(0, digits.length - 1)))
        text.addAttribute(.kern, value: 2, range: NSRange(location: digits.length - 1, length: 1))
        var unit = text.attributes(at: 0, effectiveRange: nil)
        unit[.font] = SettingsStyle.font(20, bold: true)
        unit[.kern] = 0
        text.append(NSAttributedString(string: String(localized: "bus.c.minutes_unit"), attributes: unit))
        return text
    }

    /// "2전 · 22석": stops-away and available seats only. A full bus and the arrival time never show here.
    static func detailText(_ row: BusArrivalRowModel) -> String {
        var parts: [String] = []
        if row.isRealtime, case let .stopsBefore(count) = row.primary {
            parts.append(String(format: String(localized: "bus.c.stops_before"), count))
        }
        if case let .available(count) = row.seats {
            parts.append(String(format: String(localized: "bus.c.seats"), count))
        }
        return parts.joined(separator: " · ")
    }
}

extension BusArrivalRowModel.Seats {
    fileprivate var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }
}

/// Android BusHeroBadge: the route badge inverted on the hero colour (min 22 × 22 capsule, 12 bold tnum).
private final class BusHeroBadgeView: UIView {
    private let label = UILabel()

    init(route: String, theme: SettingsStyle.Android.BusTheme) {
        super.init(frame: .zero)
        backgroundColor = theme.heroBadgeBackground
        layer.cornerRadius = 11
        label.font = SettingsStyle.monospacedDigitFont(12, bold: true)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = theme.heroBadgeText
        label.text = route
        label.textAlignment = .center
        addSubview(label)
        let padding: CGFloat = route.count >= 4 ? 6 : 7
        label.snp.makeConstraints { make in
            make.centerY.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(padding)
        }
        snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(22)
            make.width.greaterThanOrEqualTo(22)
            make.height.greaterThanOrEqualTo(label).offset(2)
        }
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }
}

/// Android ServiceEndedCard: shown in the hero slot when no card on the tab has a bus.
final class BusServiceEndedCardView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        let icon = UIImageView(image: UIImage(
            systemName: "moon", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Android.iconTertiary
        icon.contentMode = .center
        let title = UILabel()
        title.numberOfLines = 0
        title.adjustsFontForContentSizeCategory = true
        title.attributedText = SettingsStyle.attributedText(
            String(localized: "bus.c.empty_title"), font: SettingsStyle.font(17, bold: true),
            color: SettingsStyle.Color.text, lineHeight: 22, alignment: .center
        )
        let body = UILabel()
        body.numberOfLines = 0
        body.adjustsFontForContentSizeCategory = true
        body.attributedText = SettingsStyle.attributedText(
            String(localized: "bus.c.service_ended_body"), font: SettingsStyle.font(13),
            color: SettingsStyle.Color.secondaryText, lineHeight: 18, alignment: .center
        )
        let stack = UIStackView(arrangedSubviews: [icon, title, body])
        stack.axis = .vertical
        stack.alignment = .center
        stack.setCustomSpacing(10, after: icon)
        stack.setCustomSpacing(2, after: title)
        addSubview(stack)
        icon.snp.makeConstraints { $0.size.equalTo(24) }
        stack.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(20)
            make.top.greaterThanOrEqualToSuperview().inset(20)
            make.bottom.lessThanOrEqualToSuperview().inset(20)
            make.centerY.equalToSuperview()
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(136) }
        accessibilityLabel = String(localized: "bus.c.empty_title") + ", " + String(localized: "bus.c.service_ended_body")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// Android BusErrorBlock / MessageBlock: the error mascot, a 17 bold title, a 15 body and an outlined retry button.
final class BusErrorBlockView: UIView {
    var onRetry: (() -> Void)?
    let retryButton = UIButton(type: .system)
    private let titleLabel = UILabel()

    init(title: String) {
        super.init(frame: .zero)
        let mascot = MascotImageView(.error)
        titleLabel.numberOfLines = 0
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        titleLabel.accessibilityIdentifier = "bus.error.title"
        setTitle(title)
        let body = UILabel()
        body.numberOfLines = 0
        body.adjustsFontForContentSizeCategory = true
        body.attributedText = SettingsStyle.attributedText(
            String(localized: "bus.c.error_body"), font: SettingsStyle.font(15),
            color: SettingsStyle.Color.secondaryText, lineHeight: 20, alignment: .center
        )
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "bus.c.retry"),
            attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 24, bottom: 10, trailing: 24)
        config.background.cornerRadius = 20
        config.background.strokeWidth = 1
        config.background.strokeColor = SettingsStyle.Android.outline
        config.cornerStyle = .fixed
        retryButton.configuration = config
        retryButton.accessibilityIdentifier = "bus.error.retry"
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(40) }
        let stack = UIStackView(arrangedSubviews: [mascot, titleLabel, body, retryButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.setCustomSpacing(16, after: mascot)
        stack.setCustomSpacing(4, after: titleLabel)
        stack.setCustomSpacing(20, after: body)
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(72)
            make.bottom.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(12)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setTitle(_ title: String) {
        titleLabel.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(17, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 22, alignment: .center
        )
    }

    @objc
    private func retryTapped() {
        onRetry?()
    }
}
