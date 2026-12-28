//
//  ShuttleHeroView.swift
//  hyuabot
//
//  Android ShuttleHero.kt: the next departure of each running direction (at most 3) on a brandDeep card,
//  or the single next shuttle in departure-order mode, plus its loading skeleton.
//

import SnapKit
import UIKit

/// One hero cell: a label, the departure, and its route flag.
struct ShuttleHeroCell: Equatable {
    /// "한대앞" / "캠퍼스 방면" / "다음 셔틀".
    let label: String
    /// Direction for VoiceOver ("한대앞 방면"); empty in departure-order mode.
    let direction: String
    let route: String
    let departure: Date
}

enum ShuttleHeroState: Equatable {
    case hidden
    case loading
    case cells([ShuttleHeroCell])
}

enum ShuttleHeroLogic {
    static let maxCells = 3

    /// Android `ShuttleDisplayLogic.kt:270-272`: the first row of every direction that still runs, in card order, at most 3.
    /// Returns the direction index with its row. Rows are already limited to upcoming departures.
    static func selectCells<Row>(directions: [[Row]], limit: Int = maxCells) -> [(direction: Int, row: Row)] {
        Array(
            directions.enumerated()
                .compactMap { index, rows in rows.first.map { (direction: index, row: $0) } }
                .prefix(limit)
        )
    }

    /// One cell reads "%s 방면" (iOS's section title), several just the direction name, order mode "다음 셔틀".
    static func label(cellCount: Int, title: String, shortTitle: String) -> String {
        cellCount == 1 ? title : shortTitle
    }

    /// The route flag: "직행", or "직행 · 임시" for a temporary trip.
    static func routeText(_ route: String?, isTemporary: Bool) -> String {
        [route, isTemporary ? String(localized: "shuttle.c.flag_temporary") : nil]
            .compactMap(\.self).joined(separator: " · ")
    }

    /// "곧 출발" only when less than a minute is left, like the departure rows.
    static func remainingText(minutes: Int) -> String {
        minutes == 0
            ? String(localized: "shuttle.c.soon")
            : String(format: String(localized: "shuttle.c.after_minutes"), minutes)
    }

    static func accessibilityLabel(cells: [ShuttleHeroCell], now: Date) -> String {
        let sentences = cells.map { cell in
            String(
                format: String(localized: "shuttle.c.item_a11y"),
                cell.direction,
                cell.route,
                ShuttleDisplayLogic.clockText(cell.departure),
                remainingText(minutes: ShuttleDisplayLogic.minutesUntil(cell.departure, now: now))
            ).trimmingCharacters(in: .whitespaces)
        }
        return String(format: String(localized: "shuttle.c.hero_a11y"), sentences.joined(separator: ". "))
    }
}

final class ShuttleHeroView: UIView {
    /// Android hero text palette (ShuttleStyle.kt:111-118): white, secondary white 82% (78% dark), divider 32% (24% dark).
    private static let secondaryInk = UIColor { traits in
        UIColor.white.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.78 : 0.82)
    }

    private static let dividerColor = UIColor { traits in
        UIColor.white.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.24 : 0.32)
    }

    private let stack = UIStackView()
    private var cells: [ShuttleHeroCell] = []
    private var showsDepartureTime = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Android.brandDeep
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        accessibilityIdentifier = "shuttle.hero"
        addSubview(stack)
        // 999 so a hidden hero collapses inside its stack view without a constraint conflict.
        stack.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview().inset(20)
            make.bottom.equalToSuperview().inset(20).priority(999)
        }
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.rebuild()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Re-rendered on every refresh so the minutes follow the clock even when the rows are unchanged.
    func configure(cells: [ShuttleHeroCell], showsDepartureTime: Bool) {
        self.cells = cells
        self.showsDepartureTime = showsDepartureTime
        rebuild()
    }

    private var isLargeFont: Bool {
        traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let now = ShuttleDisplayLogic.now
        let vertical = isLargeFont
        stack.axis = vertical ? .vertical : .horizontal
        stack.alignment = .fill
        stack.distribution = .fill
        stack.spacing = 12
        var columns: [UIView] = []
        for (index, cell) in cells.enumerated() {
            if index > 0 {
                let divider = UIView()
                divider.backgroundColor = Self.dividerColor
                stack.addArrangedSubview(divider)
                divider.snp.makeConstraints { vertical ? $0.height.equalTo(1) : $0.width.equalTo(1) }
            }
            let column = makeCell(cell, now: now, large: vertical)
            stack.addArrangedSubview(column)
            columns.append(column)
        }
        if !vertical, let first = columns.first {
            columns.dropFirst().forEach { $0.snp.makeConstraints { $0.width.equalTo(first) } }
        }
        accessibilityLabel = ShuttleHeroLogic.accessibilityLabel(cells: cells, now: now)
    }

    private func makeCell(_ cell: ShuttleHeroCell, now: Date, large: Bool) -> UIView {
        let label = UILabel()
        label.numberOfLines = large ? 2 : 1
        label.adjustsFontForContentSizeCategory = true
        label.attributedText = SettingsStyle.attributedText(
            cell.label, font: SettingsStyle.font(13, bold: true), color: Self.secondaryInk, lineHeight: 18,
            lineBreakMode: .byTruncatingTail
        )

        let value = UILabel()
        value.numberOfLines = 1
        value.adjustsFontSizeToFitWidth = true
        // "곧 출발" may shrink down to 12pt in a narrow cell (ShuttleFitText).
        value.minimumScaleFactor = 12.0 / 32.0
        value.baselineAdjustment = .alignCenters
        let minutes = ShuttleDisplayLogic.minutesUntil(cell.departure, now: now)
        if showsDepartureTime {
            value.attributedText = Self.bigText(ShuttleDisplayLogic.clockText(cell.departure))
        } else if minutes == 0 {
            value.attributedText = Self.bigText(String(localized: "shuttle.c.soon"))
        } else {
            value.attributedText = Self.minutesText(minutes)
        }
        value.snp.makeConstraints { $0.height.greaterThanOrEqualTo(40).priority(999) }

        // Truncates within its column so a long route ("Direct (Shuttlecock)") never runs into the next one.
        let flag = ShuttleFlagView(
            text: cell.route, fill: UIColor.white.withAlphaComponent(0.2), ink: .white, truncates: true
        )
        let flagRow = UIStackView(arrangedSubviews: [flag, UIView()])
        flagRow.axis = .horizontal
        flagRow.isHidden = cell.route.isEmpty

        let column = UIStackView(arrangedSubviews: [label, value, flagRow])
        column.axis = .vertical
        column.alignment = .fill
        column.setCustomSpacing(6, after: label)
        // Android places the flag 8 − 4 below the value.
        column.setCustomSpacing(4, after: value)
        let wrapper = UIView()
        wrapper.addSubview(column)
        column.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview()
            make.bottom.lessThanOrEqualToSuperview()
            make.centerY.equalToSuperview()
        }
        return wrapper
    }

    /// 32/40 bold tnum, −0.5 tracking.
    private static func bigText(_ text: String) -> NSAttributedString {
        let value = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
            text, font: SettingsStyle.monospacedDigitFont(32, bold: true), color: .white, lineHeight: 40,
            lineBreakMode: .byClipping
        ))
        value.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: value.length))
        return value
    }

    /// Minutes at 32 bold tnum, a 2 gap, then "분" at 17 bold on the same baseline.
    private static func minutesText(_ minutes: Int) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: bigText("\(minutes)"))
        let length = text.length
        text.addAttribute(.kern, value: 2, range: NSRange(location: length - 1, length: 1))
        var unit = text.attributes(at: 0, effectiveRange: nil)
        unit[.font] = SettingsStyle.font(17, bold: true)
        unit[.kern] = 0
        text.append(NSAttributedString(string: String(localized: "shuttle.c.minutes_unit"), attributes: unit))
        return text
    }
}

/// Android ShuttleHeroSkeleton: 196 high, radius 20, outlineVariant, pulsing over 1.6 s.
final class ShuttleHeroSkeletonView: UIView {
    static let height: CGFloat = 196

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Android.outlineVariant
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        isAccessibilityElement = false
        accessibilityIdentifier = "shuttle.hero.skeleton"
        snp.makeConstraints { $0.height.equalTo(Self.height).priority(999) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updatePulse()
    }

    override var isHidden: Bool {
        didSet { updatePulse() }
    }

    private func updatePulse() {
        layer.removeAnimation(forKey: "pulse")
        guard window != nil, !isHidden, !UIAccessibility.isReduceMotionEnabled else { return }
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 0.45
        animation.toValue = 1.0
        animation.duration = 0.8
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(animation, forKey: "pulse")
    }
}
