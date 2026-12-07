//
//  ShuttleFlagView.swift
//  hyuabot
//
//  Android ShuttleComponents.kt ShuttleFlag: a pill at least 22 high, radius 11, 8 side padding,
//  an optional 12 icon 4 before the text, and the text in labelMedium bold (12/16).
//

import SnapKit
import UIKit

final class ShuttleFlagView: UIView {
    static let height: CGFloat = 22

    private let label = UILabel()
    private let iconView = UIImageView()

    /// `truncates` lets the text tail-truncate inside a narrower container (the hero columns);
    /// rows keep the default, where the flag always shows its full text.
    init(text: String, fill: UIColor, ink: UIColor, systemImage: String? = nil, truncates: Bool = false) {
        super.init(frame: .zero)
        backgroundColor = fill
        layer.cornerRadius = Self.height / 2
        layer.cornerCurve = .continuous
        isAccessibilityElement = false
        label.attributedText = SettingsStyle.attributedText(
            text, font: SettingsStyle.font(12, bold: true), color: ink, lineHeight: 16,
            lineBreakMode: truncates ? .byTruncatingTail : .byWordWrapping
        )
        label.numberOfLines = 1
        iconView.image = systemImage.flatMap {
            UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .bold))
        }
        iconView.tintColor = ink
        iconView.contentMode = .scaleAspectFit
        iconView.isHidden = systemImage == nil
        let stack = UIStackView(arrangedSubviews: [iconView, label])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 4
        addSubview(stack)
        iconView.snp.makeConstraints { $0.size.equalTo(12) }
        stack.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(8)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview()
            make.bottom.lessThanOrEqualToSuperview()
        }
        snp.makeConstraints { make in
            // 999 so a flag inside a hidden stack view collapses without a constraint conflict.
            make.height.greaterThanOrEqualTo(Self.height).priority(999)
            make.height.equalTo(Self.height).priority(.high)
        }
        label.setContentCompressionResistancePriority(truncates ? .defaultHigh : .required, for: .horizontal)
        setContentHuggingPriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
