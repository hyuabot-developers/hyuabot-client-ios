//
//  CafeteriaReportFAB.swift
//  hyuabot
//
//  Round report button in the cafeteria screen's corner, in the place and size of the other tabs' refresh FAB.
//  When nothing can be reported it stays tappable but greyed, and a tap shows a tooltip saying why
//  (VoiceOver users hear it as the button's value and as an announcement).
//

import SnapKit
import UIKit

final class CafeteriaReportFAB: UIControl {
    private static let tooltipDuration: TimeInterval = 2.5

    /// Why the button can't report now; nil when it opens the report sheet.
    var unavailableReason: String? {
        didSet {
            guard unavailableReason != oldValue else { return }
            applyColors()
            accessibilityValue = unavailableReason
            accessibilityHint = unavailableReason == nil ? String(localized: "cafeteria.report.fab.hint") : nil
            if unavailableReason == nil { hideTooltip() }
        }
    }

    var onTap: (() -> Void)?

    private let tone = SettingsStyle.Android.brandTone
    private let iconView = UIImageView()
    private weak var tooltip: UIView?

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: RefreshFAB.size, height: RefreshFAB.size))
        layer.cornerRadius = RefreshFAB.size / 2
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 3)
        iconView.image = UIImage(
            systemName: "exclamationmark.bubble.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        )
        iconView.contentMode = .center
        iconView.isUserInteractionEnabled = false
        addSubview(iconView)
        iconView.snp.makeConstraints { $0.edges.equalToSuperview() }
        snp.makeConstraints { $0.size.equalTo(RefreshFAB.size) }
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = String(localized: "cafeteria.report.fab")
        accessibilityHint = String(localized: "cafeteria.report.fab.hint")
        accessibilityIdentifier = "cafeteria.report.fab"
        largeContentTitle = accessibilityLabel
        largeContentImage = iconView.image
        showsLargeContentViewer = true
        addInteraction(UILargeContentViewerInteraction())
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        applyColors()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.8 : 1 }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(ovalIn: bounds).cgPath
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyColors()
    }

    /// Shows `text` above the button for a moment, replacing a tooltip already showing.
    func showTooltip(_ text: String) {
        hideTooltip()
        guard let host = superview else { return }
        let bubble = CafeteriaTooltipView(text: text)
        bubble.accessibilityIdentifier = "cafeteria.report.tooltip"
        host.addSubview(bubble)
        bubble.snp.makeConstraints { make in
            make.bottom.equalTo(snp.top).offset(-10)
            make.trailing.equalTo(snp.trailing)
            make.leading.greaterThanOrEqualTo(host.safeAreaLayoutGuide).offset(RefreshFAB.margin)
            make.width.lessThanOrEqualTo(260)
        }
        tooltip = bubble
        bubble.alpha = 0
        UIView.animate(withDuration: 0.18) { bubble.alpha = 1 }
        UIAccessibility.post(notification: .announcement, argument: text)
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.tooltipDuration) { [weak self, weak bubble] in
            guard let bubble, self?.tooltip === bubble else { return }
            self?.hideTooltip()
        }
    }

    func hideTooltip() {
        guard let bubble = tooltip else { return }
        tooltip = nil
        UIView.animate(withDuration: 0.18, animations: { bubble.alpha = 0 }, completion: { _ in bubble.removeFromSuperview() })
    }

    @objc
    private func tapped() {
        onTap?()
    }

    private func applyColors() {
        let available = unavailableReason == nil
        // A solid mid-grey keeps the disabled button visible against the page in light and dark mode.
        backgroundColor = available ? tone.selected : .systemGray2
        iconView.tintColor = available ? tone.onSelected : .white
        layer.shadowOpacity = 0.18
    }
}

/// A dark speech bubble whose tail points down to the right edge, at the button below it.
private final class CafeteriaTooltipView: UIView {
    private static let tailSize = CGSize(width: 14, height: 7)
    private static let tailInset = RefreshFAB.size / 2
    private let label = UILabel()
    private let tail = CAShapeLayer()

    init(text: String) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        // The FAB's value and the announcement already speak it.
        isAccessibilityElement = false
        let bubble = UIView()
        bubble.backgroundColor = Self.fill
        bubble.layer.cornerRadius = 10
        addSubview(bubble)
        label.text = text
        label.font = SettingsStyle.font(13, bold: true)
        label.textColor = .systemBackground
        label.numberOfLines = 0
        bubble.addSubview(label)
        bubble.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.bottom.equalToSuperview().inset(Self.tailSize.height)
        }
        label.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 9, left: 12, bottom: 9, right: 12)) }
        layer.addSublayer(tail)
        tail.fillColor = Self.fill.resolvedColor(with: traitCollection).cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static let fill = UIColor.label.withAlphaComponent(0.88)

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = Self.tailSize
        let tipX = bounds.width - Self.tailInset
        let top = bounds.height - size.height
        let path = UIBezierPath()
        path.move(to: CGPoint(x: tipX - size.width / 2, y: top))
        path.addLine(to: CGPoint(x: tipX, y: bounds.height))
        path.addLine(to: CGPoint(x: tipX + size.width / 2, y: top))
        path.close()
        tail.path = path.cgPath
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        tail.fillColor = Self.fill.resolvedColor(with: traitCollection).cgColor
    }
}
