//
//  ContactSearchResultCellView.swift
//  hyuabot
//

import SnapKit
import UIKit

final class ContactSearchResultCellView: UITableViewCell {
    static let reuseIdentifier = "ContactSearchResultCellView"

    private let cardView = UIView()
    private let callArea = UIView()
    private let callBadge = UIView()
    private let callIcon = UIImageView(image: UIImage(
        systemName: "phone",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
    ))
    private let titleLabel = UILabel()
    private let phoneLabel = UILabel()
    private let labelStack = UIStackView()
    private let separator = UIView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        buildView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildView()
    }

    func configure(entry: ContactEntry, query: String, isFirst: Bool, isLast: Bool) {
        titleLabel.attributedText = highlighted(
            entry.name,
            range: ContactDirectory.highlightRange(of: query, in: entry.name),
            font: SettingsStyle.font(16, bold: true),
            color: SettingsStyle.Color.text
        )
        phoneLabel.attributedText = highlighted(
            entry.phoneNumber,
            range: ContactDirectory.phoneHighlightRange(of: query, in: entry.phoneNumber),
            font: SettingsStyle.monospacedDigitFont(15),
            color: SettingsStyle.Color.secondaryText
        )
        separator.isHidden = isFirst
        callArea.accessibilityLabel = String(
            format: String(localized: "contact.row.accessibility.%@.%@.%@"),
            entry.department,
            entry.name,
            entry.phoneNumber
        )
    }

    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        cardView.backgroundColor = highlighted ? SettingsStyle.Color.segmentBackground : .clear
    }

    private func buildView() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        isAccessibilityElement = false
        accessibilityElements = [callArea]

        cardView.backgroundColor = .clear
        cardView.clipsToBounds = true
        contentView.addSubview(cardView)
        cardView.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.leading.trailing.equalToSuperview()
            make.height.greaterThanOrEqualTo(64)
        }

        callArea.isAccessibilityElement = true
        callArea.accessibilityTraits = .button
        callArea.accessibilityIdentifier = "contact.row"

        titleLabel.font = SettingsStyle.font(16, bold: true)
        titleLabel.textColor = SettingsStyle.Color.text
        titleLabel.numberOfLines = 0
        titleLabel.lineBreakMode = .byWordWrapping
        titleLabel.lineBreakStrategy = .hangulWordPriority
        titleLabel.adjustsFontForContentSizeCategory = true
        phoneLabel.font = SettingsStyle.monospacedDigitFont(15)
        phoneLabel.textColor = SettingsStyle.Color.secondaryText
        phoneLabel.adjustsFontForContentSizeCategory = true
        labelStack.axis = .vertical
        labelStack.spacing = 3
        labelStack.addArrangedSubview(titleLabel)
        labelStack.addArrangedSubview(phoneLabel)

        callBadge.backgroundColor = SettingsStyle.Color.accentFill
        callBadge.layer.cornerRadius = 20
        callBadge.setContentCompressionResistancePriority(.required, for: .horizontal)
        callBadge.setContentHuggingPriority(.required, for: .horizontal)
        callBadge.addSubview(callIcon)
        callIcon.tintColor = SettingsStyle.Color.link
        callIcon.contentMode = .center

        separator.backgroundColor = SettingsStyle.Color.separator

        cardView.addSubview(callArea)
        cardView.addSubview(separator)
        [labelStack, callBadge].forEach(callArea.addSubview)

        setupConstraints()
    }

    private func setupConstraints() {
        callArea.snp.makeConstraints { make in
            make.leading.equalToSuperview()
            make.trailing.equalToSuperview()
            make.top.bottom.equalToSuperview()
        }
        labelStack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(20)
            make.trailing.equalTo(callBadge.snp.leading).offset(-12)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
        }
        callBadge.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(20)
            make.centerY.equalToSuperview()
            make.size.equalTo(40)
        }
        callIcon.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.size.equalTo(20)
        }
        separator.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(20)
            make.height.equalTo(1 / traitCollection.displayScale)
        }
    }

    private func highlighted(
        _ text: String,
        range: NSRange?,
        font: UIFont,
        color: UIColor
    ) -> NSAttributedString {
        let result = NSMutableAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color]
        )
        if let range {
            result.addAttributes([
                .backgroundColor: SettingsStyle.Color.highlight,
                .foregroundColor: SettingsStyle.Color.highlightText
            ], range: range)
        }
        return result
    }
}
