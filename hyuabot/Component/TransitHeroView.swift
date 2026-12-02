//
//  TransitHeroView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// A small pill on a transit summary card: the bus route or the subway line, or the last-train mark.
struct TransitHeroPill: Equatable {
    let text: String
    let background: UIColor
    let ink: UIColor
    let horizontalPadding: CGFloat
    var height: CGFloat = 22
}

/// One half of a transit summary card (Android BusHero HeroCell and SubwayHero HeroHalf).
struct TransitHeroCell: Equatable {
    enum Value: Equatable {
        /// "5" and "분" on one baseline: 40/48 and 20/24.
        case minutes(String, unit: String)
        /// A word in place of the number ("곧 도착", "운행 종료") at the given size, line height 48.
        case word(String, size: CGFloat)
    }

    let label: String
    let labelColor: UIColor
    let value: Value
    let valueColor: UIColor
    /// The bus route badge before the detail.
    var badge: TransitHeroPill?
    /// "7전 · 38석" or "인천행", 15/20 bold.
    var detail: String?
    var detailColor: UIColor = .white
    /// The last-train mark after the detail.
    var trailingPill: TransitHeroPill?
    /// The position line under the detail, 13/18.
    var subtitle: String?
    var subtitleColor: UIColor = .white
}

struct TransitHeroModel: Equatable {
    struct Header: Equatable {
        let pill: TransitHeroPill
        let title: String
        let color: UIColor
    }

    let background: UIColor
    let divider: UIColor
    var header: Header?
    let cells: [TransitHeroCell]
    let accessibilityLabel: String
}

/// The coloured summary card above the bus and subway direction cards: r20, padding 20, the cells side by side
/// with a 1pt divider (stacked at large text sizes). VoiceOver reads it as one summary.
final class TransitHeroView: UIView {
    enum State: Equatable {
        case hidden
        case loading(height: CGFloat)
        case content(TransitHeroModel)
    }

    private let card = UIView()
    private let contentStack = UIStackView()
    private var loadingHeight: Constraint?
    private(set) var state: State = .hidden

    init(identifier: String) {
        super.init(frame: .zero)
        accessibilityIdentifier = identifier
        card.accessibilityIdentifier = "\(identifier).card"
        card.layer.cornerRadius = 20
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        addSubview(card)
        card.snp.makeConstraints {
            $0.edges.equalToSuperview()
            loadingHeight = $0.height.equalTo(0).constraint
        }
        loadingHeight?.deactivate()
        contentStack.axis = .vertical
        contentStack.spacing = 16
        card.addSubview(contentStack)
        contentStack.snp.makeConstraints { $0.edges.equalToSuperview().inset(20) }
        let traits: [UITrait] = [UITraitPreferredContentSizeCategory.self]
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
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        card.layer.removeAnimation(forKey: "transit.hero.skeleton")
        switch state {
        case .hidden:
            isHidden = true
            loadingHeight?.deactivate()
            card.isAccessibilityElement = false
            card.accessibilityLabel = nil
        case let .loading(height):
            isHidden = false
            card.backgroundColor = SettingsStyle.Color.separator
            loadingHeight?.update(offset: height)
            loadingHeight?.activate()
            card.isAccessibilityElement = false
            card.accessibilityLabel = nil
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 1
            pulse.toValue = 0.45
            pulse.duration = 0.8
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            card.layer.add(pulse, forKey: "transit.hero.skeleton")
        case let .content(model):
            isHidden = model.cells.isEmpty
            loadingHeight?.deactivate()
            card.backgroundColor = model.background
            card.isAccessibilityElement = true
            card.accessibilityLabel = model.accessibilityLabel
            if let header = model.header { contentStack.addArrangedSubview(headerRow(header)) }
            contentStack.addArrangedSubview(cellsView(model))
        }
    }

    private func headerRow(_ header: TransitHeroModel.Header) -> UIView {
        let title = UILabel()
        title.attributedText = SettingsStyle.attributedText(
            header.title, font: SettingsStyle.font(13, bold: true), color: header.color, lineHeight: 18,
            lineBreakMode: .byTruncatingTail
        )
        title.numberOfLines = 1
        let row = UIStackView(arrangedSubviews: [TransitHeroPillView(header.pill), title, UIView()])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        return row
    }

    private func cellsView(_ model: TransitHeroModel) -> UIView {
        let stacked = SettingsStyle.isLargeText(traitCollection.preferredContentSizeCategory) && model.cells.count > 1
        let stack = UIStackView()
        stack.axis = stacked ? .vertical : .horizontal
        stack.alignment = .fill
        stack.spacing = stacked ? 16 : 0
        var first: UIView?
        for (index, cell) in model.cells.enumerated() {
            if index > 0 {
                let line = UIView()
                line.backgroundColor = model.divider
                line.snp.makeConstraints { stacked ? $0.height.equalTo(1) : $0.width.equalTo(1) }
                stack.addArrangedSubview(line)
            }
            let view = TransitHeroCellView(cell, multilineLabel: SettingsStyle.isLargeText(traitCollection.preferredContentSizeCategory))
            // Side by side, each half keeps 16pt from the divider.
            let leading: CGFloat = !stacked && index > 0 ? 16 : 0
            let trailing: CGFloat = !stacked && index < model.cells.count - 1 ? 16 : 0
            let wrapper = UIView()
            wrapper.addSubview(view)
            view.snp.makeConstraints {
                $0.top.bottom.equalToSuperview()
                $0.leading.equalToSuperview().inset(leading)
                $0.trailing.equalToSuperview().inset(trailing)
            }
            stack.addArrangedSubview(wrapper)
            if let first, !stacked { view.snp.makeConstraints { $0.width.equalTo(first) } }
            first = first ?? view
        }
        return stack
    }
}

private final class TransitHeroCellView: UIView {
    init(_ cell: TransitHeroCell, multilineLabel: Bool) {
        super.init(frame: .zero)
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            cell.label, font: SettingsStyle.font(13, bold: true), color: cell.labelColor, lineHeight: 18,
            lineBreakMode: .byTruncatingTail
        )
        label.numberOfLines = multilineLabel ? 2 : 1
        let stack = UIStackView(arrangedSubviews: [label, Self.valueLabel(cell)])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 4
        if let row = Self.detailRow(cell) { stack.addArrangedSubview(row) }
        if let subtitle = cell.subtitle {
            let line = UILabel()
            line.attributedText = SettingsStyle.attributedText(
                subtitle, font: SettingsStyle.font(13), color: cell.subtitleColor, lineHeight: 18,
                lineBreakMode: .byTruncatingTail
            )
            line.numberOfLines = 1
            stack.addArrangedSubview(line)
        }
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.leading.trailing.top.equalToSuperview()
            $0.bottom.lessThanOrEqualToSuperview()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static func valueLabel(_ cell: TransitHeroCell) -> UILabel {
        let value = UILabel()
        let text: NSMutableAttributedString
        let size: CGFloat
        switch cell.value {
        case let .minutes(number, unit):
            size = 40
            text = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
                number, font: SettingsStyle.monospacedDigitFont(40, bold: true), color: cell.valueColor, lineHeight: 48
            ))
            text.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: text.length))
            // A 2pt gap, then the unit on the same baseline.
            text.append(NSAttributedString(string: " ", attributes: [.font: UIFont.systemFont(ofSize: 2)]))
            text.append(NSAttributedString(string: unit, attributes: [
                .font: SettingsStyle.font(20, bold: true),
                .foregroundColor: cell.valueColor
            ]))
        case let .word(word, wordSize):
            size = wordSize
            text = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
                word, font: SettingsStyle.font(wordSize, bold: true), color: cell.valueColor, lineHeight: 48
            ))
            text.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: text.length))
        }
        value.attributedText = text
        value.numberOfLines = 1
        value.adjustsFontSizeToFitWidth = true
        value.minimumScaleFactor = 12 / size
        value.snp.makeConstraints { $0.height.greaterThanOrEqualTo(48) }
        return value
    }

    private static func detailRow(_ cell: TransitHeroCell) -> UIView? {
        var views: [UIView] = []
        if let badge = cell.badge { views.append(TransitHeroPillView(badge)) }
        if let detail = cell.detail, !detail.isEmpty {
            let label = UILabel()
            label.attributedText = SettingsStyle.attributedText(
                detail, font: SettingsStyle.monospacedDigitFont(15, bold: true), color: cell.detailColor, lineHeight: 20,
                lineBreakMode: .byTruncatingTail
            )
            label.numberOfLines = 1
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            views.append(label)
        }
        if let pill = cell.trailingPill { views.append(TransitHeroPillView(pill)) }
        guard !views.isEmpty else { return nil }
        views.append(UIView())
        let row = UIStackView(arrangedSubviews: views)
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        return row
    }
}

/// A fully rounded pill: 12pt bold text, at least as wide as it is tall.
final class TransitHeroPillView: UIView {
    let text: String

    init(_ pill: TransitHeroPill) {
        text = pill.text
        super.init(frame: .zero)
        isAccessibilityElement = false
        backgroundColor = pill.background
        layer.cornerRadius = pill.height / 2
        layer.cornerCurve = .continuous
        let label = UILabel()
        label.text = pill.text
        label.font = SettingsStyle.monospacedDigitFont(12, bold: true)
        label.textColor = pill.ink
        label.textAlignment = .center
        label.numberOfLines = 1
        addSubview(label)
        label.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(pill.horizontalPadding)
            $0.centerY.equalToSuperview()
        }
        snp.makeConstraints {
            $0.height.greaterThanOrEqualTo(pill.height)
            $0.height.greaterThanOrEqualTo(label).offset(4)
            $0.width.greaterThanOrEqualTo(pill.height)
        }
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
