//
//  CommuterBusHeroViews.swift
//  hyuabot
//
//  Android CommuterScreen.kt HeroCard / HeroDot / LocationOffNote.
//

import SnapKit
import UIKit

/// The brandDeep hero: the boarding stop near me (or the next / first one) with its time and the run status.
final class CommuterHeroView: UIView {
    private let label = UILabel()
    private let badge = UIView()
    private let badgeLabel = UILabel()
    private let summaryLabel = UILabel()
    private let dot = CommuterHeroDotView()
    private let phaseLabel = UILabel()
    private let routeRow = UIStackView()
    private let statusRow = UIStackView()
    private let top = UIStackView()
    private let timeLabel = UILabel()
    private let stopLabel = UILabel()
    private let departedLabel = UILabel()

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.hero"
        isAccessibilityElement = true
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        backgroundColor = SettingsStyle.Android.brandDeep
        build()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func build() {
        badge.backgroundColor = .white
        badge.layer.cornerRadius = 11
        badge.addSubview(badgeLabel)
        // The badge grows with the text; the label fills it top to bottom so a large font is never clipped.
        badgeLabel.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(7)
        }
        badgeLabel.textAlignment = .center
        badgeLabel.setContentHuggingPriority(.required, for: .horizontal)
        badgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        badge.snp.makeConstraints {
            $0.height.greaterThanOrEqualTo(22)
            $0.width.greaterThanOrEqualTo(22)
        }
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        summaryLabel.lineBreakMode = .byTruncatingTail
        summaryLabel.setContentHuggingPriority(.init(1), for: .horizontal)
        summaryLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // The summary gives way first, then the caption and the status, so the row never outgrows the card.
        phaseLabel.setContentCompressionResistancePriority(.defaultHigh - 1, for: .horizontal)
        [dot, phaseLabel].forEach(statusRow.addArrangedSubview)
        statusRow.axis = .horizontal
        statusRow.alignment = .center
        statusRow.spacing = 6
        statusRow.setContentHuggingPriority(.required, for: .horizontal)
        [label, badge, summaryLabel].forEach(routeRow.addArrangedSubview)
        routeRow.axis = .horizontal
        routeRow.alignment = .center
        routeRow.spacing = 8
        routeRow.snp.makeConstraints { $0.height.greaterThanOrEqualTo(22) }
        [routeRow, statusRow].forEach(top.addArrangedSubview)
        applyTopLayout(stacked: false)

        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        timeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        stopLabel.lineBreakMode = .byTruncatingTail
        stopLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let body = UIStackView(arrangedSubviews: [timeLabel, stopLabel])
        body.axis = .horizontal
        body.alignment = .center
        body.spacing = 16

        departedLabel.numberOfLines = 0
        let stack = UIStackView(arrangedSubviews: [top, body, departedLabel])
        stack.axis = .vertical
        stack.spacing = 16
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(20) }
    }

    func configure(_ hero: CommuterHero) {
        let labelText = Self.labelText(hero)
        let phaseText = Self.phaseText(hero.phase)
        let departed = hero.phase == .departed
        // A time after the run is muted so it does not read as upcoming; only "이미 출발" is struck through.
        let muted = departed || hero.phase == .finished
        let ink: UIColor = muted ? SettingsStyle.Android.heroSecondary : .white
        let time = hero.stop.time ?? "—"
        let bold13 = SettingsStyle.font(13, bold: true)
        label.attributedText = SettingsStyle.attributedText(
            labelText, font: bold13, color: SettingsStyle.Android.heroSecondary, lineHeight: 18,
            lineBreakMode: .byTruncatingTail
        )
        badgeLabel.attributedText = SettingsStyle.attributedText(
            hero.routeName, font: SettingsStyle.monospacedDigitFont(12, bold: true),
            color: SettingsStyle.Android.commuterHeroBadgeText, lineHeight: 22
        )
        summaryLabel.attributedText = SettingsStyle.attributedText(
            hero.routeSummary, font: bold13, color: .white, lineHeight: 18, lineBreakMode: .byTruncatingTail
        )
        let stacked = Self.fontScale(traitCollection) >= CampusLogic.twoColumnFontScale
        phaseLabel.attributedText = SettingsStyle.attributedText(
            phaseText, font: bold13, color: .white, lineHeight: 18,
            lineBreakMode: stacked ? .byWordWrapping : .byTruncatingTail
        )
        applyTopLayout(stacked: stacked)
        dot.running = hero.phase == .running
        let timeText = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
            time, font: SettingsStyle.monospacedDigitFont(40, bold: true), color: ink, lineHeight: 48
        ))
        let range = NSRange(location: 0, length: timeText.length)
        timeText.addAttribute(.kern, value: -0.5, range: range)
        if departed {
            timeText.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: range)
            timeText.addAttribute(.strikethroughColor, value: ink, range: range)
        }
        timeLabel.attributedText = timeText
        stopLabel.attributedText = SettingsStyle.attributedText(
            hero.stop.name, font: SettingsStyle.font(15, bold: true), color: ink, lineHeight: 20,
            lineBreakMode: .byTruncatingTail
        )
        let note = String(localized: "commuter.c.departed_note")
        departedLabel.isHidden = !departed
        departedLabel.attributedText = SettingsStyle.attributedText(note, font: bold13, color: .white, lineHeight: 18)

        let description = String(
            format: String(localized: "commuter.c.hero_a11y"),
            hero.routeName, hero.routeSummary, phaseText, labelText, hero.stop.name, time
        )
        accessibilityLabel = departed ? description + " " + note : description
    }

    /// At a font scale of 1.3 or more the status takes its own line below the route and wraps.
    private func applyTopLayout(stacked: Bool) {
        top.axis = stacked ? .vertical : .horizontal
        top.alignment = stacked ? .leading : .center
        top.spacing = stacked ? 6 : 8
        phaseLabel.numberOfLines = stacked ? 0 : 1
    }

    private static func fontScale(_ traits: UITraitCollection) -> CGFloat {
        UIFontMetrics(forTextStyle: .body).scaledValue(for: 100, compatibleWith: traits) / 100
    }

    private static func labelText(_ hero: CommuterHero) -> String {
        switch hero.kind {
        case .near: String(localized: "commuter.c.hero_near")
        case .next: String(localized: "commuter.c.hero_next")
        case .first:
            if hero.direction == .toCampus {
                String(localized: "commuter.c.hero_first")
            } else {
                String(localized: "commuter.c.hero_depart")
            }
        }
    }

    static func phaseText(_ phase: CommuterPhase) -> String {
        switch phase {
        case .beforeRun: String(localized: "commuter.c.status_before")
        case .finished: String(localized: "commuter.c.status_finished")
        case .off: String(localized: "commuter.c.status_off")
        case .departed: String(localized: "commuter.c.status_departed")
        case .running: String(localized: "commuter.c.status_running")
        }
    }
}

/// Running: an accent dot with a 3pt ring. Otherwise a hollow dot with a 1.5pt white-72% border. The dot is 8.
private final class CommuterHeroDotView: UIView {
    private let ring = UIView()
    private let core = UIView()

    var running = false {
        didSet { refresh() }
    }

    init() {
        super.init(frame: .zero)
        isAccessibilityElement = false
        addSubview(ring)
        addSubview(core)
        ring.layer.cornerRadius = 7
        core.layer.cornerRadius = 4
        ring.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(14) }
        core.snp.makeConstraints { $0.edges.equalToSuperview() }
        snp.makeConstraints { $0.size.equalTo(8) }
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func refresh() {
        ring.isHidden = !running
        ring.backgroundColor = SettingsStyle.Android.commuterHeroDotRing
        core.backgroundColor = running ? SettingsStyle.Android.accent : .clear
        core.layer.borderWidth = running ? 0 : 1.5
        core.layer.borderColor = SettingsStyle.Android.heroSecondary.cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        refresh()
    }
}

/// Shown on service days without location permission: an explanation and a link to the app's settings.
final class CommuterLocationNoteView: UIView {
    var onOpenSettings: (() -> Void)?

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.location_off"
        let icon = UIImageView(image: UIImage(
            systemName: "location.slash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        ))
        icon.tintColor = SettingsStyle.Color.secondaryText
        icon.contentMode = .center
        icon.snp.makeConstraints { $0.size.equalTo(18) }
        let text = UILabel()
        text.numberOfLines = 0
        text.adjustsFontForContentSizeCategory = true
        text.attributedText = SettingsStyle.attributedText(
            String(localized: "commuter.c.location_off"), font: SettingsStyle.font(13),
            color: SettingsStyle.Color.secondaryText, lineHeight: 18
        )
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "commuter.c.location_settings"),
            attributes: AttributeContainer([.font: SettingsStyle.font(13, bold: true)])
        )
        config.image = UIImage(
            systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .heavy)
        )
        config.imagePlacement = .trailing
        config.imagePadding = 2
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        button.configuration = config
        button.accessibilityIdentifier = "commuter.location_settings"
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.addAction(UIAction { [weak self] _ in self?.onOpenSettings?() }, for: .touchUpInside)
        let row = UIStackView(arrangedSubviews: [icon, text, button])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        addSubview(row)
        row.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.equalToSuperview()
            // The link's padding sits outside the text column, as Android offsets it by 8.
            $0.trailing.equalToSuperview().offset(8)
            $0.height.greaterThanOrEqualTo(44)
        }
        button.snp.makeConstraints { $0.height.equalTo(44) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
