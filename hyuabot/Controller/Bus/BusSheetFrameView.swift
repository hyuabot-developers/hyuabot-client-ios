//
//  BusSheetFrameView.swift
//  hyuabot
//
//  Android BusCommon.kt BusSheet: a 56 header with the title at 22/28 bold and a plain X (24 icon, 48 tap area),
//  then a scrolling body padded 20 left/right, 4 top and 34 bottom. A headerless frame starts the body under the grabber.
//

import SnapKit
import UIKit

final class BusSheetFrameView: UIView {
    let contentStack = UIStackView()
    let scrollView = UIScrollView()
    let titleLabel = UILabel()
    /// Same small filled-circle close as HYUSheet / quick settings (was a large thin xmark).
    let closeButton = HYUSheetCloseButton()
    private let header = UIView()
    private var headerLeading: Constraint?
    private var headerTrailing: Constraint?

    /// Top padding of a headerless body: clears the sheet grabber.
    private static let headerlessTopInset: CGFloat = 20

    convenience init(title: String, titleIdentifier: String, closeIdentifier: String) {
        self.init(showsHeader: true)
        titleLabel.accessibilityIdentifier = titleIdentifier
        titleLabel.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(22, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 28, lineBreakMode: .byTruncatingTail
        )
        closeButton.accessibilityIdentifier = closeIdentifier
    }

    /// `showsHeader` false: no title or close button (the sheet closes by its grabber and swipe).
    init(showsHeader: Bool) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.busSheetBackground
        contentStack.axis = .vertical
        contentStack.isLayoutMarginsRelativeArrangement = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = false
        addSubview(scrollView)
        scrollView.addSubview(contentStack)
        contentStack.snp.makeConstraints { make in
            make.edges.equalTo(scrollView.contentLayoutGuide)
            make.width.equalTo(scrollView.frameLayoutGuide)
        }
        guard showsHeader else {
            contentStack.directionalLayoutMargins = NSDirectionalEdgeInsets(
                top: Self.headerlessTopInset, leading: 20, bottom: 34, trailing: 20
            )
            scrollView.snp.makeConstraints { make in
                make.top.equalTo(safeAreaLayoutGuide.snp.top)
                make.leading.trailing.bottom.equalToSuperview()
            }
            return
        }
        contentStack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 4, leading: 20, bottom: 34, trailing: 20)
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        [titleLabel, closeButton].forEach(header.addSubview)
        addSubview(header)
        header.snp.makeConstraints { make in
            make.top.equalTo(safeAreaLayoutGuide.snp.top).offset(10)
            headerLeading = make.leading.equalToSuperview().constraint
            headerTrailing = make.trailing.equalToSuperview().constraint
            make.height.greaterThanOrEqualTo(56)
            make.height.equalTo(56).priority(.high)
        }
        titleLabel.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(20)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(4)
            make.trailing.lessThanOrEqualTo(closeButton.snp.leading).offset(-4)
        }
        closeButton.snp.makeConstraints { make in
            // 48pt hit box around a 30pt circle: circle edge 16pt from the sheet edge, as in HYUSheetView.
            make.trailing.equalToSuperview().inset(7)
            make.centerY.equalToSuperview()
            make.size.equalTo(48)
        }
        scrollView.snp.makeConstraints { make in
            make.top.equalTo(header.snp.bottom)
            make.leading.trailing.bottom.equalToSuperview()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Same as HYUSheetView: on the Duo cover display keep the header and body clear of the system strip.
        let width = window?.bounds.width ?? bounds.width
        let wide = DuoLayout.isWide(width: width, idiom: traitCollection.userInterfaceIdiom)
        if contentStack.insetsLayoutMarginsFromSafeArea == wide {
            contentStack.insetsLayoutMarginsFromSafeArea = !wide
        }
        headerLeading?.update(inset: wide ? 0 : safeAreaInsets.left)
        headerTrailing?.update(inset: wide ? 0 : safeAreaInsets.right)
    }
}
