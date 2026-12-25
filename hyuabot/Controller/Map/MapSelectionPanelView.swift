//
//  MapSelectionPanelView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Replaces the sheet list while a building or room is selected (Android `MapSelectionBlock`).
/// Header: 40 tile, a 17 bold title (up to 2 lines), a 13 caption for rooms only, and a close button.
/// Actions: the guide button alone for a building; "Show all buildings" plus the guide button for a room.
final class MapSelectionPanelView: UIView {
    struct Content: Equatable {
        let title: String
        /// The building name for a room; nil for a building.
        let caption: String?
        let isRoom: Bool
        let hasGuide: Bool
    }

    let primaryButton = UIButton(type: .system)
    let showAllButton = UIButton(type: .system)
    let closeButton = UIButton(type: .system)
    var onClose: (() -> Void)?
    var onShowAll: (() -> Void)?
    var onOpenGuide: (() -> Void)?

    private let tile = MapRowTileView(side: 40, cornerRadius: 10, iconSize: 22)
    private let titleLabel = UILabel()
    private let captionLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func apply(_ content: Content) {
        if content.isRoom { titleLabel.text = content.title } else { titleLabel.setKoreanTranslatedText(content.title) }
        captionLabel.isHidden = content.caption == nil
        captionLabel.setKoreanTranslatedText(content.caption)
        tile.apply(glyph: content.isRoom ? .door : .building, selected: false)
        showAllButton.isHidden = !content.isRoom
        closeButton.accessibilityLabel = String(localized: content.isRoom ? "map.building.show_all" : "map.building.deselect")
        primaryButton.isEnabled = content.hasGuide
    }

    private func configure() {
        accessibilityIdentifier = "map.selection_panel"
        titleLabel.font = SettingsStyle.monospacedDigitFont(17, bold: true)
        titleLabel.textColor = SettingsStyle.Color.text
        titleLabel.numberOfLines = 2
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        captionLabel.font = SettingsStyle.font(13)
        captionLabel.textColor = SettingsStyle.Color.secondaryText
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.lineBreakMode = .byTruncatingTail

        let textStack = UIStackView(arrangedSubviews: [titleLabel, captionLabel])
        textStack.axis = .vertical
        textStack.spacing = 2

        // Same small filled-circle close as the sheets: 30pt circle inside the 48pt hit box.
        var closeConfig = UIButton.Configuration.plain()
        closeConfig.image = UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold))
        closeConfig.baseForegroundColor = SettingsStyle.Color.secondaryText
        closeConfig.background.backgroundColor = SettingsStyle.Color.segmentBackground
        closeConfig.background.cornerRadius = 15
        closeConfig.background.backgroundInsets = NSDirectionalEdgeInsets(top: 9, leading: 9, bottom: 9, trailing: 9)
        closeConfig.contentInsets = .zero
        closeButton.configuration = closeConfig
        closeButton.accessibilityIdentifier = "map.selection_close"
        closeButton.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)

        let header = UIView()
        [tile, textStack, closeButton].forEach(header.addSubview)
        tile.snp.makeConstraints { $0.leading.equalToSuperview(); $0.centerY.equalTo(textStack); $0.top.greaterThanOrEqualToSuperview() }
        textStack.snp.makeConstraints {
            $0.leading.equalTo(tile.snp.trailing).offset(12)
            $0.trailing.equalTo(closeButton.snp.leading)
            $0.top.greaterThanOrEqualToSuperview()
            $0.bottom.lessThanOrEqualToSuperview()
            $0.centerY.equalToSuperview().priority(.high)
            $0.height.greaterThanOrEqualTo(40)
        }
        // Android pulls the 48pt close button 4 up and 12 into the trailing padding.
        closeButton.snp.makeConstraints {
            $0.size.equalTo(48)
            $0.top.equalToSuperview().offset(-4)
            $0.trailing.equalToSuperview().offset(12)
        }
        header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(40) }

        configureShowAllButton()
        configurePrimaryButton()
        let actions = UIStackView(arrangedSubviews: [showAllButton, primaryButton])
        actions.axis = .horizontal
        actions.alignment = .center
        actions.distribution = .fillEqually
        actions.spacing = 8

        let content = UIStackView(arrangedSubviews: [header, actions])
        content.axis = .vertical
        content.spacing = 16
        addSubview(content)
        content.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    private func configureShowAllButton() {
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "map.building.show_all"),
            attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        config.titleLineBreakMode = .byTruncatingTail
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12)
        config.background.cornerRadius = 22
        config.background.strokeWidth = 1
        config.background.strokeColor = SettingsStyle.Android.outline
        config.cornerStyle = .fixed
        showAllButton.configuration = config
        showAllButton.accessibilityIdentifier = "map.show_all"
        showAllButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        showAllButton.addAction(UIAction { [weak self] _ in self?.onShowAll?() }, for: .touchUpInside)
    }

    private func configurePrimaryButton() {
        var config = UIButton.Configuration.filled()
        config.attributedTitle = AttributedString(
            String(localized: "map.building.open_guide"),
            attributes: AttributeContainer([.font: SettingsStyle.font(15, bold: true)])
        )
        config.titleLineBreakMode = .byTruncatingTail
        config.image = UIImage(systemName: "doc.text", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular))
        config.imagePadding = 8
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        config.background.cornerRadius = 22
        config.cornerStyle = .fixed
        primaryButton.configuration = config
        primaryButton.accessibilityIdentifier = "map.open_guide"
        primaryButton.configurationUpdateHandler = { button in
            button.configuration?.baseBackgroundColor = button.isEnabled ? SettingsStyle.Color.accent : SettingsStyle.Android.outlineVariant
            button.configuration?.baseForegroundColor = button.isEnabled ? SettingsStyle.Color.onAccent : SettingsStyle.Color.secondaryText
        }
        primaryButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        primaryButton.addAction(UIAction { [weak self] _ in self?.onOpenGuide?() }, for: .touchUpInside)
    }
}
