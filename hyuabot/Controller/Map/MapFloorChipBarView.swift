//
//  MapFloorChipBarView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// One floor chip, styled like the contact filter chips: a 36pt capsule in a 44pt hit box.
private final class MapFloorChip: UIControl {
    private let capsule = UIView()
    private let titleLabel = UILabel()

    init(title: String, index: Int) {
        super.init(frame: .zero)
        tag = index
        accessibilityLabel = title
        accessibilityIdentifier = "map.rooms.floor.\(index)"
        isAccessibilityElement = true
        snp.makeConstraints { $0.height.equalTo(44) }
        capsule.isUserInteractionEnabled = false
        capsule.layer.cornerRadius = 18
        capsule.layer.borderWidth = 1
        addSubview(capsule)
        capsule.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.centerY.equalToSuperview()
            make.height.equalTo(36)
        }
        titleLabel.text = title
        titleLabel.textAlignment = .center
        capsule.addSubview(titleLabel)
        titleLabel.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(14)
            make.centerY.equalToSuperview()
        }
        setSelected(false)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _) in view.updateColors() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setSelected(_ selected: Bool) {
        isSelected = selected
        accessibilityTraits = selected ? [.button, .selected] : .button
        updateColors()
    }

    private func updateColors() {
        let selected = isSelected
        capsule.backgroundColor = selected ? SettingsStyle.Color.accent : SettingsStyle.Color.card
        let border = selected ? SettingsStyle.Color.accent : SettingsStyle.Color.separator
        capsule.layer.borderColor = border.resolvedColor(with: traitCollection).cgColor
        titleLabel.textColor = selected ? SettingsStyle.Color.onAccent : SettingsStyle.Color.text
        titleLabel.font = SettingsStyle.font(14, bold: selected)
    }
}

/// The floor selector of the rooms screen: one chip per floor in a horizontally scrolling row.
final class MapFloorChipBarView: UIView {
    var onSelect: ((Int) -> Void)?
    private(set) var selectedIndex = 0
    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private var chips: [MapFloorChip] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityContainerType = .semanticGroup
        accessibilityLabel = String(localized: "map.rooms.floor_selector_a11y")
        accessibilityIdentifier = "map.rooms.floors"
        addSubview(scrollView)
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.addSubview(stack)
        stack.axis = .horizontal
        stack.spacing = 8
        scrollView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
            make.height.equalTo(44)
        }
        stack.snp.makeConstraints { make in
            make.edges.equalTo(scrollView.contentLayoutGuide).inset(UIEdgeInsets(
                top: 0, left: HYUMetrics.Layout.sheetHorizontalInset, bottom: 0, right: HYUMetrics.Layout.sheetHorizontalInset
            ))
            make.height.equalTo(scrollView.frameLayoutGuide)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(titles: [String], selected: Int) {
        chips.forEach { $0.removeFromSuperview() }
        chips = titles.enumerated().map { index, title in
            let chip = MapFloorChip(title: title, index: index)
            chip.addTarget(self, action: #selector(chipTapped(_:)), for: .touchUpInside)
            stack.addArrangedSubview(chip)
            return chip
        }
        select(selected)
    }

    /// Brings the selected chip into view; called once the bar has a width.
    func revealSelected(animated: Bool) {
        guard chips.indices.contains(selectedIndex) else { return }
        let chip = chips[selectedIndex]
        scrollView.scrollRectToVisible(chip.convert(chip.bounds, to: scrollView).insetBy(dx: -20, dy: 0), animated: animated)
    }

    private func select(_ index: Int) {
        selectedIndex = index
        for (offset, chip) in chips.enumerated() { chip.setSelected(offset == index) }
    }

    @objc
    private func chipTapped(_ sender: UIControl) {
        guard sender.tag != selectedIndex else { return }
        select(sender.tag)
        revealSelected(animated: true)
        onSelect?(sender.tag)
    }
}
