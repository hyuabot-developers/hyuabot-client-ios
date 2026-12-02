//
//  BusTimetableHeaderView.swift
//  hyuabot
//

import SnapKit
import UIKit

struct BusTimetableHeaderContent: Equatable {
    let routeNames: [String]
    let stopName: String
    let days: [BusTimetableDay]
    let selectedDay: BusTimetableDay
    let dayCounts: [Int]
    let filter: String?
    let state: BusTimetableHeaderState
}

enum BusTimetableHeaderState: Equatable {
    case loading
    case empty(title: String, detail: String)
    case list(hiddenPastCount: Int)

    static func noService(dayName: String) -> BusTimetableHeaderState {
        .empty(
            title: String(format: String(localized: "bus.timetable.empty.title.%@"), dayName),
            detail: String(localized: "bus.timetable.empty.detail")
        )
    }

    static func noData(route: String) -> BusTimetableHeaderState {
        let name = String(format: String(localized: "bus.realtime.route.%@"), route)
        return .empty(
            title: String(format: String(localized: "bus.timetable.empty.nodata.title.%@"), name),
            detail: String(localized: "bus.timetable.empty.nodata.detail")
        )
    }
}

final class BusTimetableHeaderView: UIView {
    var onSelectDay: ((BusTimetableDay) -> Void)?
    var onSelectFilter: ((String?) -> Void)?
    var onExpand: (() -> Void)?

    private let contentStack = UIStackView()
    private let titleRow = UIStackView()
    private let badgeStack = UIStackView()
    private let titleLabel = UILabel()
    private let segment = SubwaySegmentView(buttonIdentifierPrefix: "bus.timetable.day")
    private let filterSpacing = UIView()
    private let filterStack = UIStackView()
    private let stateContainer = UIView()
    private var lastContent: BusTimetableHeaderContent?
    private var stackInsetConstraints: (leading: Constraint, trailing: Constraint)?

    override func layoutSubviews() {
        super.layoutSubviews()
        // Cover display: keep the controls clear of the system strip. The unfolded pane already sits clear of it.
        let width = window?.bounds.width ?? bounds.width
        let wide = DuoLayout.isWide(width: width, idiom: traitCollection.userInterfaceIdiom)
        let insets = wide ? UIEdgeInsets.zero : safeAreaInsets
        stackInsetConstraints?.leading.update(inset: 20 + insets.left)
        stackInsetConstraints?.trailing.update(inset: 20 + insets.right)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentStack.axis = .vertical
        addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.top.equalToSuperview()
            let leading = $0.leading.equalToSuperview().inset(20).constraint
            let trailing = $0.trailing.equalToSuperview().inset(20).constraint
            stackInsetConstraints = (leading, trailing)
            $0.bottom.equalToSuperview()
        }
        setupTitle()
        contentStack.addArrangedSubview(spacer(20))
        contentStack.addArrangedSubview(segment)
        segment.onSelect = { [weak self] index in
            guard let self, let content = self.lastContent, content.days.indices.contains(index) else { return }
            self.onSelectDay?(content.days[index])
        }
        filterStack.axis = .horizontal
        filterStack.spacing = 4
        filterStack.distribution = .fill
        contentStack.addArrangedSubview(filterSpacing)
        contentStack.addArrangedSubview(filterStack)
        contentStack.addArrangedSubview(spacer(16))
        contentStack.addArrangedSubview(stateContainer)
        stateContainer.isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ content: BusTimetableHeaderContent) {
        guard content != lastContent else { return }
        lastContent = content
        configureTitle(content.routeNames, stopName: content.stopName)
        configureDays(content)
        configureFilters(content)
        configureState(content.state, themeRoute: content.filter ?? content.routeNames.first ?? "")
    }

    func fittingHeight(width: CGFloat) -> CGFloat {
        systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    private func setupTitle() {
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 8
        titleRow.isLayoutMarginsRelativeArrangement = true
        titleRow.layoutMargins = .zero
        titleRow.insetsLayoutMarginsFromSafeArea = false
        badgeStack.axis = .horizontal
        badgeStack.alignment = .center
        badgeStack.spacing = 4
        badgeStack.setContentHuggingPriority(.required, for: .horizontal)
        badgeStack.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleRow.addArrangedSubview(badgeStack)
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.accessibilityTraits = .header
        titleRow.addArrangedSubview(titleLabel)
        contentStack.addArrangedSubview(titleRow)
        titleRow.snp.makeConstraints { $0.height.equalTo(40) }
    }

    private func configureTitle(_ routes: [String], stopName: String) {
        badgeStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        routes.forEach { route in
            let badge = BusRouteBadgeView(size: .regular)
            badge.configure(route: route)
            badgeStack.addArrangedSubview(badge)
        }
        let title = SettingsStyle.attributedText(
            stopName,
            font: SettingsStyle.font(24, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 32
        )
        let kernedTitle = title.mutableCopy() as? NSMutableAttributedString
        if let kernedTitle, kernedTitle.length > 0 {
            kernedTitle.addAttribute(.kern, value: -0.4, range: NSRange(location: 0, length: kernedTitle.length))
        }
        titleLabel.attributedText = kernedTitle ?? title
    }

    private func configureDays(_ content: BusTimetableHeaderContent) {
        let items = content.days.enumerated().map { index, day in
            let title: String
            switch day {
            case .weekdays: title = String(localized: "bus.timetable.weekdays")
            case .saturday: title = String(localized: "bus.timetable.saturdays")
            case .sunday: title = String(localized: "bus.timetable.sundays")
            case .weekends: title = String(localized: "bus.timetable.weekends")
            }
            let count = content.dayCounts.indices.contains(index) ? content.dayCounts[index] : 0
            let countText = count > 0
                ? String(format: String(localized: "bus.timetable.count.%lld"), count)
                : String(localized: "bus.timetable.count.none")
            return SubwaySegmentView.Item(title: title, dotColors: [], count: countText)
        }
        segment.configure(items: items, selected: content.days.firstIndex(of: content.selectedDay) ?? 0)
    }

    private func configureFilters(_ content: BusTimetableHeaderContent) {
        filterStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        filterStack.isHidden = content.routeNames.count <= 1
        filterSpacing.isHidden = filterStack.isHidden
        filterSpacing.snp.remakeConstraints { $0.height.equalTo(filterStack.isHidden ? 0 : 12) }
        guard !filterStack.isHidden else { return }
        filterStack.addArrangedSubview(makeChip(
            title: String(localized: "bus.timetable.filter.all"),
            route: nil,
            selected: content.filter == nil
        ))
        for route in content.routeNames {
            let title = String(format: String(localized: "bus.realtime.route.%@"), route)
            filterStack.addArrangedSubview(makeChip(title: title, route: route, selected: content.filter == route))
        }
    }

    private func makeChip(title: String, route: String?, selected: Bool) -> UIButton {
        var config = UIButton.Configuration.plain()
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10)
        config.baseForegroundColor = selected ? SettingsStyle.Color.onAccent : SettingsStyle.Color.text
        config.background.backgroundColor = selected ? SettingsStyle.Color.accent : SettingsStyle.Color.card
        config.background.cornerRadius = HYUMetrics.Radius.card
        config.background.strokeWidth = 1
        config.background.strokeColor = selected ? SettingsStyle.Color.accent : SettingsStyle.Color.busChipLine
        let button = UIButton(configuration: config)
        button.setAttributedTitle(SettingsStyle.attributedText(
            title,
            font: SettingsStyle.monospacedDigitFont(14, bold: selected),
            color: selected ? SettingsStyle.Color.onAccent : SettingsStyle.Color.text,
            lineHeight: 20
        ), for: .normal)
        button.snp.makeConstraints { $0.height.equalTo(32) }
        button.addAction(UIAction { [weak self] _ in self?.onSelectFilter?(route) }, for: .touchUpInside)
        return button
    }

    private func configureState(_ state: BusTimetableHeaderState, themeRoute: String) {
        stateContainer.subviews.forEach { $0.removeFromSuperview() }
        stateContainer.isHidden = false
        switch state {
        case .loading: makeSkeleton()
        case let .empty(title, detail): makeEmpty(title: title, detail: detail)
        case let .list(hiddenPastCount):
            stateContainer.isHidden = hiddenPastCount <= 0
            if hiddenPastCount > 0 { makeFoldButton(hiddenPastCount, color: BusThemeColors.of(route: themeRoute).text) }
        }
    }

    /// Hour blocks of tiles while loading (Android TimetableSkeleton). The stack already carries the 20pt gutter.
    private func makeSkeleton() {
        let skeleton = TimetableGridSkeletonView(hourBarWidth: 36, horizontalInset: 0)
        stateContainer.addSubview(skeleton)
        skeleton.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    private func makeEmpty(title: String, detail: String) {
        let card = UIView()
        card.backgroundColor = SettingsStyle.Color.card
        card.layer.cornerRadius = HYUMetrics.Radius.card
        card.layoutMargins = UIEdgeInsets(top: 32, left: 24, bottom: 36, right: 24)
        stateContainer.addSubview(card)
        card.snp.makeConstraints { $0.edges.equalToSuperview() }
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        card.addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalTo(card.layoutMarginsGuide) }
        let icon = UIImageView(image: UIImage(systemName: "calendar"))
        icon.tintColor = SettingsStyle.Color.commuterFaint
        icon.backgroundColor = SettingsStyle.Color.segmentBackground
        icon.contentMode = .center
        icon.layer.cornerRadius = 22
        icon.snp.makeConstraints { $0.size.equalTo(44) }
        stack.addArrangedSubview(icon)
        stack.addArrangedSubview(spacer(8))
        stack.addArrangedSubview(makeStateLabel(title, size: 15, bold: true, color: SettingsStyle.Color.text, line: 20))
        stack.addArrangedSubview(makeStateLabel(detail, size: 13, bold: false, color: SettingsStyle.Color.secondaryText, line: 18))
    }

    private func makeStateLabel(_ text: String, size: CGFloat, bold: Bool, color: UIColor, line: CGFloat) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.textAlignment = .center
        label.adjustsFontForContentSizeCategory = true
        label.attributedText = SettingsStyle.attributedText(
            text,
            font: SettingsStyle.font(size, bold: bold),
            color: color,
            lineHeight: line
        )
        return label
    }

    private func makeFoldButton(_ count: Int, color: UIColor) {
        let button = TimetableFoldButton(identifier: "bus.timetable.fold")
        button.configure(title: String(format: String(localized: "bus.timetable.fold.%lld"), count), color: color)
        button.addAction(UIAction { [weak self] _ in self?.onExpand?() }, for: .touchUpInside)
        stateContainer.addSubview(button)
        button.snp.makeConstraints {
            $0.top.bottom.centerX.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview()
        }
    }

    private func spacer(_ height: CGFloat) -> UIView {
        let view = UIView()
        view.snp.makeConstraints { $0.height.equalTo(height) }
        return view
    }
}

final class BusTimetableCardFooterView: UIView {
    private let footnote = UILabel()
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 0
        stack.layoutMargins = UIEdgeInsets(top: 8, left: 20, bottom: 0, right: 20)
        stack.isLayoutMarginsRelativeArrangement = true
        stack.insetsLayoutMarginsFromSafeArea = false
        addSubview(stack)
        stack.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.bottom.equalToSuperview().inset(40) }
        footnote.numberOfLines = 1
        footnote.adjustsFontForContentSizeCategory = true
        footnote.attributedText = SettingsStyle.attributedText(
            String(localized: "bus.timetable.footnote"),
            font: SettingsStyle.font(12),
            color: SettingsStyle.Color.commuterFaint,
            lineHeight: 16
        )
        footnote.lineBreakMode = .byTruncatingTail
        stack.addArrangedSubview(footnote)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(showsCard: Bool) { stack.layoutMargins.top = showsCard ? HYUMetrics.Layout.contentToFootnote : 0 }

    static func height(showsCard: Bool, width: CGFloat) -> CGFloat {
        let view = BusTimetableCardFooterView()
        view.configure(showsCard: showsCard)
        return view.systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }
}
