//
//  CampusHeroViews.swift
//  hyuabot
//
//  Android CampusScreen.kt hero region: HeroSkeleton, ErrorCard, HeroSurface, CommuterHero and EventHero.
//

import SnapKit
import UIKit

@MainActor
func campusLabel(
    _ text: String, font: UIFont, color: UIColor, lineHeight: CGFloat, lines: Int = 0,
    alignment: NSTextAlignment = .natural
) -> UILabel {
    let label = UILabel()
    label.numberOfLines = lines
    label.adjustsFontForContentSizeCategory = true
    label.attributedText = SettingsStyle.attributedText(
        text, font: font, color: color, lineHeight: lineHeight, alignment: alignment,
        lineBreakMode: lines == 0 ? .byWordWrapping : .byTruncatingTail
    )
    return label
}

/// Android CampusIcons.HeroChevron: 16pt, white at 60%.
@MainActor
func campusHeroChevron() -> UIImageView {
    let view = UIImageView(image: UIImage(
        systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
    ))
    view.tintColor = SettingsStyle.Android.heroChevron
    view.contentMode = .center
    view.isAccessibilityElement = false
    view.setContentHuggingPriority(.required, for: .horizontal)
    view.setContentCompressionResistancePriority(.required, for: .horizontal)
    view.snp.makeConstraints { $0.size.equalTo(16) }
    return view
}

/// 40/48 bold tabular digits with -0.5 tracking (the big badge or departure time).
@MainActor
func campusBigNumber(_ text: String, crossedOut: Bool = false) -> UILabel {
    let label = UILabel()
    label.numberOfLines = 1
    label.adjustsFontForContentSizeCategory = true
    let color: UIColor = crossedOut ? SettingsStyle.Android.heroSecondary : .white
    let value = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
        text, font: SettingsStyle.monospacedDigitFont(40, bold: true), color: color, lineHeight: 48
    ))
    let range = NSRange(location: 0, length: value.length)
    value.addAttribute(.kern, value: -0.5, range: range)
    if crossedOut {
        value.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: range)
        value.addAttribute(.strikethroughColor, value: color, range: range)
    }
    label.attributedText = value
    label.setContentHuggingPriority(.required, for: .horizontal)
    label.setContentCompressionResistancePriority(.required, for: .horizontal)
    return label
}

/// Running: an accent dot with a 3pt ring drawn outside it. Otherwise a hollow 8pt dot with a 1.5 border in white 72%.
final class CampusStatusDotView: UIView {
    private let ring = UIView()
    private let core = UIView()
    private let filled: Bool

    init(filled: Bool) {
        self.filled = filled
        super.init(frame: .zero)
        isAccessibilityElement = false
        isUserInteractionEnabled = false
        addSubview(ring)
        addSubview(core)
        ring.layer.cornerRadius = 7
        core.layer.cornerRadius = 4
        ring.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(14) }
        core.snp.makeConstraints { $0.edges.equalToSuperview() }
        snp.makeConstraints { $0.size.equalTo(8) }
        setContentHuggingPriority(.required, for: .horizontal)
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func refresh() {
        ring.isHidden = !filled
        ring.backgroundColor = SettingsStyle.Android.commuterHeroDotRing
        core.backgroundColor = filled ? SettingsStyle.Android.accent : .clear
        core.layer.borderWidth = filled ? 0 : 1.5
        core.layer.borderColor = SettingsStyle.Android.heroSecondary.cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        refresh()
    }
}

/// HeroSkeleton: 126 tall, radius 20, surfaceContainerHighest, no pulse.
final class CampusHeroSkeletonView: UIView {
    init() {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Android.surfaceContainerHighest
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "campus.c.loading_a11y")
        accessibilityIdentifier = "campus.hero.loading"
        snp.makeConstraints { $0.height.equalTo(126) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// ErrorCard: a cloud-off tile, the message and a primaryContainer retry pill.
final class CampusErrorCardView: UIView {
    var onRetry: (() -> Void)?

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "campus.hero.error"
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 24
        layer.cornerCurve = .continuous

        let tile = UIView()
        tile.backgroundColor = SettingsStyle.Android.surfaceContainerHighest
        tile.layer.cornerRadius = 20
        tile.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(
            systemName: "icloud.slash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Color.secondaryText
        icon.contentMode = .center
        tile.addSubview(icon)
        icon.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(28) }
        tile.snp.makeConstraints { $0.size.equalTo(56) }

        let message = campusLabel(
            String(localized: "campus.c.error"), font: SettingsStyle.font(16), color: SettingsStyle.Color.text,
            lineHeight: 20, alignment: .center
        )

        let retry = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.attributedTitle = AttributedString(
            String(localized: "campus.c.retry"),
            attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        config.image = UIImage(
            systemName: "arrow.clockwise", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        )
        config.imagePadding = 8
        config.baseBackgroundColor = SettingsStyle.Android.primaryContainer
        config.baseForegroundColor = SettingsStyle.Android.onPrimaryContainer
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 24)
        retry.configuration = config
        retry.accessibilityIdentifier = "campus.retry"
        retry.addAction(UIAction { [weak self] _ in self?.onRetry?() }, for: .touchUpInside)
        retry.snp.makeConstraints { $0.height.equalTo(40) }

        let stack = UIStackView(arrangedSubviews: [tile, message, retry])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 24, left: 16, bottom: 24, right: 16)) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// HeroSurface: brandDeep, radius 20, padding 20, children 16 apart, alpha 0.9 while pressed.
/// The whole card is one button for VoiceOver.
class CampusHeroControl: UIControl {
    let stack = UIStackView()

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.9 : 1 }
    }

    init(description: String) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Android.brandDeep
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = description
        stack.axis = .vertical
        stack.spacing = 16
        stack.isUserInteractionEnabled = false
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(20) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

enum CampusText {
    static func badge(_ badge: CampusEventBadge) -> String {
        switch badge {
        case .ongoing: String(localized: "campus.c.event_ongoing")
        case .days(let days): String(format: String(localized: "campus.c.event_days"), days)
        }
    }

    static func rowDescription(_ event: CampusEvent) -> String {
        String(format: String(localized: "campus.c.event_row_desc"), event.title, event.meta, badge(event.badge))
    }

    static func spokenTime(_ time: String) -> String {
        let parts = time.split(separator: ":").map(String.init)
        guard parts.count == 2 else { return time }
        return String(format: String(localized: "campus.c.spoken_time"), parts[0], parts[1])
    }

    static func commuterState(_ hero: CampusCommuterHero) -> String {
        if hero.departed { return String(localized: "campus.c.commuter_departed") }
        return hero.running ? String(localized: "campus.c.commuter_running") : String(localized: "campus.c.commuter_before_run")
    }

    static func commuterDescription(_ hero: CampusCommuterHero) -> String {
        let state = commuterState(hero)
        if hero.arriveTime != CampusLogic.placeholder {
            return String(
                format: String(localized: "campus.c.commuter_hero_desc"),
                hero.routeName, hero.routeSummary, state, hero.departStop, spokenTime(hero.departTime),
                hero.arriveStop, spokenTime(hero.arriveTime)
            )
        }
        return String(
            format: String(localized: "campus.c.commuter_hero_desc_no_arrival"),
            hero.routeName, hero.routeSummary, state, hero.departStop, spokenTime(hero.departTime), hero.arriveStop
        )
    }
}

/// EventHero: the first event's badge in large type, its title and meta, then up to two folded rows.
final class CampusEventHeroControl: CampusHeroControl {
    init(first: CampusEvent, rest: [CampusEvent]) {
        super.init(description: String(format: String(localized: "campus.c.event_hero_desc"), CampusText.rowDescription(first)))
        accessibilityIdentifier = "campus.hero.events"
        let bold13 = SettingsStyle.font(13, bold: true)

        let caption = UIStackView(arrangedSubviews: [
            CampusStatusDotView(filled: true),
            campusLabel(String(localized: "campus.c.events_title"), font: bold13, color: SettingsStyle.Android.heroSecondary,
                        lineHeight: 18, lines: 1)
        ])
        caption.axis = .horizontal
        caption.alignment = .center
        caption.spacing = 6
        let captionRow = UIStackView(arrangedSubviews: [caption, UIView()])
        captionRow.axis = .horizontal
        let title = campusLabel(first.title, font: SettingsStyle.font(15, bold: true), color: .white, lineHeight: 20, lines: 2)
        let meta = campusLabel(first.meta, font: SettingsStyle.monospacedDigitFont(13), color: SettingsStyle.Android.heroSecondary,
                               lineHeight: 18, lines: 1)
        let middle = UIStackView(arrangedSubviews: [captionRow, title, meta])
        middle.axis = .vertical
        middle.spacing = 2
        middle.setContentHuggingPriority(.defaultLow, for: .horizontal)
        middle.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let top = UIStackView(arrangedSubviews: [campusBigNumber(CampusText.badge(first.badge)), middle, campusHeroChevron()])
        top.axis = .horizontal
        top.alignment = .center
        top.spacing = 16
        stack.addArrangedSubview(top)

        guard !rest.isEmpty else { return }
        // Pulled up 4 so the gap above the divider is 12.
        stack.setCustomSpacing(12, after: top)
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Android.heroDivider
        divider.snp.makeConstraints { $0.height.equalTo(1) }
        let rows = UIStackView(arrangedSubviews: [divider])
        rows.axis = .vertical
        rows.setCustomSpacing(8, after: divider)
        let digits = SettingsStyle.monospacedDigitFont(13, bold: true)
        for event in rest {
            let date = campusLabel(event.monthDay, font: digits, color: SettingsStyle.Android.heroSecondary, lineHeight: 18, lines: 1)
            date.setContentHuggingPriority(.required, for: .horizontal)
            date.setContentCompressionResistancePriority(.required, for: .horizontal)
            date.snp.makeConstraints { $0.width.greaterThanOrEqualTo(30) }
            let name = campusLabel(event.title, font: SettingsStyle.font(14), color: .white, lineHeight: 20, lines: 1)
            name.setContentHuggingPriority(.defaultLow, for: .horizontal)
            name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let badge = campusLabel(CampusText.badge(event.badge), font: digits, color: .white, lineHeight: 18, lines: 1)
            badge.setContentHuggingPriority(.required, for: .horizontal)
            badge.setContentCompressionResistancePriority(.required, for: .horizontal)
            let row = UIStackView(arrangedSubviews: [date, name, badge])
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 12
            row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(28) }
            rows.addArrangedSubview(row)
        }
        stack.addArrangedSubview(rows)
    }
}

/// CommuterHero: route and status on top, then the departure time, the stops and a chevron.
/// At a font scale of 1.3 or more the status moves below the route and wraps, and the body stacks
/// (time and chevron, then the stops) and allows two lines.
final class CampusCommuterHeroControl: CampusHeroControl {
    init(hero: CampusCommuterHero, stacked: Bool) {
        super.init(description: CampusText.commuterDescription(hero))
        accessibilityIdentifier = "campus.hero.commuter"
        stack.addArrangedSubview(Self.makeTop(hero, stacked: stacked))
        stack.addArrangedSubview(Self.makeBody(hero, stacked: stacked))
    }

    /// Caption, route badge, summary and status. The summary gives way first, then the caption and the status,
    /// so the row never outgrows the card; stacked, the status takes its own line and wraps.
    private static func makeTop(_ hero: CampusCommuterHero, stacked: Bool) -> UIView {
        let bold13 = SettingsStyle.font(13, bold: true)
        let title = campusLabel(String(localized: "campus.c.commuter"), font: bold13, color: SettingsStyle.Android.heroSecondary,
                                lineHeight: 18, lines: 1)
        title.setContentHuggingPriority(.required, for: .horizontal)
        title.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        let badge = makeBadge(hero.routeName)
        let summary = campusLabel(hero.routeSummary, font: bold13, color: .white, lineHeight: 18, lines: 1)
        summary.setContentHuggingPriority(.init(1), for: .horizontal)
        summary.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let statusLabel = campusLabel(CampusText.commuterState(hero), font: bold13, color: .white, lineHeight: 18,
                                      lines: stacked ? 0 : 1)
        statusLabel.setContentCompressionResistancePriority(.defaultHigh - 1, for: .horizontal)
        let status = UIStackView(arrangedSubviews: [CampusStatusDotView(filled: hero.running), statusLabel])
        status.axis = .horizontal
        status.alignment = .center
        status.spacing = 6
        status.setContentHuggingPriority(.required, for: .horizontal)
        let route = UIStackView(arrangedSubviews: [title, badge, summary])
        route.axis = .horizontal
        route.alignment = .center
        route.spacing = 8
        route.snp.makeConstraints { $0.height.greaterThanOrEqualTo(22) }
        if stacked {
            let top = UIStackView(arrangedSubviews: [route, status])
            top.axis = .vertical
            top.alignment = .leading
            top.spacing = 6
            return top
        }
        route.addArrangedSubview(status)
        return route
    }

    private static func makeBadge(_ routeName: String) -> UIView {
        let badge = UIView()
        badge.backgroundColor = .white
        badge.layer.cornerRadius = 11
        let badgeLabel = campusLabel(routeName, font: SettingsStyle.monospacedDigitFont(12, bold: true),
                                     color: SettingsStyle.Android.commuterHeroBadgeText, lineHeight: 22, lines: 1,
                                     alignment: .center)
        badge.addSubview(badgeLabel)
        badgeLabel.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(7)
        }
        badge.snp.makeConstraints {
            $0.height.greaterThanOrEqualTo(22)
            $0.width.greaterThanOrEqualTo(22)
        }
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)
        badgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        return badge
    }

    private static func makeBody(_ hero: CampusCommuterHero, stacked: Bool) -> UIView {
        let lines = stacked ? 2 : 1
        let arrival = hero.arriveTime != CampusLogic.placeholder
            ? String(format: String(localized: "campus.c.commuter_arrival"), hero.arriveTime, hero.arriveStop)
            : String(format: String(localized: "campus.c.commuter_arrival_unknown"), hero.arriveStop)
        let stops = UIStackView(arrangedSubviews: [
            campusLabel(hero.departStop, font: SettingsStyle.font(15, bold: true), color: .white, lineHeight: 20, lines: lines),
            campusLabel(arrival, font: SettingsStyle.monospacedDigitFont(13), color: SettingsStyle.Android.heroSecondary,
                        lineHeight: 18, lines: lines)
        ])
        stops.axis = .vertical
        stops.spacing = 2
        stops.setContentHuggingPriority(.defaultLow, for: .horizontal)
        stops.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let time = campusBigNumber(hero.departTime, crossedOut: hero.departed)
        if stacked {
            let head = UIStackView(arrangedSubviews: [time, UIView(), campusHeroChevron()])
            head.axis = .horizontal
            head.alignment = .center
            let body = UIStackView(arrangedSubviews: [head, stops])
            body.axis = .vertical
            body.spacing = 4
            return body
        }
        let body = UIStackView(arrangedSubviews: [time, stops, campusHeroChevron()])
        body.axis = .horizontal
        body.alignment = .center
        body.spacing = 16
        return body
    }
}
