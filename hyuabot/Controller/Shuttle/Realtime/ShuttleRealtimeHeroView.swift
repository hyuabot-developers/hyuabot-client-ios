//
//  ShuttleRealtimeHeroView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// The next departure of one direction (or of the stop, in departure-order mode) on the summary card.
struct ShuttleHeroCell: Equatable {
    /// The bare direction name ("한대앞"), or nil for the single departure-order cell.
    let direction: String?
    let chip: ShuttleDisplayLogic.RouteChip
    let departure: Date
}

/// What one hero cell shows (Android ShuttleHeroCellView).
struct ShuttleHeroItem: Equatable {
    let label: String
    /// Minutes left ("5"), "곧 출발", or the departure clock in time mode.
    let value: String
    /// "분" after the minutes; nil for "곧 출발" and the clock.
    let unit: String?
    let chip: String
    let accessibilityText: String
}

/// The summary card logic (Android ShuttleDisplayLogic.build hero and ShuttleHero.kt).
enum ShuttleHeroLogic {
    static let maxCells = 3

    /// Never on the favorites tab or on a halt day; a placeholder while loading; hidden when no direction is
    /// running (Android hides it for halt and late stops).
    static func state(
        isFavorites: Bool,
        isHalted: Bool,
        isLoading: Bool,
        items: @autoclosure () -> [ShuttleHeroItem]
    ) -> ShuttleRealtimeHeroView.State {
        guard !isFavorites, !isHalted else { return .hidden }
        guard !isLoading else { return .loading }
        let items = items()
        return items.isEmpty ? .hidden : .items(items)
    }

    /// The next departure of each running direction, in card order, at most three.
    static func directionCells(_ candidates: [ShuttleHeroCell?]) -> [ShuttleHeroCell] {
        Array(candidates.compactMap { $0 }.prefix(maxCells))
    }

    static func items(_ cells: [ShuttleHeroCell], now: Date, showsRemainingTime: Bool) -> [ShuttleHeroItem] {
        cells.map { cell in
            let times = ShuttleDisplayLogic.rowTimes(departure: cell.departure, now: now, showsRemainingTime: true)
            let label = if let direction = cell.direction {
                cells.count == 1 ? String(format: String(localized: "shuttle.hero.direction.%@"), direction) : direction
            } else {
                String(localized: "shuttle.hero.next")
            }
            let value: String
            let unit: String?
            if !showsRemainingTime {
                value = times.clock
                unit = nil
            } else if times.isSoon {
                value = String(localized: "shuttle.row.soon")
                unit = nil
            } else {
                value = String(ShuttleDisplayLogic.minutesUntil(cell.departure, now: now))
                unit = String(localized: "shuttle.hero.minutes.unit")
            }
            let spoken = String(
                format: String(localized: "shuttle.hero.item.a11y.%@.%@.%@.%@"),
                cell.direction ?? "",
                cell.chip.label.text,
                times.clock,
                times.afterText
            ).trimmingCharacters(in: .whitespaces)
            return ShuttleHeroItem(label: label, value: value, unit: unit, chip: cell.chip.label.text, accessibilityText: spoken)
        }
    }

    /// "다음 셔틀. 한대앞 직행 08:30 출발, 5분 후. …" (Android shuttle_c_hero_a11y).
    static func accessibilityLabel(_ items: [ShuttleHeroItem]) -> String {
        String(format: String(localized: "shuttle.hero.a11y.%@"), items.map(\.accessibilityText).joined(separator: ". "))
    }
}

/// The next-departure summary card above the direction cards: brandDeep, r20, up to three cells side by side,
/// stacked at large text sizes. VoiceOver reads it as one summary line.
final class ShuttleRealtimeHeroView: UIView {
    enum State: Equatable {
        case hidden
        case loading
        case items([ShuttleHeroItem])
    }

    static let skeletonHeight: CGFloat = 196

    private let card = UIView()
    private let cellStack = UIStackView()
    private var skeletonHeight: Constraint?
    private(set) var state: State = .hidden
    /// Called after every render; the table header is frame based and must be measured again.
    var onRender: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "shuttle.hero"
        card.layer.cornerRadius = 20
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        addSubview(card)
        card.snp.makeConstraints {
            // The direction cards sit 16pt from the edges on iOS, so the card lines up with them.
            $0.leading.trailing.equalToSuperview().inset(16)
            $0.top.equalToSuperview().inset(4)
            $0.bottom.equalToSuperview().inset(12)
            skeletonHeight = $0.height.equalTo(Self.skeletonHeight).constraint
        }
        cellStack.spacing = 12
        card.addSubview(cellStack)
        cellStack.snp.makeConstraints {
            $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 18, left: 20, bottom: 18, right: 20))
        }
        card.isAccessibilityElement = true
        card.accessibilityIdentifier = "shuttle.hero.card"
        let traits: [UITrait] = [UITraitPreferredContentSizeCategory.self, UITraitUserInterfaceStyle.self]
        registerForTraitChanges(traits) { (view: Self, _: UITraitCollection) in view.render() }
        render()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ state: State) {
        guard state != self.state else { return }
        self.state = state
        render()
    }

    private func render() {
        cellStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        card.layer.removeAnimation(forKey: "shuttle.hero.skeleton")
        switch state {
        case .hidden:
            isHidden = true
            skeletonHeight?.deactivate()
            card.accessibilityLabel = nil
        case .loading:
            isHidden = false
            card.backgroundColor = SettingsStyle.Color.separator
            skeletonHeight?.activate()
            card.isAccessibilityElement = false
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 1
            pulse.toValue = 0.45
            pulse.duration = 0.8
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            card.layer.add(pulse, forKey: "shuttle.hero.skeleton")
        case let .items(items):
            isHidden = items.isEmpty
            skeletonHeight?.deactivate()
            card.backgroundColor = SettingsStyle.Color.brandDeep
            card.isAccessibilityElement = true
            card.accessibilityLabel = ShuttleHeroLogic.accessibilityLabel(items)
            renderCells(items)
        }
        onRender?()
    }

    private func renderCells(_ items: [ShuttleHeroItem]) {
        let stacked = SettingsStyle.isLargeText(traitCollection.preferredContentSizeCategory)
        cellStack.axis = stacked ? .vertical : .horizontal
        cellStack.alignment = .fill
        cellStack.distribution = .fill
        let dark = traitCollection.userInterfaceStyle == .dark
        let divider = UIColor.white.withAlphaComponent(dark ? 0.24 : 0.32)
        let sub = UIColor.white.withAlphaComponent(dark ? 0.78 : 0.82)
        var first: UIView?
        for (index, item) in items.enumerated() {
            if index > 0 {
                let line = UIView()
                line.backgroundColor = divider
                line.snp.makeConstraints { stacked ? $0.height.equalTo(1) : $0.width.equalTo(1) }
                cellStack.addArrangedSubview(line)
            }
            let cell = ShuttleHeroCellView(item: item, labelColor: sub, multilineLabel: stacked)
            cellStack.addArrangedSubview(cell)
            if let first, !stacked {
                cell.snp.makeConstraints { $0.width.equalTo(first) }
            }
            first = first ?? cell
        }
    }
}

/// One hero cell: the direction on top, the big value in the middle and the route chip under it.
private final class ShuttleHeroCellView: UIView {
    init(item: ShuttleHeroItem, labelColor: UIColor, multilineLabel: Bool) {
        super.init(frame: .zero)
        isAccessibilityElement = false
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            item.label,
            font: SettingsStyle.font(13, bold: true),
            color: labelColor,
            lineHeight: 17,
            lineBreakMode: .byTruncatingTail
        )
        label.numberOfLines = multilineLabel ? 2 : 1
        let value = valueView(item)
        let chip = ShuttleRowFlagView(
            text: item.chip,
            symbolName: nil,
            fill: UIColor.white.withAlphaComponent(0.2),
            textColor: .white
        )
        let chipRow = UIStackView(arrangedSubviews: [chip, UIView()])
        chipRow.axis = .horizontal
        let stack = UIStackView(arrangedSubviews: [label, value, chipRow])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 6
        // The chip hangs 4pt closer under the value (Android chipGap 8 - chipLift 4).
        stack.setCustomSpacing(4, after: value)
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview()
            $0.centerY.equalToSuperview()
            $0.top.greaterThanOrEqualToSuperview()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func valueView(_ item: ShuttleHeroItem) -> UIView {
        let value = UILabel()
        let text = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
            item.value,
            font: SettingsStyle.monospacedDigitFont(32, bold: true),
            color: .white,
            lineHeight: 40
        ))
        text.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: text.length))
        if let unit = item.unit {
            // A 2pt gap, then the unit on the same baseline.
            text.append(NSAttributedString(string: " ", attributes: [.font: UIFont.systemFont(ofSize: 2)]))
            text.append(NSAttributedString(string: unit, attributes: [
                .font: SettingsStyle.font(17, bold: true),
                .foregroundColor: UIColor.white
            ]))
        }
        value.attributedText = text
        value.numberOfLines = 1
        // "곧 출발" in a narrow cell shrinks down to about 12pt instead of being cut off.
        value.adjustsFontSizeToFitWidth = true
        value.minimumScaleFactor = 12.0 / 32.0
        value.snp.makeConstraints { $0.height.greaterThanOrEqualTo(40) }
        return value
    }
}
