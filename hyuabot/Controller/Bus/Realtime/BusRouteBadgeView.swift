//
//  BusRouteBadgeView.swift
//  hyuabot
//

import SnapKit
import UIKit

final class BusRouteBadgeView: UIView {
    /// `capsule` is the Android route badge (BusCommon.kt BusRouteBadge): a full pill, min 22 × 22,
    /// 7 side padding (6 for names of 4+ characters), 12 bold tnum, filled #00875A / #E60012.
    /// `regular` (the full timetable title) uses the same fill at 24 tall.
    enum Size { case regular, shuttle, capsule }

    private let size: Size
    private let label = UILabel()
    private var labelInsets: Constraint?

    init(size: Size) {
        self.size = size
        super.init(frame: .zero)
        isAccessibilityElement = false
        label.textAlignment = .center
        label.adjustsFontForContentSizeCategory = true
        addSubview(label)
        label.snp.makeConstraints { make in
            make.centerY.equalToSuperview()
            labelInsets = make.leading.trailing.equalToSuperview().inset(horizontalPadding).constraint
        }
        snp.makeConstraints { make in
            make.height.equalTo(height)
            make.width.greaterThanOrEqualTo(minimumWidth)
        }
        layer.cornerRadius = cornerRadius
        if size == .shuttle { layer.cornerCurve = .continuous }
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: max(minimumWidth, label.intrinsicContentSize.width + 2 * horizontalPadding), height: height)
    }

    func configure(route: String) {
        label.attributedText = NSAttributedString(string: route, attributes: [.kern: -0.2])
        label.font = SettingsStyle.monospacedDigitFont(fontSize, bold: true)
        label.textColor = .white
        // The filled badge colours keep white text readable in light and dark mode.
        backgroundColor = SettingsStyle.Android.busBadgeFill(routeName: route)
        if size == .capsule {
            capsulePadding = route.count >= 4 ? 6 : 7
            labelInsets?.update(inset: horizontalPadding)
        }
        invalidateIntrinsicContentSize()
    }

    func configure(text: String, fill: UIColor) {
        label.attributedText = NSAttributedString(string: text, attributes: [.kern: -0.2])
        label.font = SettingsStyle.monospacedDigitFont(fontSize, bold: true)
        label.textColor = .white
        backgroundColor = fill
        invalidateIntrinsicContentSize()
    }

    static func shuttleFill(for kind: ShuttleDisplayLogic.RouteChipKind) -> UIColor {
        switch kind {
        case .direct: SettingsStyle.Color.shuttleRouteDirect
        case .circular: SettingsStyle.Color.shuttleRouteCircular
        case .jungang: SettingsStyle.Color.shuttleRouteJungang
        case .terminal: SettingsStyle.Color.shuttleRouteTerminal
        case .fallback: SettingsStyle.Color.shuttleRouteFallback
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var capsulePadding: CGFloat = 7
    private var height: CGFloat {
        switch size {
        case .regular: 24
        case .capsule: 22
        case .shuttle: 20
        }
    }
    private var minimumWidth: CGFloat {
        switch size {
        case .regular: 24
        case .shuttle: 44
        case .capsule: 22
        }
    }
    private var horizontalPadding: CGFloat {
        switch size {
        case .regular: 8
        case .shuttle: 6
        case .capsule: capsulePadding
        }
    }
    private var cornerRadius: CGFloat {
        switch size {
        case .regular: 12
        case .capsule: 11
        case .shuttle: 6
        }
    }
    private var fontSize: CGFloat { size == .regular ? 13 : 12 }
}
