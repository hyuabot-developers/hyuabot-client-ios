//
//  CommuterBusControlViews.swift
//  hyuabot
//
//  Hero, location note, route segments and notices of the commuter screen (Android CommuterScreen.kt).
//

import UIKit

enum CommuterPalette {
    /// Route segment palette (Android `HyuabotSegmentTone.Brand`): track, selected, ink on selected, inactive ink.
    static let segmentTrack = dynamic(light: 0xE3EBF4, dark: 0x1D2A3A)
    static let segmentSelected = dynamic(light: 0x0E4A84, dark: 0x7FB2E5)
    static let segmentOnSelected = dynamic(light: 0xFFFFFF, dark: 0x0B1A2A)
    static let segmentInactive = dynamic(light: 0x3F5368, dark: 0xB4C4D6)
    static let heroBadgeText = color(0x0E4A84)
    static let heroSecondary = UIColor(white: 1, alpha: 0.72)
    static let heroDotRing = color(0xF08100, alpha: 0x47 / 255)

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? color(dark) : color(light) }
    }

    private static func color(_ value: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    }
}

@MainActor
enum CommuterText {
    static func direction(_ direction: CommuterDirection) -> String {
        direction == .toCampus ? String(localized: "commuter.direction.to") : String(localized: "commuter.direction.from")
    }

    static func phase(_ phase: CommuterPhase) -> String {
        switch phase {
        case .beforeRun: String(localized: "commuter.status.before")
        case .finished: String(localized: "commuter.status.finished")
        case .off: String(localized: "commuter.status.off")
        case .running: String(localized: "commuter.status.running")
        }
    }

    static func heroLabel(_ hero: CommuterHero) -> String {
        switch hero.kind {
        case .near: String(localized: "commuter.near")
        case .next: String(localized: "commuter.hero.next")
        case .first:
            if hero.direction == .toCampus {
                String(localized: "commuter.hero.first")
            } else {
                String(localized: "commuter.hero.depart")
            }
        }
    }

    static func label(
        _ text: String, size: CGFloat, line: CGFloat, color: UIColor, bold: Bool = false, mono: Bool = false
    ) -> UILabel {
        let label = UILabel()
        label.attributedText = attributed(text, size: size, line: line, color: color, bold: bold, mono: mono)
        return label
    }

    static func attributed(
        _ text: String, size: CGFloat, line: CGFloat, color: UIColor, bold: Bool = false, mono: Bool = false,
        alignment: NSTextAlignment = .natural, lineBreakMode: NSLineBreakMode = .byTruncatingTail
    ) -> NSAttributedString {
        SettingsStyle.attributedText(
            text,
            font: mono ? SettingsStyle.monospacedDigitFont(size, bold: bold) : SettingsStyle.font(size, bold: bold),
            color: color, lineHeight: line, alignment: alignment, lineBreakMode: lineBreakMode
        )
    }
}

/// Hero card (Android `HeroCard`): label, route badge, summary and phase, then the departure time and stop name.
final class CommuterHeroView: UIView {
    private let card = UIView()
    private let kindLabel = UILabel()
    private let badge = UILabel()
    private let badgeBox = UIView()
    private let summaryLabel = UILabel()
    private let dot = UIView()
    private let dotRing = UIView()
    private let phaseLabel = UILabel()
    private let timeLabel = UILabel()
    private let stopLabel = UILabel()
    private let bottom = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "commuter.hero"
        card.backgroundColor = SettingsStyle.Color.brandDeep
        card.layer.cornerRadius = 20
        card.layer.cornerCurve = .continuous
        card.isAccessibilityElement = true
        card.accessibilityIdentifier = "commuter.hero.card"
        addSubview(card)
        card.translatesAutoresizingMaskIntoConstraints = false

        badgeBox.backgroundColor = .white
        badgeBox.layer.cornerRadius = 11
        badgeBox.addSubview(badge)
        badge.translatesAutoresizingMaskIntoConstraints = false
        summaryLabel.setContentHuggingPriority(.fittingSizeLevel, for: .horizontal)
        summaryLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        [kindLabel, badge, badgeBox, phaseLabel].forEach {
            $0.setContentHuggingPriority(.required, for: .horizontal)
            $0.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        dotRing.layer.cornerRadius = 7
        dot.layer.cornerRadius = 4
        dotRing.addSubview(dot)
        [dot, dotRing].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        let status = UIStackView(arrangedSubviews: [dotRing, phaseLabel])
        status.spacing = 3
        status.alignment = .center
        status.setContentCompressionResistancePriority(.required, for: .horizontal)
        let top = UIStackView(arrangedSubviews: [kindLabel, badgeBox, summaryLabel, status])
        top.spacing = 8
        top.alignment = .center

        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        timeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        stopLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        bottom.addArrangedSubview(timeLabel)
        bottom.addArrangedSubview(stopLabel)
        let column = UIStackView(arrangedSubviews: [top, bottom])
        column.axis = .vertical
        column.spacing = 16
        column.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(column)
        activateConstraints(column: column, top: top)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: CommuterHeroView, _) in
            view.updateAxis()
        }
        updateAxis()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func activateConstraints(column: UIView, top: UIView) {
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            card.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            card.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.topAnchor.constraint(equalTo: card.topAnchor, constant: 20),
            column.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            column.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            column.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
            top.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),
            badgeBox.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),
            badgeBox.widthAnchor.constraint(greaterThanOrEqualToConstant: 22),
            badge.topAnchor.constraint(equalTo: badgeBox.topAnchor),
            badge.bottomAnchor.constraint(equalTo: badgeBox.bottomAnchor),
            badge.leadingAnchor.constraint(equalTo: badgeBox.leadingAnchor, constant: 7),
            badge.trailingAnchor.constraint(equalTo: badgeBox.trailingAnchor, constant: -7),
            dotRing.widthAnchor.constraint(equalToConstant: 14),
            dotRing.heightAnchor.constraint(equalToConstant: 14),
            dot.widthAnchor.constraint(equalToConstant: 8),
            dot.heightAnchor.constraint(equalToConstant: 8),
            dot.centerXAnchor.constraint(equalTo: dotRing.centerXAnchor),
            dot.centerYAnchor.constraint(equalTo: dotRing.centerYAnchor)
        ])
    }

    func configure(_ hero: CommuterHero) {
        let label = CommuterText.heroLabel(hero)
        let phase = CommuterText.phase(hero.phase)
        let time = hero.stop.time ?? "—"
        kindLabel.attributedText = CommuterText.attributed(label, size: 13, line: 18, color: CommuterPalette.heroSecondary, bold: true)
        badge.attributedText = CommuterText.attributed(
            hero.routeName, size: 12, line: 16, color: CommuterPalette.heroBadgeText, bold: true, mono: true, alignment: .center
        )
        summaryLabel.attributedText = CommuterText.attributed(hero.routeSummary, size: 13, line: 18, color: .white, bold: true)
        phaseLabel.attributedText = CommuterText.attributed(phase, size: 13, line: 18, color: .white, bold: true)
        let running = hero.phase == .running
        dot.backgroundColor = running ? SettingsStyle.Color.accentStrong : .clear
        dot.layer.borderWidth = running ? 0 : 1.5
        dot.layer.borderColor = CommuterPalette.heroSecondary.cgColor
        dotRing.backgroundColor = running ? CommuterPalette.heroDotRing : .clear
        let timeText = NSMutableAttributedString(attributedString: CommuterText.attributed(
            time, size: 40, line: 48, color: .white, bold: true, mono: true
        ))
        timeText.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: timeText.length))
        timeLabel.attributedText = timeText
        stopLabel.attributedText = CommuterText.attributed(hero.stop.name, size: 15, line: 20, color: .white, bold: true)
        card.accessibilityLabel = String(
            localized: "commuter.hero.accessibility.\(hero.routeName).\(hero.routeSummary).\(phase).\(label).\(hero.stop.name).\(time)"
        )
    }

    private func updateAxis() {
        // Large text (about Android's 1.3 font scale) stacks the time above the stop name.
        let stacked = traitCollection.preferredContentSizeCategory >= .extraExtraLarge
        bottom.axis = stacked ? .vertical : .horizontal
        bottom.alignment = stacked ? .leading : .center
        bottom.spacing = stacked ? 4 : 16
        stopLabel.numberOfLines = stacked ? 2 : 1
    }
}

/// "Allow location" note shown on running days when location isn't granted (Android `LocationOffNote`).
final class CommuterLocationNoteView: UIView {
    var onOpenSettings: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "commuter.location_off"
        let icon = UIImageView(image: UIImage(
            systemName: "location.slash",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Color.secondaryText
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let text = CommuterText.label(
            String(localized: "commuter.location_off"), size: 13, line: 18, color: SettingsStyle.Color.secondaryText
        )
        text.numberOfLines = 0
        text.setContentHuggingPriority(.defaultLow, for: .horizontal)
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(CommuterText.attributed(
            String(localized: "commuter.location_settings"), size: 13, line: 18, color: SettingsStyle.Color.link, bold: true
        ))
        config.image = UIImage(
            systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
        )
        config.imagePlacement = .trailing
        config.imagePadding = 2
        config.baseForegroundColor = SettingsStyle.Color.link
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        let button = UIButton(configuration: config)
        button.accessibilityIdentifier = "commuter.location_settings"
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.addAction(UIAction { [weak self] _ in self?.onOpenSettings?() }, for: .touchUpInside)
        let row = UIStackView(arrangedSubviews: [icon, text, button])
        row.spacing = 8
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// One pill-shaped segmented row with every route (Android `RouteSegments`).
final class CommuterRouteSegmentView: UIView {
    var onSelect: ((String) -> Void)?
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "commuter.routes"
        let track = UIView()
        track.backgroundColor = CommuterPalette.segmentTrack
        track.layer.cornerRadius = 21
        track.translatesAutoresizingMaskIntoConstraints = false
        addSubview(track)
        stack.distribution = .fillEqually
        stack.spacing = -1
        stack.translatesAutoresizingMaskIntoConstraints = false
        track.addSubview(stack)
        NSLayoutConstraint.activate([
            track.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            track.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            track.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            track.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            track.heightAnchor.constraint(greaterThanOrEqualToConstant: 42),
            stack.topAnchor.constraint(equalTo: track.topAnchor),
            stack.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: track.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: track.bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// An empty list draws three blank, disabled cells at half opacity (loading).
    func configure(items: [CommuterRouteItem]) {
        stack.arrangedSubviews.forEach {
            stack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        let enabled = !items.isEmpty
        alpha = enabled ? 1 : 0.5
        isUserInteractionEnabled = enabled
        if !enabled {
            (0 ..< 3).forEach { _ in stack.addArrangedSubview(UIView()) }
            return
        }
        items.forEach { stack.addArrangedSubview(makeCell($0)) }
    }

    private func makeCell(_ item: CommuterRouteItem) -> UIControl {
        let cell = UIControl()
        cell.layer.cornerRadius = 21
        cell.backgroundColor = item.isSelected ? CommuterPalette.segmentSelected : .clear
        let direction = CommuterText.direction(item.direction)
        let label = CommuterText.label(
            String(localized: "commuter.segment.label.\(item.name).\(direction)"), size: 14, line: 20,
            color: item.isSelected ? CommuterPalette.segmentOnSelected : CommuterPalette.segmentInactive,
            bold: true, mono: true
        )
        label.textAlignment = .center
        label.numberOfLines = 2
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(label)
        NSLayoutConstraint.activate([
            cell.heightAnchor.constraint(greaterThanOrEqualToConstant: 42),
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
            label.topAnchor.constraint(greaterThanOrEqualTo: cell.topAnchor, constant: 4),
            label.bottomAnchor.constraint(lessThanOrEqualTo: cell.bottomAnchor, constant: -4),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = String(localized: "commuter.segment.accessibility.\(item.name).\(direction).\(item.summary)")
        cell.accessibilityIdentifier = "commuter.route.\(item.name)"
        cell.accessibilityTraits = item.isSelected ? [.button, .selected] : [.button]
        let name = item.name
        cell.addAction(UIAction { [weak self] _ in self?.onSelect?(name) }, for: .touchUpInside)
        return cell
    }
}

/// iOS-only notice box: off-day reason and next service day, or the partial-timetable note.
final class CommuterNoticeView: UIView {
    private var box: UIView?
    private let icon = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    init(topInset: CGFloat = 16) {
        super.init(frame: .zero)
        let box = UIView()
        box.layer.cornerRadius = 12
        box.translatesAutoresizingMaskIntoConstraints = false
        addSubview(box)
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.numberOfLines = 0
        subtitleLabel.numberOfLines = 0
        let text = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        text.axis = .vertical
        text.spacing = 2
        let row = UIStackView(arrangedSubviews: [icon, text])
        row.spacing = 8
        row.alignment = .top
        row.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(row)
        NSLayoutConstraint.activate([
            box.topAnchor.constraint(equalTo: topAnchor, constant: topInset),
            box.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            box.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            box.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            row.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 18)
        ])
        self.box = box
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configureOff(_ notice: CommuterOffNotice) {
        accessibilityIdentifier = "commuter.notice.off"
        box?.backgroundColor = SettingsStyle.Color.card
        icon.image = UIImage(systemName: "calendar")
        icon.tintColor = SettingsStyle.Color.secondaryText
        let title = switch notice.reason {
        case .halt: String(localized: "commuter.off.halt")
        case .vacationSession: String(localized: "commuter.off.vacation_session")
        case .vacation: String(localized: "commuter.off.vacation")
        case .weekend: String(localized: "commuter.off.weekend")
        }
        titleLabel.attributedText = CommuterText.attributed(
            title, size: 14, line: 20, color: SettingsStyle.Color.text, bold: true, lineBreakMode: .byWordWrapping
        )
        let subtitle = notice.nextRunDay.map { day in
            let text = CommuterBusLogic.dayText(day)
            return notice.reason == .halt || notice.reason == .weekend
                ? String(localized: "commuter.off.next_run.\(text)") : String(localized: "commuter.off.resume.\(text)")
        }
        subtitleLabel.attributedText = subtitle.map {
            CommuterText.attributed($0, size: 13, line: 18, color: SettingsStyle.Color.secondaryText, lineBreakMode: .byWordWrapping)
        }
        subtitleLabel.isHidden = subtitle == nil
    }

    func configurePartial() {
        accessibilityIdentifier = "commuter.notice.partial"
        box?.backgroundColor = SettingsStyle.Color.levelMidFill
        icon.image = UIImage(systemName: "exclamationmark.circle")
        icon.tintColor = SettingsStyle.Color.levelMidText
        titleLabel.attributedText = CommuterText.attributed(
            String(localized: "commuter.partial_notice"), size: 13, line: 18, color: SettingsStyle.Color.levelMidText,
            lineBreakMode: .byWordWrapping
        )
        subtitleLabel.isHidden = true
    }
}
