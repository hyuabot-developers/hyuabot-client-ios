//
//  SubwayTimetableHeaderView.swift
//  hyuabot
//
//  Android SubwayTimetableScreen.kt above the hour blocks: the direction title, the day segment (Line 4 or Suin tone),
//  the merged legend, the loading skeleton, the error block and the "지난 열차 N회 보기" fold.
//
import SnapKit
import UIKit

final class SubwayTimetableHeaderView: UIView {
    var onSelectDay: ((SubwayDayType) -> Void)?
    var onExpand: (() -> Void)?
    var onRetry: (() -> Void)?

    private let contentStack = UIStackView()
    /// Title and day segment, pinned above the table by the VC (like the shuttle timetable) so the segment stays
    /// reachable and scrolled hour blocks clip 10pt below it instead of right under the navigation bar.
    let pinnedView = UIView()
    private let pinnedStack = UIStackView()
    private var pinnedInsetConstraints: (leading: Constraint, trailing: Constraint)?
    private let titleLabel = UILabel()
    let segment = HYUCapsuleSegmentView(buttonIdentifierPrefix: "subway.timetable.day", tone: SettingsStyle.Android.line4Tone)
    private let legendStack = UIStackView()
    private let skeleton = SubwayTimetableSkeletonView()
    private let errorBlock = SubwayErrorBlockView(title: String(localized: "subway.c.timetable_error_title"))
    private let foldContainer = UIView()
    private let foldButton = UIButton(type: .system)
    private var stackInsetConstraints: (leading: Constraint, trailing: Constraint)?

    override func layoutSubviews() {
        super.layoutSubviews()
        // Cover display: keep the controls clear of the system strip. The unfolded pane already sits clear of it.
        let width = window?.bounds.width ?? bounds.width
        let wide = DuoLayout.isWide(width: width, idiom: traitCollection.userInterfaceIdiom)
        let insets = wide ? UIEdgeInsets.zero : safeAreaInsets
        stackInsetConstraints?.leading.update(inset: 20 + insets.left)
        stackInsetConstraints?.trailing.update(inset: 20 + insets.right)
        pinnedInsetConstraints?.leading.update(inset: 20 + insets.left)
        pinnedInsetConstraints?.trailing.update(inset: 20 + insets.right)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentStack.axis = .vertical
        contentStack.spacing = 0
        addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.top.equalToSuperview()
            let leading = $0.leading.equalToSuperview().inset(20).constraint
            let trailing = $0.trailing.equalToSuperview().inset(20).constraint
            stackInsetConstraints = (leading, trailing)
            $0.bottom.equalToSuperview()
        }
        pinnedView.backgroundColor = SettingsStyle.Color.background
        pinnedStack.axis = .vertical
        pinnedView.addSubview(pinnedStack)
        pinnedStack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(1)
            let leading = $0.leading.equalToSuperview().inset(20).constraint
            let trailing = $0.trailing.equalToSuperview().inset(20).constraint
            pinnedInsetConstraints = (leading, trailing)
            $0.bottom.equalToSuperview()
        }
        makeTitleRow()
        pinnedStack.addArrangedSubview(spacer(20))
        pinnedStack.addArrangedSubview(segment)
        pinnedStack.addArrangedSubview(spacer(10))
        segment.onSelect = { [weak self] index in
            self?.onSelectDay?(index == 0 ? .weekdays : .weekends)
        }
        makeLegend()
        contentStack.addArrangedSubview(legendStack)
        contentStack.addArrangedSubview(skeleton)
        errorBlock.onRetry = { [weak self] in self?.onRetry?() }
        contentStack.addArrangedSubview(errorBlock)
        makeFoldButton()
        contentStack.addArrangedSubview(foldContainer)
        legendStack.isHidden = true
        skeleton.isHidden = true
        errorBlock.isHidden = true
        foldContainer.isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        line: SubwayLine,
        heading: SubwayHeadingEnum,
        day: SubwayDayType,
        isLoading: Bool,
        isFailed: Bool,
        hiddenPastCount: Int
    ) {
        let merged = SubwayDisplayLogic.isMerged(line: line, heading: heading)
        titleLabel.attributedText = Self.titleText(SubwayDisplayLogic.title(line: line, heading: heading))
        // Suin uses the Suin tone; Line 4 (including the merged Line 4 · Suin list) uses the Line 4 tone.
        segment.tone = line == .suin ? SettingsStyle.Android.suinTone : SettingsStyle.Android.line4Tone
        segment.configure(
            items: [
                .init(title: String(localized: "subway.timetable.weekdays")),
                .init(title: String(localized: "subway.timetable.weekends.holidays"))
            ],
            selected: day == .weekdays ? 0 : 1
        )
        segment.isUserInteractionEnabled = !isLoading
        segment.alpha = isLoading ? 0.5 : 1
        let ready = !isLoading && !isFailed
        legendStack.isHidden = !(ready && merged)
        skeleton.isHidden = !isLoading || isFailed
        skeleton.setAnimating(isLoading && !isFailed)
        errorBlock.isHidden = !isFailed
        foldContainer.isHidden = !ready || hiddenPastCount <= 0
        if hiddenPastCount > 0 {
            var configuration = foldButton.configuration ?? .plain()
            configuration.baseForegroundColor = SettingsStyle.Android.lineInk(line)
            configuration.attributedTitle = AttributedString(SettingsStyle.attributedText(
                String(format: String(localized: "subway.timetable.fold.%lld"), hiddenPastCount),
                font: SettingsStyle.monospacedDigitFont(15, bold: true), color: SettingsStyle.Android.lineInk(line), lineHeight: 20
            ))
            foldButton.configuration = configuration
        }
    }

    func fittingHeight(width: CGFloat) -> CGFloat {
        systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    private static func titleText(_ text: String) -> NSAttributedString {
        let attributed = NSMutableAttributedString(attributedString: SettingsStyle.attributedText(
            text, font: SettingsStyle.font(32, bold: true), color: SettingsStyle.Color.text, lineHeight: 40
        ))
        attributed.addAttribute(.kern, value: -0.5, range: NSRange(location: 0, length: attributed.length))
        return attributed
    }

    private func makeTitleRow() {
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.accessibilityTraits = .header
        let row = UIView()
        row.addSubview(titleLabel)
        titleLabel.snp.makeConstraints { $0.edges.equalToSuperview() }
        row.snp.makeConstraints { $0.height.equalTo(40) }
        pinnedStack.addArrangedSubview(row)
    }

    /// Android SubwayLegend: a 6 dot, 6 gap and the line name in 13/18 bold, items 12 apart, 16 above.
    private func makeLegend() {
        legendStack.axis = .horizontal
        legendStack.alignment = .center
        legendStack.spacing = 12
        legendStack.isLayoutMarginsRelativeArrangement = true
        legendStack.layoutMargins = UIEdgeInsets(top: 16, left: 0, bottom: 0, right: 0)
        for line in [SubwayLine.line4, .suin] {
            let dot = UIView()
            dot.backgroundColor = SubwayTimetableHourBlockCell.dotColor(line)
            dot.layer.cornerRadius = 3
            dot.snp.makeConstraints { $0.size.equalTo(6) }
            dot.isAccessibilityElement = false
            let label = UILabel()
            label.attributedText = SettingsStyle.attributedText(
                SubwayDisplayLogic.routeLine(line).name, font: SettingsStyle.font(13, bold: true),
                color: SettingsStyle.Color.text, lineHeight: 18
            )
            let item = UIStackView(arrangedSubviews: [dot, label])
            item.axis = .horizontal
            item.alignment = .center
            item.spacing = 6
            legendStack.addArrangedSubview(item)
        }
        legendStack.addArrangedSubview(UIView())
    }

    /// Android SubwayFoldButton: centred, 16 above, at least 44 high, 20 side padding, titleSmall link + chevron down.
    private func makeFoldButton() {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: "chevron.down")?.applyingSymbolConfiguration(
            UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        )
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 4
        configuration.baseForegroundColor = SettingsStyle.Color.link
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)
        configuration.background.cornerRadius = 22
        foldButton.configuration = configuration
        foldButton.accessibilityIdentifier = "subway.timetable.fold"
        foldButton.addTarget(self, action: #selector(expand), for: .touchUpInside)
        foldContainer.addSubview(foldButton)
        foldButton.snp.makeConstraints { make in
            // 16 above in Android; the pinned segment already leaves 10 below it.
            make.top.equalToSuperview().inset(6)
            make.bottom.centerX.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview()
            make.height.greaterThanOrEqualTo(44)
        }
    }

    private func spacer(_ height: CGFloat) -> UIView {
        let view = UIView()
        view.snp.makeConstraints { $0.height.equalTo(height) }
        return view
    }

    @objc
    private func expand() {
        onExpand?()
    }
}

/// Android SubwayTimetableSkeleton: five hour blocks 16 apart, 16 above; each a 44 × 20 hour bar (16 down)
/// and four 52-high radius-12 cells, pulsing.
final class SubwayTimetableSkeletonView: UIView {
    private var bars: [UIView] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = false
        accessibilityIdentifier = "subway.timetable.skeleton"
        let blocks = UIStackView()
        blocks.axis = .vertical
        blocks.spacing = 16
        addSubview(blocks)
        blocks.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 16, left: 0, bottom: 0, right: 0)) }
        for _ in 0 ..< 5 {
            let row = UIView()
            let hour = bar(radius: 6)
            row.addSubview(hour)
            hour.snp.makeConstraints {
                $0.leading.equalToSuperview()
                $0.top.equalToSuperview().inset(16)
                $0.size.equalTo(CGSize(width: 44, height: 20))
            }
            let cells = UIStackView(arrangedSubviews: (0 ..< 4).map { _ in bar(radius: 12) })
            cells.axis = .horizontal
            cells.distribution = .fillEqually
            cells.spacing = 6
            row.addSubview(cells)
            cells.snp.makeConstraints { make in
                make.leading.equalTo(hour.snp.trailing).offset(12)
                make.top.bottom.trailing.equalToSuperview()
                make.height.equalTo(SubwayTimetableHourBlockCell.cellMinHeight)
            }
            blocks.addArrangedSubview(row)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setAnimating(_ animating: Bool) {
        for view in bars {
            view.layer.removeAnimation(forKey: "subway.timetable.skeleton.pulse")
            guard animating else { continue }
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 1
            pulse.toValue = 0.45
            pulse.duration = 0.8
            pulse.autoreverses = true
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            pulse.repeatCount = .infinity
            view.layer.add(pulse, forKey: "subway.timetable.skeleton.pulse")
        }
    }

    private func bar(radius: CGFloat) -> UIView {
        let view = UIView()
        view.backgroundColor = SettingsStyle.Color.segmentBackground
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        bars.append(view)
        return view
    }
}
