//
//  SubwayTitleBadgeLine.swift
//  hyuabot
//
import UIKit

/// A destination with its badges. The last-train badge and the delay badge sit beside the destination; when they do
/// not fit on one line, or at an accessibility text size, the delay badge moves to its own line below so the
/// destination keeps its room (priority: destination > last-train badge > delay badge).
final class SubwayTitleBadgeLine: UIStackView {
    private let destination: UILabel
    private let lastBadge: UIView?
    private let delayBadge: UIView?
    private let titleLine = UIStackView()
    private let delayLine = UIStackView()
    private let gap: CGFloat
    private var delayIsBelow = false

    init(destination: UILabel, lastBadge: UIView?, delayBadge: UIView?, gap: CGFloat = 6) {
        self.destination = destination
        self.lastBadge = lastBadge
        self.delayBadge = delayBadge
        self.gap = gap
        super.init(frame: .zero)
        axis = .vertical
        alignment = .leading
        spacing = 4

        titleLine.axis = .horizontal
        titleLine.alignment = .center
        titleLine.spacing = gap
        titleLine.addArrangedSubview(destination)
        if let lastBadge { titleLine.addArrangedSubview(lastBadge) }
        if let delayBadge { titleLine.addArrangedSubview(delayBadge) }

        delayLine.axis = .horizontal
        delayLine.alignment = .center
        delayLine.isHidden = true

        addArrangedSubview(titleLine)
        addArrangedSubview(delayLine)
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let delayBadge, bounds.width > 0 else { return }
        let wantsBelow = !delayBadge.isHidden && needsWrap(delayBadge)
        guard wantsBelow != delayIsBelow else { return }
        delayIsBelow = wantsBelow
        if wantsBelow {
            delayLine.addArrangedSubview(delayBadge)
        } else {
            titleLine.addArrangedSubview(delayBadge)
        }
        delayLine.isHidden = !wantsBelow
        setNeedsLayout()
    }

    private func needsWrap(_ delayBadge: UIView) -> Bool {
        if traitCollection.preferredContentSizeCategory.isAccessibilityCategory { return true }
        let unbounded = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        var needed = destination.sizeThatFits(unbounded).width + gap + Self.width(of: delayBadge)
        if let lastBadge, !lastBadge.isHidden { needed += gap + Self.width(of: lastBadge) }
        return needed > bounds.width + 0.5
    }

    private static func width(of badge: UIView) -> CGFloat {
        badge.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width
    }
}
