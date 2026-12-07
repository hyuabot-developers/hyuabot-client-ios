//
//  SubwayLineBadgeView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Android SubwayBadge: a capsule at least 22 high and wide; one character has no side padding, longer labels 6.
/// Line 4 is white on #0078A8, Suin is #3D2A00 on #FABE00 (same in light and dark).
final class SubwayLineBadgeView: UIView {
    enum Size { case regular, large }

    private let size: Size
    private let label = UILabel()
    private var widthConstraint: Constraint!
    private var heightConstraint: Constraint!

    private var side: CGFloat { size == .regular ? 22 : 28 }

    init(size: Size) {
        self.size = size
        super.init(frame: .zero)
        isAccessibilityElement = false
        label.textAlignment = .center
        addSubview(label)
        label.snp.makeConstraints { make in
            make.center.equalToSuperview()
        }
        snp.makeConstraints { make in
            heightConstraint = make.height.equalTo(side).constraint
            widthConstraint = make.width.equalTo(side).constraint
        }
        layer.cornerRadius = side / 2
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func fill(_ route: SubwayRouteLine) -> UIColor {
        route == .line4 ? SettingsStyle.Android.line4Surface : SettingsStyle.Android.suin
    }

    static func ink(_ route: SubwayRouteLine) -> UIColor {
        route == .line4 ? .white : SettingsStyle.Android.suinSurface
    }

    func configure(_ badge: SubwaySectionBadge) {
        guard case let .line(route) = badge else { return }
        configure(text: route.badgeText, fill: Self.fill(route), ink: Self.ink(route))
    }

    /// Hero variant: the palette inverts the badge (white on Line 4 blue, yellow on Suin brown).
    func configure(text: String, fill: UIColor, ink: UIColor) {
        label.attributedText = NSAttributedString(string: text, attributes: [
            .kern: 0,
            .font: SettingsStyle.font(size == .regular ? 12 : 13, bold: true),
            .foregroundColor: ink
        ])
        backgroundColor = fill
        let inset: CGFloat = text.count > 1 ? (size == .regular ? 6 : 8) : 0
        let badgeWidth: CGFloat = text.count > 1 ? max(side, label.intrinsicContentSize.width + inset * 2) : side
        widthConstraint.update(offset: badgeWidth)
        heightConstraint.update(offset: side)
        label.snp.remakeConstraints { make in
            make.center.equalToSuperview()
        }
    }
}

/// Android SubwayTransferIcon (34 × 12): boarding-line dot and line, the transfer ring, then the other line.
final class SubwayTransferIconView: UIView {
    var colors: (from: UIColor, to: UIColor) = (SettingsStyle.Android.line4, SettingsStyle.Android.suin) {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isAccessibilityElement = false
        contentMode = .redraw
        snp.makeConstraints { $0.width.equalTo(34); $0.height.equalTo(12) }
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.setNeedsDisplay()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let midY: CGFloat = 6
        context.setLineWidth(2)
        context.setStrokeColor(colors.from.cgColor)
        context.move(to: CGPoint(x: 4, y: midY)); context.addLine(to: CGPoint(x: 14, y: midY)); context.strokePath()
        context.setStrokeColor(colors.to.cgColor)
        context.move(to: CGPoint(x: 20, y: midY)); context.addLine(to: CGPoint(x: 30, y: midY)); context.strokePath()
        context.setFillColor(colors.from.cgColor)
        context.fillEllipse(in: CGRect(x: 0.5, y: midY - 3.5, width: 7, height: 7))
        context.setFillColor(colors.to.cgColor)
        context.fillEllipse(in: CGRect(x: 26.5, y: midY - 3.5, width: 7, height: 7))
        // Ring: card fill (radius 6) with a 2-wide secondary-text stroke at radius 5.
        context.setFillColor(SettingsStyle.Color.card.resolvedColor(with: traitCollection).cgColor)
        context.fillEllipse(in: CGRect(x: 11, y: 0, width: 12, height: 12))
        context.setStrokeColor(SettingsStyle.Color.secondaryText.resolvedColor(with: traitCollection).cgColor)
        context.strokeEllipse(in: CGRect(x: 12, y: 1, width: 10, height: 10))
    }
}
