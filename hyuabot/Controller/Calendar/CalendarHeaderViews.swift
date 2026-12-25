//
//  CalendarHeaderViews.swift
//  hyuabot
//

import SnapKit
import UIKit

final class CalendarTodayPillView: HYUHeaderButton {
    init() {
        super.init(style: .capsule, symbolName: "calendar", title: String(localized: "calendar.today"))
        accessibilityIdentifier = "calendar.today_button"
        accessibilityLabel = String(localized: "calendar.today.accessibility")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class CalendarCategoryFilterView: UIView {
    var onToggle: ((Int) -> Void)?
    private let scrollView = UIScrollView()
    // Overflow stack: the 32pt chips are tappable across the full 44pt row.
    private let stack = HYUOverflowHitStackView()
    private var buttons: [CategoryChipButton] = []

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 44)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.clipsToBounds = false
        scrollView.accessibilityLabel = String(localized: "calendar.filter.accessibility")
        addSubview(scrollView)
        scrollView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 8
        scrollView.addSubview(stack)
        scrollView.contentLayoutGuide.snp.makeConstraints { make in
            make.height.equalTo(scrollView.frameLayoutGuide.snp.height)
        }
        stack.snp.makeConstraints { make in
            make.leading.trailing.equalTo(scrollView.contentLayoutGuide).inset(HYUMetrics.Layout.screenGutter)
            make.centerY.equalTo(scrollView.frameLayoutGuide.snp.centerY)
            make.height.equalTo(32)
        }
    }

    func configure(items: [CalendarCategoryItem], hidden: Set<Int>) {
        buttons.forEach { $0.removeFromSuperview() }
        buttons.removeAll()
        for item in items {
            let button = CategoryChipButton(item: item, isHiddenCategory: hidden.contains(item.id))
            button.addAction(UIAction { [weak self] _ in self?.onToggle?(item.id) }, for: .touchUpInside)
            stack.addArrangedSubview(button)
            buttons.append(button)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class CategoryChipButton: UIButton {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let extra = max(0, (HYUMetrics.Layout.headerButtonHitHeight - bounds.height) / 2)
        return bounds.insetBy(dx: 0, dy: -extra).contains(point)
    }

    private let item: CalendarCategoryItem
    private let isHiddenCategory: Bool
    private let dotView = UIView()

    init(item: CalendarCategoryItem, isHiddenCategory: Bool) {
        self.item = item
        self.isHiddenCategory = isHiddenCategory
        super.init(frame: .zero)
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        let label = UILabel()
        label.text = item.name
        label.font = SettingsStyle.font(13, bold: true)
        label.textColor = isHiddenCategory ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text
        label.numberOfLines = 1
        label.isUserInteractionEnabled = false
        dotView.layer.cornerRadius = 4
        dotView.isUserInteractionEnabled = false
        let content = UIStackView(arrangedSubviews: [dotView, label])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 6
        content.isUserInteractionEnabled = false
        addSubview(content)
        content.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(12)
            make.centerY.equalToSuperview()
        }
        dotView.snp.makeConstraints { $0.size.equalTo(8) }
        snp.makeConstraints { $0.height.equalTo(32) }
        accessibilityLabel = item.name
        accessibilityIdentifier = "calendar.category_chip.\(item.id)"
        accessibilityTraits = isHiddenCategory ? .button : [.button, .selected]
        updateColors()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _) in
            view.updateColors()
        }
    }

    private func updateColors() {
        backgroundColor = isHiddenCategory ? .clear : SettingsStyle.Color.card
        let border = isHiddenCategory ? SettingsStyle.Color.separator : SettingsStyle.Color.card
        layer.borderColor = border.resolvedColor(with: traitCollection).cgColor
        if isHiddenCategory {
            dotView.backgroundColor = .clear
            dotView.layer.borderWidth = 1.5
            dotView.layer.borderColor = SettingsStyle.Color.faint.resolvedColor(with: traitCollection).cgColor
        } else {
            dotView.backgroundColor = SettingsStyle.Color.calendarCategoryStrong(item.id)
            dotView.layer.borderWidth = 0
            dotView.layer.borderColor = nil
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// Month grid container whose `outsetHitView` (the month nav) may hang outside its bounds; touches over that
/// subview's frame still reach it instead of being dropped by the container's own bounds check.
final class CalendarCardHitView: UIView {
    weak var outsetHitView: UIView?

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if super.point(inside: point, with: event) { return true }
        guard let outsetHitView, !outsetHitView.isHidden, outsetHitView.superview === self else { return false }
        return outsetHitView.frame.contains(point)
    }
}
