//
//  HYUCapsuleSegmentView.swift
//  hyuabot
//
//  The Android filled-capsule segment control (BusCommon.kt BusSegmentedRow, SelectionColors.kt):
//  a capsule track with capsule segments, no border, labelLarge 14 bold tnum, up to 2 lines.
//  The tone (track / selected / onSelected / inactive text) comes from `SettingsStyle.Android`.
//

import SnapKit
import UIKit

final class HYUCapsuleSegmentView: UIView {
    struct Item: Equatable {
        let title: String
        /// Optional trailing count, such as "12회" on timetable day tabs.
        let count: String?
        /// VoiceOver label when it should differ from the visible title. Defaults to the title (and count).
        let accessibilityLabel: String?
        /// Button identifier. Defaults to "<prefix>.<index>".
        let identifier: String?

        init(title: String, count: String? = nil, accessibilityLabel: String? = nil, identifier: String? = nil) {
            self.title = title
            self.count = count
            self.accessibilityLabel = accessibilityLabel
            self.identifier = identifier
        }
    }

    static let segmentHeight: CGFloat = 42

    var onSelect: ((Int) -> Void)?
    private(set) var selectedIndex = 0
    var tone: SettingsStyle.Android.SegmentTone {
        didSet { applyStyle() }
    }

    private let prefix: String
    private let stack = UIStackView()
    private var buttons: [UIButton] = []
    private var items: [Item] = []

    init(buttonIdentifierPrefix: String, tone: SettingsStyle.Android.SegmentTone = SettingsStyle.Android.brandTone) {
        prefix = buttonIdentifierPrefix
        self.tone = tone
        super.init(frame: .zero)
        layer.cornerCurve = .continuous
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.alignment = .fill
        // Android overlaps the segments by 1 so no seam shows between them.
        stack.spacing = -1
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(Self.segmentHeight) }
        applyStyle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Two-line labels grow the height, so the capsule radius follows the laid-out size.
        layer.cornerRadius = bounds.height / 2
    }

    func configure(items: [Item], selected: Int) {
        if items != self.items {
            self.items = items
            buttons.forEach { $0.removeFromSuperview() }
            buttons = items.enumerated().map { index, item in makeButton(item, index: index) }
            buttons.forEach(stack.addArrangedSubview)
        }
        selectedIndex = selected
        applyStyle()
    }

    func button(at index: Int) -> UIView? {
        buttons.indices.contains(index) ? buttons[index] : nil
    }

    func setSelected(_ index: Int) {
        guard buttons.indices.contains(index) else { return }
        selectedIndex = index
        applyStyle()
    }

    private func makeButton(_ item: Item, index: Int) -> UIButton {
        let button = CapsuleButton(type: .custom)
        button.tag = index
        button.accessibilityIdentifier = item.identifier ?? "\(prefix).\(index)"
        button.layer.cornerCurve = .continuous
        button.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
        button.snp.makeConstraints { $0.height.greaterThanOrEqualTo(Self.segmentHeight) }
        let content = UIStackView()
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 6
        content.isUserInteractionEnabled = false
        let title = UILabel()
        title.numberOfLines = 2
        title.textAlignment = .center
        title.lineBreakMode = .byTruncatingTail
        title.adjustsFontForContentSizeCategory = true
        content.addArrangedSubview(title)
        if item.count != nil {
            let count = UILabel()
            count.numberOfLines = 1
            count.adjustsFontForContentSizeCategory = true
            count.setContentCompressionResistancePriority(.required, for: .horizontal)
            content.addArrangedSubview(count)
        }
        button.addSubview(content)
        content.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview().offset(4)
            $0.trailing.lessThanOrEqualToSuperview().offset(-4)
            $0.top.greaterThanOrEqualToSuperview().offset(4)
            $0.bottom.lessThanOrEqualToSuperview().offset(-4)
        }
        return button
    }

    private func applyStyle() {
        backgroundColor = tone.track
        for (index, button) in buttons.enumerated() {
            let item = items[index]
            let selected = index == selectedIndex
            let ink = selected ? tone.onSelected : tone.inactiveText
            button.backgroundColor = selected ? tone.selected : .clear
            let labels = (button.subviews.first as? UIStackView)?.arrangedSubviews.compactMap { $0 as? UILabel } ?? []
            if let title = labels.first {
                title.attributedText = SettingsStyle.attributedText(
                    item.title, font: SettingsStyle.monospacedDigitFont(14, bold: true), color: ink,
                    lineHeight: 20, alignment: .center
                )
                title.lineBreakMode = .byTruncatingTail
            }
            if labels.count > 1, let count = item.count {
                labels[1].attributedText = SettingsStyle.attributedText(
                    count, font: SettingsStyle.monospacedDigitFont(12), color: ink.withAlphaComponent(selected ? 1 : 0.8),
                    lineHeight: 16
                )
            }
            button.accessibilityLabel = item.accessibilityLabel ?? item.title + (item.count.map { " " + $0 } ?? "")
            button.accessibilityTraits = selected ? [.button, .selected] : [.button]
        }
    }

    @objc
    private func tapped(_ sender: UIButton) {
        guard sender.tag != selectedIndex else { return }
        selectedIndex = sender.tag
        applyStyle()
        onSelect?(selectedIndex)
    }
}

/// A segment whose corner radius follows its own laid-out height, so it stays a capsule.
private final class CapsuleButton: UIButton {
    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }
}
