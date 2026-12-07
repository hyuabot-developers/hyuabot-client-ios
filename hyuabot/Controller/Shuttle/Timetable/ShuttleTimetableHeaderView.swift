//
//  ShuttleTimetableHeaderView.swift
//  hyuabot
//
//  Android ShuttleTimetableScreen.kt header: the route button ("기숙사 → 한대앞" in 30/36 bold, then a 28
//  primaryContainer circle with a 16 chevron, gap 8, min 44) that opens the filter, the caption
//  ("학기 중 시간표 · 12/6(일)", bodySmall bold, 2 on top), and the brand capsule day segment
//  ("평일 88회", 17 on top, 50% opacity until the timetable is ready).
//

import SnapKit
import UIKit

@MainActor
final class ShuttleTimetableHeaderView: UIView {
    let routeButton: UIButton = ShuttleTimetableRouteButton(type: .custom)
    let daySegment = HYUCapsuleSegmentView(
        buttonIdentifierPrefix: "shuttle.timetable.day",
        tone: SettingsStyle.Android.brandTone
    )
    var onRouteTap: (() -> Void)?
    var onSelectDay: ((Bool) -> Void)?

    private let stack = UIStackView()
    private let routeLabel = UILabel()
    private let chevronCircle = UIView()
    private let captionLabel = UILabel()
    private var counts: (weekdays: Int?, weekends: Int?) = (nil, nil)
    private var stackInsetConstraints: (leading: Constraint, trailing: Constraint)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Cover display: keep the controls clear of the system strip. The unfolded pane already sits clear of it.
        let width = window?.bounds.width ?? bounds.width
        let wide = DuoLayout.isWide(width: width, idiom: traitCollection.userInterfaceIdiom)
        let insets = wide ? UIEdgeInsets.zero : safeAreaInsets
        stackInsetConstraints?.leading.update(inset: 20 + insets.left)
        stackInsetConstraints?.trailing.update(inset: 20 + insets.right)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        stack.axis = .vertical
        stack.alignment = .fill
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.top.equalToSuperview().inset(4)
            let leading = $0.leading.equalToSuperview().inset(20).constraint
            let trailing = $0.trailing.equalToSuperview().inset(20).constraint
            stackInsetConstraints = (leading, trailing)
            $0.bottom.equalToSuperview()
        }

        setupRouteButton()
        captionLabel.numberOfLines = 0
        captionLabel.isHidden = true

        let routeRow = UIView()
        routeRow.addSubview(routeButton)
        routeButton.snp.makeConstraints { make in
            make.top.bottom.leading.equalToSuperview()
            make.trailing.lessThanOrEqualToSuperview()
        }
        stack.addArrangedSubview(routeRow)
        stack.setCustomSpacing(2, after: routeRow)
        stack.addArrangedSubview(captionLabel)
        stack.setCustomSpacing(17, after: captionLabel)
        stack.addArrangedSubview(daySegment)
        let bottomSpacing = UIView()
        // Scrolled chips clip here, so keep a little air under the pinned day segment.
        bottomSpacing.snp.makeConstraints { $0.height.equalTo(10) }
        stack.addArrangedSubview(bottomSpacing)

        applyCounts(selected: 0)
        daySegment.alpha = 0.5
        daySegment.onSelect = { [weak self] index in
            self?.onSelectDay?(index == 0)
        }
    }

    private func setupRouteButton() {
        routeButton.accessibilityIdentifier = "shuttle.timetable.route"
        routeButton.accessibilityHint = String(localized: "shuttle.timetable.filter")
        routeButton.addTarget(self, action: #selector(routeTapped), for: .touchUpInside)

        routeLabel.numberOfLines = 0
        routeLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        chevronCircle.setContentCompressionResistancePriority(.required, for: .horizontal)
        chevronCircle.backgroundColor = SettingsStyle.Android.primaryContainer
        chevronCircle.layer.cornerRadius = 14
        let chevron = UIImageView(image: UIImage(
            systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        ))
        chevron.tintColor = SettingsStyle.Android.onPrimaryContainer
        chevron.contentMode = .center
        chevronCircle.addSubview(chevron)
        chevron.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.size.equalTo(16)
        }
        chevronCircle.snp.makeConstraints { $0.size.equalTo(28) }

        let content = UIStackView(arrangedSubviews: [routeLabel, chevronCircle])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 8
        content.isUserInteractionEnabled = false
        routeButton.addSubview(content)
        content.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(4)
            make.bottom.lessThanOrEqualToSuperview().inset(4)
        }
        routeButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
    }

    func configure(start: String, end: String, isWeekdays: Bool) {
        let title = String(format: String(localized: "shuttle.c.tt_route"), start, end)
        routeLabel.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(30, bold: true), color: SettingsStyle.Color.text, lineHeight: 36
        )
        routeButton.accessibilityLabel = title
        daySegment.setSelected(isWeekdays ? 0 : 1)
        invalidateIntrinsicContentSize()
    }

    /// Android caption: nil while loading or failed.
    func setCaption(_ caption: String?) {
        captionLabel.attributedText = caption.map {
            SettingsStyle.attributedText(
                $0, font: SettingsStyle.font(13, bold: true), color: SettingsStyle.Color.secondaryText, lineHeight: 18
            )
        }
        captionLabel.isHidden = caption == nil
    }

    /// Trip counts after dedupe ("88회", or "없음" for zero); nil hides the count and dims the segment.
    func setCounts(weekdays: Int?, weekends: Int?) {
        counts = (weekdays, weekends)
        applyCounts(selected: daySegment.selectedIndex)
        daySegment.alpha = weekdays == nil ? 0.5 : 1
    }

    private func applyCounts(selected: Int) {
        func countText(_ count: Int?) -> String? {
            count.map {
                $0 == 0 ? String(localized: "shuttle.c.tt_count_none")
                    : String(format: String(localized: "shuttle.c.tt_count"), $0)
            }
        }
        daySegment.configure(items: [
            .init(title: String(localized: "shuttle.c.tt_weekdays"), count: countText(counts.weekdays)),
            .init(title: String(localized: "shuttle.c.tt_weekends"), count: countText(counts.weekends))
        ], selected: selected)
    }

    func fittingHeight(width: CGFloat) -> CGFloat {
        systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    @objc
    private func routeTapped() {
        onRouteTap?()
    }
}

/// Pill touch area that dims while pressed, like Android's ripple on the route button.
private final class ShuttleTimetableRouteButton: UIButton {
    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.6 : 1 }
    }
}
