//
//  SubwayHeroView.swift
//  hyuabot
//
//  Android SubwayComponents.kt SubwayHero (the first train each way on the line colour), plus the
//  no-service card (ServiceEndedCard.kt) and the error block (SubwayErrorBlock), mirroring BusHeroView.
//

import SnapKit
import UIKit

/// The first train each way for the hero; nil means that direction has no more trains today.
struct SubwayHeroContent: Equatable {
    let line: SubwayLine
    let upTitle: String
    let downTitle: String
    let up: SubwayArrivalRowModel?
    let down: SubwayArrivalRowModel?

    /// Both directions ended: the service-ended card replaces the hero.
    var isServiceEnded: Bool { up == nil && down == nil }

    init?(sections: [SubwaySectionContent], line: SubwayLine) {
        guard sections.count >= 2,
              case let .arrivals(upRows) = sections[0].rows,
              case let .arrivals(downRows) = sections[1].rows else { return nil }
        self.line = line
        upTitle = sections[0].title
        downTitle = sections[1].title
        up = upRows.first
        down = downRows.first
    }
}

/// Android SubwayHeroPalette (SubwayStyle.kt). The line colours are the same in light and dark.
struct SubwayHeroPalette {
    let background: UIColor
    let text: UIColor
    let sub: UIColor
    let faint: UIColor
    let divider: UIColor
    let badgeBackground: UIColor
    let badgeInk: UIColor
    let big: UIColor

    static func of(_ line: SubwayLine) -> SubwayHeroPalette {
        switch line {
        case .line4:
            SubwayHeroPalette(
                background: SettingsStyle.Android.line4Surface, text: .white, sub: .white, faint: .white,
                divider: UIColor.white.withAlphaComponent(0.35), badgeBackground: .white,
                badgeInk: SettingsStyle.Android.line4Surface, big: .white
            )
        case .suin:
            SubwayHeroPalette(
                background: SettingsStyle.Android.suinSurface, text: .white,
                sub: UIColor.white.withAlphaComponent(0.78), faint: UIColor.white.withAlphaComponent(0.6),
                divider: SettingsStyle.Android.suin.withAlphaComponent(0.35), badgeBackground: SettingsStyle.Android.suin,
                badgeInk: SettingsStyle.Android.suinSurface, big: SettingsStyle.Android.suin
            )
        }
    }
}

final class SubwayHeroView: UIView {
    private let stack = UIStackView()
    private var content: SubwayHeroContent?

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityIdentifier = "subway.hero"
        stack.axis = .vertical
        stack.spacing = 16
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

    func configure(_ content: SubwayHeroContent) {
        guard content != self.content else { return }
        self.content = content
        rebuild()
    }

    private var isLargeFont: Bool {
        traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let content else { return }
        let palette = SubwayHeroPalette.of(content.line)
        backgroundColor = palette.background

        let badge = SubwayLineBadgeView(size: .regular)
        badge.configure(
            text: SubwayDisplayLogic.routeLine(content.line).badgeText,
            fill: palette.badgeBackground, ink: palette.badgeInk
        )
        let station = UILabel()
        station.adjustsFontForContentSizeCategory = true
        station.attributedText = SettingsStyle.attributedText(
            String(localized: "subway.c.station_name"), font: SettingsStyle.font(13, bold: true),
            color: palette.sub, lineHeight: 18, lineBreakMode: .byTruncatingTail
        )
        let stationRow = UIStackView(arrangedSubviews: [badge, station])
        stationRow.axis = .horizontal
        stationRow.alignment = .center
        stationRow.spacing = 8
        stack.addArrangedSubview(stationRow)

        let vertical = isLargeFont
        let halves = UIStackView()
        halves.axis = vertical ? .vertical : .horizontal
        halves.alignment = .fill
        halves.spacing = vertical ? 16 : 0
        let upHalf = makeHalf(title: content.upTitle, row: content.up, palette: palette)
        let downHalf = makeHalf(title: content.downTitle, row: content.down, palette: palette)
        let divider = UIView()
        divider.backgroundColor = palette.divider
        if vertical {
            [upHalf, divider, downHalf].forEach(halves.addArrangedSubview)
            divider.snp.makeConstraints { $0.height.equalTo(1) }
        } else {
            // Up on the left with 16 end padding, a 1 divider, down on the right with 16 start padding.
            let left = Self.padded(upHalf, leading: 0, trailing: 16)
            let right = Self.padded(downHalf, leading: 16, trailing: 0)
            [left, divider, right].forEach(halves.addArrangedSubview)
            divider.snp.makeConstraints { $0.width.equalTo(1) }
            left.snp.makeConstraints { $0.width.equalTo(right) }
        }
        stack.addArrangedSubview(halves)

        let ended = String(localized: "subway.c.service_ended")
        let upSentence = content.up?.accessibilityLabel ?? ended
        let downSentence = content.down?.accessibilityLabel ?? ended
        accessibilityLabel = String(
            format: String(localized: "subway.c.a11y_hero"),
            "\(content.upTitle) \(upSentence). \(content.downTitle) \(downSentence)"
        )
    }

    private static func padded(_ view: UIView, leading: CGFloat, trailing: CGFloat) -> UIView {
        let wrapper = UIView()
        wrapper.addSubview(view)
        view.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.bottom.lessThanOrEqualToSuperview()
            // Hug the content when nothing taller sits beside it, so the wrapper's height is not ambiguous.
            make.bottom.equalToSuperview().priority(.low)
            make.leading.equalToSuperview().inset(leading)
            make.trailing.equalToSuperview().inset(trailing)
        }
        return wrapper
    }

    private func makeHalf(title: String, row: SubwayArrivalRowModel?, palette: SubwayHeroPalette) -> UIView {
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 4
        // A direction with no more trains centres its title and "운행 종료".
        column.alignment = row == nil ? .center : .leading
        let titleLabel = UILabel()
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(13, bold: true), color: palette.sub, lineHeight: 18,
            lineBreakMode: .byTruncatingTail
        )
        column.addArrangedSubview(titleLabel)
        let big = UILabel()
        big.numberOfLines = 1
        big.adjustsFontSizeToFitWidth = true
        big.minimumScaleFactor = 0.6
        big.snp.makeConstraints { $0.height.greaterThanOrEqualTo(48) }
        column.addArrangedSubview(big)
        guard let row else {
            big.attributedText = Self.wordText(String(localized: "subway.c.service_ended"), color: palette.text)
            return column
        }
        let bigColor = row.isRealtime ? palette.big : palette.faint
        big.attributedText = row.isSoon
            ? Self.wordText(String(localized: "subway.realtime.soon"), color: bigColor)
            : Self.minutesText(row.minutes, color: bigColor)

        let destination = UILabel()
        destination.setKoreanTranslatedText(row.destination)
        let destinationText = SettingsStyle.attributedText(
            destination.text ?? row.destination, font: SettingsStyle.font(15, bold: true), color: palette.text,
            lineHeight: 20, lineBreakMode: .byTruncatingTail
        )
        if let line = row.line {
            // Merged 안산·오이도 방면: the line dot, with a white ring so it reads on the line-coloured hero.
            let dot = NSMutableAttributedString(string: "● ", attributes: [
                .font: SettingsStyle.font(10, bold: true),
                .foregroundColor: line == .suin ? SettingsStyle.Android.suin : UIColor.white,
                .baselineOffset: 2
            ])
            dot.append(destinationText)
            destination.attributedText = dot
        } else {
            destination.attributedText = destinationText
        }
        destination.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let destinationLine = SubwayTitleBadgeLine(
            destination: destination,
            lastBadge: row.isLast ? makeSubwayHeroLastBadge() : nil,
            delayBadge: row.delayText.map(makeSubwayHeroDelayBadge)
        )
        column.addArrangedSubview(destinationLine)
        if let subtitle = row.subtitle {
            let label = UILabel()
            label.attributedText = SettingsStyle.attributedText(
                subtitle, font: SettingsStyle.font(13), color: palette.sub, lineHeight: 18, lineBreakMode: .byTruncatingTail
            )
            column.addArrangedSubview(label)
        }
        return column
    }

    /// HeroWordText: "곧 도착" / "운행 종료" at 32/48 bold, −0.5 tracking.
    static func wordText(_ text: String, color: UIColor) -> NSAttributedString {
        let value = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
            text, font: SettingsStyle.font(32, bold: true), color: color, lineHeight: 48
        ))
        value.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: value.length))
        return value
    }

    /// "13" at 40/48 bold tnum (−0.5 tracking), a 2 gap, then "분" at 20 bold on the same baseline.
    static func minutesText(_ minutes: Int, color: UIColor) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
            "\(minutes)", font: SettingsStyle.monospacedDigitFont(40, bold: true), color: color, lineHeight: 48
        ))
        let length = text.length
        if length > 1 { text.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: length - 1)) }
        text.addAttribute(.kern, value: 2, range: NSRange(location: length - 1, length: 1))
        var unit = text.attributes(at: 0, effectiveRange: nil)
        unit[.font] = SettingsStyle.font(20, bold: true)
        unit[.kern] = 0
        text.append(NSAttributedString(string: String(localized: "subway.c.minutes_unit"), attributes: unit))
        return text
    }
}

/// Delay badge on the hero: the same white capsule as the last-train badge, in the amber ink.
private func makeSubwayHeroDelayBadge(_ text: String) -> UIView {
    let badge = HYUPaddedLabel()
    badge.padding = UIEdgeInsets(top: 0, left: 7, bottom: 0, right: 7)
    badge.text = text
    badge.font = SettingsStyle.font(12, bold: true)
    badge.textColor = SettingsStyle.Android.heroDelayInk
    badge.backgroundColor = .white
    badge.layer.cornerRadius = 10
    badge.clipsToBounds = true
    badge.snp.makeConstraints { $0.height.greaterThanOrEqualTo(20) }
    badge.setContentHuggingPriority(.required, for: .horizontal)
    badge.setContentCompressionResistancePriority(.required, for: .horizontal)
    return badge
}

/// Android SubwayHeroLastBadge: white capsule, #D70015 text (same in dark), 20 high, 7 padding.
private func makeSubwayHeroLastBadge() -> UIView {
    let badge = HYUPaddedLabel()
    badge.padding = UIEdgeInsets(top: 0, left: 7, bottom: 0, right: 7)
    badge.text = String(localized: "subway.chip.last")
    badge.font = SettingsStyle.font(12, bold: true)
    badge.textColor = SettingsStyle.Android.heroLastInk
    badge.backgroundColor = .white
    badge.layer.cornerRadius = 10
    badge.clipsToBounds = true
    badge.snp.makeConstraints { $0.height.greaterThanOrEqualTo(20) }
    badge.setContentHuggingPriority(.required, for: .horizontal)
    badge.setContentCompressionResistancePriority(.required, for: .horizontal)
    return badge
}

/// Android ServiceEndedCard: replaces the hero when neither direction has a train.
final class SubwayServiceEndedCardView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityIdentifier = "subway.service_ended"
        let icon = UIImageView(image: UIImage(
            systemName: "moon", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Android.iconTertiary
        icon.contentMode = .center
        let title = UILabel()
        title.numberOfLines = 0
        title.adjustsFontForContentSizeCategory = true
        title.attributedText = SettingsStyle.attributedText(
            String(localized: "subway.c.empty_ended"), font: SettingsStyle.font(17, bold: true),
            color: SettingsStyle.Color.text, lineHeight: 22, alignment: .center
        )
        let body = UILabel()
        body.numberOfLines = 0
        body.adjustsFontForContentSizeCategory = true
        body.attributedText = SettingsStyle.attributedText(
            String(localized: "subway.c.service_ended_body"), font: SettingsStyle.font(13),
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
        accessibilityLabel = String(localized: "subway.c.empty_ended") + ", " + String(localized: "subway.c.service_ended_body")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// Android SubwayErrorBlock (MessageBlock): the error mascot, a 17 bold title, a 15 body and an outlined retry button,
/// 72 below the segment with 32 side padding.
final class SubwayErrorBlockView: UIView {
    var onRetry: (() -> Void)?
    let retryButton = UIButton(type: .system)

    init(title: String) {
        super.init(frame: .zero)
        accessibilityIdentifier = "subway.error"
        let mascot = MascotImageView(.error)
        let titleLabel = UILabel()
        titleLabel.numberOfLines = 0
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        titleLabel.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(17, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 22, alignment: .center
        )
        let body = UILabel()
        body.numberOfLines = 0
        body.adjustsFontForContentSizeCategory = true
        body.attributedText = SettingsStyle.attributedText(
            String(localized: "subway.c.error_body"), font: SettingsStyle.font(15),
            color: SettingsStyle.Color.secondaryText, lineHeight: 20, alignment: .center
        )
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "subway.c.retry"),
            attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 24, bottom: 10, trailing: 24)
        config.background.cornerRadius = 20
        config.background.strokeWidth = 1
        config.background.strokeColor = SettingsStyle.Android.outline
        config.cornerStyle = .fixed
        retryButton.configuration = config
        retryButton.accessibilityIdentifier = "subway.error.retry"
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

    @objc
    private func retryTapped() {
        onRetry?()
    }
}
