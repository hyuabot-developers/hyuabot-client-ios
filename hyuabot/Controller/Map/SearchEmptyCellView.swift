//
//  SearchEmptyCellView.swift
//  hyuabot
//

import SnapKit
import UIKit

class SearchEmptyCellView: UITableViewCell {
    static let reuseIdentifier = "SearchEmptyCellView"
    private let stateView = StateView(sourceScreen: .map)
    private let mapEmptyView = UIView()
    private let emptyStack = UIStackView()
    private let mascotView = MascotImageView(.empty)
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let actionButton = UIButton(type: .system)
    // Only the visible view may set the cell height; a hidden view keeps its old, possibly shorter, content.
    private var stateBottom: Constraint?
    private var mapEmptyBottom: Constraint?

    func configure(_ content: StateContent) {
        stateView.isHidden = false
        mapEmptyView.isHidden = true
        mapEmptyBottom?.deactivate()
        stateBottom?.activate()
        stateView.apply(content)
    }

    /// Runs the message button: Clear for no results, Search again after a failure.
    var onAction: (() -> Void)?

    /// No results (Android `map_empty_*`): empty mascot, title, body with the query, and a Clear button.
    func configure(keyword: String) {
        let title = String(localized: "map.c.empty_title")
        let message = String(format: String(localized: "map.c.empty_body"), keyword)
        configureMapEmpty(illustration: .empty, title: title, message: message, action: String(localized: "map.search.clear"))
        stateView.apply(.empty(title: title, message: message, action: nil))
    }

    /// Search failed (Android `map_search_failed_*`): error mascot and a Search again button.
    func configureFailure() {
        let title = String(localized: "map.c.failed_title")
        let message = String(localized: "map.c.failed_body")
        configureMapEmpty(illustration: .error, title: title, message: message, action: String(localized: "map.c.failed_action"))
    }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none
        contentView.addSubview(stateView)
        stateView.snp.makeConstraints {
            $0.top.leading.trailing.equalToSuperview()
            $0.bottom.lessThanOrEqualToSuperview()
            stateBottom = $0.bottom.equalToSuperview().constraint
        }
        stateView.apply(.empty(message: String(localized: "map.search.empty")))

        mapEmptyView.isHidden = true
        contentView.addSubview(mapEmptyView)
        mapEmptyView.snp.makeConstraints {
            $0.top.equalToSuperview().offset(40)
            $0.leading.trailing.equalToSuperview().inset(32)
            $0.bottom.lessThanOrEqualToSuperview().inset(24)
            mapEmptyBottom = $0.bottom.equalToSuperview().inset(24).constraint
        }
        mapEmptyBottom?.deactivate()
        emptyStack.axis = .vertical
        emptyStack.alignment = .center
        emptyStack.spacing = 12
        mapEmptyView.addSubview(emptyStack)
        emptyStack.snp.makeConstraints { $0.edges.equalToSuperview() }

        emptyStack.addArrangedSubview(mascotView)
        emptyStack.setCustomSpacing(16, after: mascotView)

        [titleLabel, messageLabel].forEach { $0.adjustsFontForContentSizeCategory = true; $0.numberOfLines = 0; $0.textAlignment = .center }
        titleLabel.font = SettingsStyle.font(17, bold: true)
        titleLabel.textColor = SettingsStyle.Color.text
        messageLabel.font = SettingsStyle.font(15)
        messageLabel.textColor = SettingsStyle.Color.secondaryText
        let textStack = UIStackView(arrangedSubviews: [titleLabel, messageLabel])
        textStack.axis = .vertical
        textStack.alignment = .center
        textStack.spacing = 8
        emptyStack.addArrangedSubview(textStack)
        textStack.snp.makeConstraints { $0.leading.trailing.equalToSuperview() }
        emptyStack.setCustomSpacing(24, after: textStack)
        configureActionButton()
        emptyStack.addArrangedSubview(actionButton)
    }

    /// Outlined 40pt capsule, primary label (Android `MessageBlock` action).
    private func configureActionButton() {
        var config = UIButton.Configuration.plain()
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 24, bottom: 10, trailing: 24)
        config.background.cornerRadius = 20
        config.background.strokeWidth = 1
        config.background.strokeColor = SettingsStyle.Android.outline
        config.cornerStyle = .fixed
        actionButton.configuration = config
        actionButton.accessibilityIdentifier = "map.search_message_action"
        actionButton.isHidden = true
        actionButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(40) }
        actionButton.addAction(UIAction { [weak self] _ in self?.onAction?() }, for: .touchUpInside)
    }

    private func configureMapEmpty(illustration: StateIllustration, title: String, message: String, action: String? = nil) {
        mascotView.illustration = illustration
        titleLabel.attributedText = attributed(title, font: titleLabel.font, lineSpacing: 0)
        messageLabel.attributedText = attributed(message, font: messageLabel.font, lineSpacing: 3)
        actionButton.isHidden = action == nil
        if let action {
            actionButton.configuration?.attributedTitle = AttributedString(
                action,
                attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
            )
        }
        mapEmptyView.isAccessibilityElement = false
        titleLabel.accessibilityTraits = .header
        mapEmptyView.isHidden = false
        stateView.isHidden = true
        stateBottom?.deactivate()
        mapEmptyBottom?.activate()
    }

    private func attributed(_ text: String, font: UIFont, lineSpacing: CGFloat) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = lineSpacing
        return NSAttributedString(string: text, attributes: [.font: font, .paragraphStyle: paragraph])
    }
}
