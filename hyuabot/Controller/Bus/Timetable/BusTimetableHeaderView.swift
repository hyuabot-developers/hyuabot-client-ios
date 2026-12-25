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
    /// True while today's past buses are unfolded: the fold button then reads "지난 버스 접기".
    var foldExpanded = false

    /// Android: the screen tone follows the selected route filter, else the first route.
    var theme: SettingsStyle.Android.BusTheme {
        SettingsStyle.Android.busTheme(routeName: filter ?? routeNames.first ?? "")
    }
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
    /// Fold / unfold today's past buses.
    var onToggleFold: (() -> Void)?

    private let contentStack = UIStackView()
    private let titleRow = UIStackView()
    private let badgeStack = UIStackView()
    private let titleLabel = UILabel()
    private let segment = HYUCapsuleSegmentView(
        buttonIdentifierPrefix: "bus.timetable.day", tone: SettingsStyle.Android.busGreenTone
    )
    private let filterScroll = UIScrollView()
    private let filterStack = UIStackView()
    private let stateSpacer = UIView()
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
        // Android RouteChips: 8 below the segment, a 44-high horizontally scrolling row of 32-high chips, 8 apart.
        filterStack.axis = .horizontal
        filterStack.spacing = 8
        filterStack.alignment = .center
        filterScroll.showsHorizontalScrollIndicator = false
        filterScroll.clipsToBounds = false
        filterScroll.addSubview(filterStack)
        filterStack.snp.makeConstraints {
            $0.edges.equalTo(filterScroll.contentLayoutGuide)
            $0.height.equalTo(filterScroll.frameLayoutGuide)
        }
        contentStack.addArrangedSubview(filterScroll)
        contentStack.setCustomSpacing(8, after: segment)
        filterScroll.snp.makeConstraints { $0.height.equalTo(44) }
        contentStack.addArrangedSubview(stateSpacer)
        stateSpacer.snp.makeConstraints { $0.height.equalTo(16) }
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
        configureState(content)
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
            return HYUCapsuleSegmentView.Item(title: title, count: countText)
        }
        segment.tone = content.theme.tone
        segment.configure(items: items, selected: content.days.firstIndex(of: content.selectedDay) ?? 0)
    }

    private func configureFilters(_ content: BusTimetableHeaderContent) {
        filterStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        filterScroll.isHidden = content.routeNames.count <= 1
        guard !filterScroll.isHidden else { return }
        let tone = content.theme.tone
        filterStack.addArrangedSubview(makeChip(
            title: String(localized: "bus.timetable.filter.all"),
            route: nil,
            selected: content.filter == nil,
            tone: tone
        ))
        for route in content.routeNames {
            let title = String(format: String(localized: "bus.realtime.route.%@"), route)
            filterStack.addArrangedSubview(makeChip(title: title, route: route, selected: content.filter == route, tone: tone))
        }
    }

    /// Android FilterChip with hyuabotFilterChipColors(tone): radius 8, no border, labelLarge 14 bold tnum.
    private func makeChip(
        title: String, route: String?, selected: Bool, tone: SettingsStyle.Android.SegmentTone
    ) -> UIButton {
        let ink = selected ? tone.onSelected : tone.inactiveText
        var config = UIButton.Configuration.plain()
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
        config.baseForegroundColor = ink
        config.background.backgroundColor = selected ? tone.selected : tone.track
        config.background.cornerRadius = 8
        config.attributedTitle = AttributedString(SettingsStyle.attributedText(
            title, font: SettingsStyle.monospacedDigitFont(14, bold: true), color: ink, lineHeight: 20
        ))
        config.titleLineBreakMode = .byClipping
        let button = RouteChipButton(configuration: config)
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.accessibilityTraits = selected ? [.button, .selected] : [.button]
        button.snp.makeConstraints { $0.height.greaterThanOrEqualTo(32) }
        button.addAction(UIAction { [weak self] _ in self?.onSelectFilter?(route) }, for: .touchUpInside)
        return button
    }

    private func configureState(_ content: BusTimetableHeaderContent) {
        stateContainer.subviews.forEach { $0.removeFromSuperview() }
        stateContainer.isHidden = false
        var spacing: CGFloat = 16
        switch content.state {
        case .loading: makeSkeleton()
        case let .empty(title, detail): makeEmpty(title: title, detail: detail)
        case let .list(hiddenPastCount):
            let showsFold = hiddenPastCount > 0 || content.foldExpanded
            stateContainer.isHidden = !showsFold
            spacing = showsFold ? 8 : 0
            if showsFold {
                makeFoldButton(hiddenPastCount, expanded: content.foldExpanded, color: content.theme.text)
            }
        }
        stateSpacer.snp.updateConstraints { $0.height.equalTo(spacing) }
    }

    /// Android TimetableSkeleton: 5 hour blocks, an hour bar 36×20 r6 (16 down) and 4 cells 52 r12, 6 apart.
    private func makeSkeleton() {
        let blocks = UIStackView()
        blocks.axis = .vertical
        blocks.spacing = 16
        stateContainer.addSubview(blocks)
        blocks.snp.makeConstraints { $0.edges.equalToSuperview() }
        for _ in 0 ..< 5 {
            let hour = skeletonBar(width: 36, height: 20, radius: 6)
            let hourColumn = UIView()
            hourColumn.addSubview(hour)
            hour.snp.makeConstraints { $0.top.equalToSuperview().inset(16); $0.leading.trailing.equalToSuperview() }
            let cells = UIStackView(arrangedSubviews: (0 ..< 4).map { _ in skeletonBar(width: nil, height: 52, radius: 12) })
            cells.axis = .horizontal
            cells.distribution = .fillEqually
            cells.spacing = BusTimetableHourBlockCell.gridSpacing
            let row = UIStackView(arrangedSubviews: [hourColumn, cells])
            row.axis = .horizontal
            row.alignment = .top
            row.spacing = 12
            hourColumn.snp.makeConstraints { $0.height.equalTo(cells) }
            blocks.addArrangedSubview(row)
        }
    }

    private func skeletonBar(width: CGFloat?, height: CGFloat, radius: CGFloat) -> UIView {
        let bar = UIView()
        bar.backgroundColor = SettingsStyle.Color.segmentBackground
        bar.layer.cornerRadius = radius
        bar.snp.makeConstraints {
            if let width { $0.width.equalTo(width) }
            $0.height.equalTo(height)
        }
        return bar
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
        let mascot = MascotImageView(.empty)
        stack.addArrangedSubview(mascot)
        stack.setCustomSpacing(HYUMetrics.Space.large - MascotImageView.bottomTrim, after: mascot)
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

    /// Android BusFoldButton: centred, at least 44 high, titleSmall in the theme colour with a 14 chevron after it
    /// (down to show, up to hide).
    private func makeFoldButton(_ count: Int, expanded: Bool, color: UIColor) {
        let title = expanded
            ? String(localized: "bus.c.tt_fold_hide")
            : String(format: String(localized: "bus.timetable.fold.%lld"), count)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: expanded ? "chevron.up" : "chevron.down")?.applyingSymbolConfiguration(
            UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        )
        config.imagePlacement = .trailing
        config.imagePadding = 6
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)
        config.baseForegroundColor = color
        config.background.cornerRadius = 22
        config.attributedTitle = AttributedString(SettingsStyle.attributedText(
            title, font: SettingsStyle.font(15, bold: true), color: color, lineHeight: 20
        ))
        let button = UIButton(configuration: config)
        button.accessibilityIdentifier = "bus.timetable.fold"
        button.addAction(UIAction { [weak self] _ in self?.onToggleFold?() }, for: .touchUpInside)
        stateContainer.addSubview(button)
        button.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.centerX.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview()
            $0.height.greaterThanOrEqualTo(44)
        }
    }

    private func spacer(_ height: CGFloat) -> UIView {
        let view = UIView()
        view.snp.makeConstraints { $0.height.equalTo(height) }
        return view
    }
}

/// 32pt chip that is tappable across the full 44pt row it sits in.
private final class RouteChipButton: UIButton {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let extra = max(0, (HYUMetrics.Layout.headerButtonHitHeight - bounds.height) / 2)
        return bounds.insetBy(dx: 0, dy: -extra).contains(point)
    }
}
