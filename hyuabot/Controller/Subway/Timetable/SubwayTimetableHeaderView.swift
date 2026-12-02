//
//  SubwayTimetableHeaderView.swift
//  hyuabot
//
import SnapKit
import UIKit

final class SubwayTimetableHeaderView: UIView {
    var onSelectDay: ((SubwayDayType) -> Void)?
    var onExpand: (() -> Void)?

    private let contentStack = UIStackView()
    private let titleLabel = UILabel()
    private let badgeStack = UIStackView()
    private let segment = SubwaySegmentView(buttonIdentifierPrefix: "subway.timetable.day")
    private let legendStack = UIStackView()
    // Inside the 16pt header inset: 4 more puts the skeleton on the grid's 20pt gutter.
    private let skeleton = TimetableGridSkeletonView(hourBarWidth: 44, horizontalInset: 4)
    private let foldButton = TimetableFoldButton(identifier: "subway.timetable.fold")
    private let foldContainer = UIView()
    private var currentLine: SubwayLine?
    private var currentHeading: SubwayHeadingEnum?
    private var stackInsetConstraints: (leading: Constraint, trailing: Constraint)?

    override func layoutSubviews() {
        super.layoutSubviews()
        // Cover display: keep the controls clear of the system strip. The unfolded pane already sits clear of it.
        let width = window?.bounds.width ?? bounds.width
        let wide = DuoLayout.isWide(width: width, idiom: traitCollection.userInterfaceIdiom)
        let insets = wide ? UIEdgeInsets.zero : safeAreaInsets
        stackInsetConstraints?.leading.update(inset: 16 + insets.left)
        stackInsetConstraints?.trailing.update(inset: 16 + insets.right)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentStack.axis = .vertical
        contentStack.spacing = 0
        addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(1)
            let leading = $0.leading.equalToSuperview().inset(16).constraint
            let trailing = $0.trailing.equalToSuperview().inset(16).constraint
            stackInsetConstraints = (leading, trailing)
            $0.bottom.equalToSuperview()
        }
        makeTitleRow()
        contentStack.addArrangedSubview(spacer(20))
        contentStack.addArrangedSubview(segment)
        segment.onSelect = { [weak self] index in
            self?.onSelectDay?(index == 0 ? .weekdays : .weekends)
        }
        legendStack.axis = .horizontal
        legendStack.alignment = .center
        legendStack.spacing = 12
        contentStack.addArrangedSubview(legendStack)
        contentStack.addArrangedSubview(skeleton)
        makeFoldButton()
        contentStack.addArrangedSubview(foldContainer)
        legendStack.isHidden = true
        skeleton.isHidden = true
        foldContainer.isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // swiftlint:disable:next function_parameter_count
    func configure(
        line: SubwayLine,
        heading: SubwayHeadingEnum,
        day: SubwayDayType,
        weekdayCount: Int?,
        weekendCount: Int?,
        isLoading: Bool,
        hiddenPastCount: Int
    ) {
        currentLine = line
        currentHeading = heading
        let merged = SubwayDisplayLogic.isMerged(line: line, heading: heading)
        configureBadges(line: line, heading: heading, merged: merged)
        updateTitle()
        legendStack.isHidden = !merged
        configureLegend()
        segment.configure(
            items: [
                .init(title: String(localized: "subway.timetable.weekdays"), dotColors: [], count: weekdayCount.map(countText)),
                .init(title: String(localized: "subway.timetable.weekends.holidays"), dotColors: [], count: weekendCount.map(countText))
            ],
            selected: day == .weekdays ? 0 : 1
        )
        skeleton.isHidden = !isLoading
        foldContainer.isHidden = isLoading || hiddenPastCount <= 0
        if hiddenPastCount > 0 {
            foldButton.configure(
                title: String(format: String(localized: "subway.timetable.fold.%lld"), hiddenPastCount),
                color: SettingsStyle.Color.link
            )
        }
    }

    /// T8 removes this adapter once its caller moves to the C9 header contract.
    func configure(
        line: SubwayLine,
        heading: SubwayHeadingEnum,
        day: SubwayDayType,
        counts: (weekday: Int?, weekend: Int?),
        isLoading: Bool,
        layout: SubwayTimetableLayout
    ) {
        configure(
            line: line,
            heading: heading,
            day: day,
            weekdayCount: counts.weekday,
            weekendCount: counts.weekend,
            isLoading: isLoading,
            hiddenPastCount: layout.hiddenPastCount
        )
    }

    func fittingHeight(width: CGFloat) -> CGFloat {
        systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    private func makeTitleRow() {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 10
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        badgeStack.axis = .horizontal
        badgeStack.spacing = 4
        row.addArrangedSubview(badgeStack)
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        row.addArrangedSubview(titleLabel)
        contentStack.addArrangedSubview(row)
        row.snp.makeConstraints { $0.height.equalTo(40) }
        titleLabel.snp.makeConstraints { $0.height.equalTo(40) }
    }

    private func configureBadges(line: SubwayLine, heading: SubwayHeadingEnum, merged: Bool) {
        badgeStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let lines: [SubwayRouteLine] = merged ? [.line4, .suin] : [SubwayDisplayLogic.routeLine(line)]
        for route in lines {
            let badge = SubwayLineBadgeView(size: .large)
            badge.configure(route)
            badgeStack.addArrangedSubview(badge)
        }
        updateTitle()
    }

    private func updateTitle() {
        guard let line = currentLine, let heading = currentHeading else { return }
        let text = SubwayDisplayLogic.title(line: line, heading: heading)
        let attributed = NSMutableAttributedString(
            attributedString: SettingsStyle.attributedText(
                text,
                font: SettingsStyle.font(32, bold: true),
                color: SettingsStyle.Color.text,
                lineHeight: 40
            )
        )
        attributed.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: attributed.length))
        titleLabel.attributedText = attributed
        titleLabel.accessibilityTraits = .header
    }

    private func configureLegend() {
        legendStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        legendStack.isLayoutMarginsRelativeArrangement = true
        legendStack.layoutMargins = UIEdgeInsets(top: 16, left: 4, bottom: 0, right: 4)
        legendStack.addArrangedSubview(legendItem(line: .line4, title: String(localized: "subway.line.name.line4")))
        legendStack.addArrangedSubview(legendItem(line: .suin, title: String(localized: "subway.line.name.suin")))
        let note = UILabel()
        note.numberOfLines = 0
        note.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        note.attributedText = SettingsStyle.attributedText(
            String(localized: "subway.timetable.merged.note"),
            font: SettingsStyle.font(12),
            color: SettingsStyle.Color.commuterFaint,
            lineHeight: 16
        )
        legendStack.addArrangedSubview(note)
    }

    private func legendItem(line: SubwayLine, title: String) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        let dot = UIView()
        dot.backgroundColor = SubwayTimetableGrid.dotColor(line)
        dot.layer.cornerRadius = 3
        dot.snp.makeConstraints { $0.size.equalTo(6) }
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            title,
            font: SettingsStyle.font(13, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 18
        )
        row.addArrangedSubview(dot)
        row.addArrangedSubview(label)
        return row
    }

    private func makeFoldButton() {
        foldButton.addTarget(self, action: #selector(expand), for: .touchUpInside)
        foldContainer.addSubview(foldButton)
        foldButton.snp.makeConstraints {
            $0.top.equalToSuperview().inset(16)
            $0.bottom.centerX.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview()
        }
    }

    private func spacer(_ height: CGFloat) -> UIView {
        let view = UIView()
        view.snp.makeConstraints { $0.height.equalTo(height) }
        return view
    }

    private func countText(_ count: Int) -> String {
        String(format: String(localized: "subway.timetable.count.%lld"), count)
    }

    @objc
    private func expand() {
        onExpand?()
    }
}

final class SubwayTimetableCardFooterView: UIView {
    private let footnoteLabel = UILabel()
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = HYUMetrics.Layout.contentToFootnote
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(HYUMetrics.Layout.contentToFootnote)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalToSuperview().inset(40)
        }
        footnoteLabel.numberOfLines = 0
        footnoteLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "subway.timetable.footnote"),
            font: SettingsStyle.font(12),
            color: SettingsStyle.Color.commuterFaint,
            lineHeight: 16
        )
        stack.addArrangedSubview(footnoteLabel)
        footnoteLabel.snp.makeConstraints { $0.leading.trailing.equalToSuperview().inset(20) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(showsFootnote: Bool) {
        footnoteLabel.isHidden = !showsFootnote
    }

    func fittingHeight(width: CGFloat) -> CGFloat {
        systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }
}
