//
//  MapSheetCells.swift
//  hyuabot
//

import SnapKit
import UIKit

/// The 32pt rounded tile in front of a sheet row (Android `RowTile`): brand tint, or brand fill when selected.
final class MapRowTileView: UIView {
    enum Glyph {
        case building
        case door

        var symbol: String { self == .building ? "building.2" : "door.left.hand.closed" }
    }

    private let iconView = UIImageView()
    private let side: CGFloat
    private let iconSize: CGFloat

    init(side: CGFloat = 32, cornerRadius: CGFloat = 9, iconSize: CGFloat = 18) {
        self.side = side
        self.iconSize = iconSize
        super.init(frame: .zero)
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        iconView.contentMode = .scaleAspectFit
        addSubview(iconView)
        iconView.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(iconSize) }
        snp.makeConstraints { $0.size.equalTo(side) }
        apply(glyph: .building, selected: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func apply(glyph: Glyph, selected: Bool) {
        let configuration = UIImage.SymbolConfiguration(pointSize: iconSize - 3, weight: .regular)
        iconView.image = UIImage(systemName: glyph.symbol, withConfiguration: configuration)
        backgroundColor = selected ? SettingsStyle.Color.accent : SettingsStyle.Android.brandTint
        iconView.tintColor = selected ? SettingsStyle.Color.onAccent : SettingsStyle.Color.accent
    }
}

/// One building or room row (Android `MapRow`): min 56, 20 leading, a 32 tile, then a 12 gap,
/// a bold 16 title and, for rooms, a 13 building caption. The divider starts at the text column.
final class MapListRowCell: UITableViewCell {
    static let reuseIdentifier = "MapListRowCell"

    private let tile = MapRowTileView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let divider = UIView()
    private var selectedRow = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        backgroundColor = .clear
        selectionStyle = .none
        contentView.addSubview(tile)
        tile.snp.makeConstraints { $0.leading.equalToSuperview().offset(20); $0.centerY.equalToSuperview() }

        titleLabel.font = SettingsStyle.font(16, bold: true)
        titleLabel.textColor = SettingsStyle.Color.text
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.font = SettingsStyle.font(13)
        subtitleLabel.textColor = SettingsStyle.Color.secondaryText
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.lineBreakMode = .byTruncatingTail
        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        contentView.addSubview(textStack)
        textStack.snp.makeConstraints {
            $0.leading.equalTo(tile.snp.trailing).offset(12)
            $0.trailing.equalToSuperview().inset(20)
            $0.top.equalToSuperview().offset(8)
            $0.bottom.equalToSuperview().inset(8)
            $0.height.greaterThanOrEqualTo(40)
        }

        divider.backgroundColor = SettingsStyle.Color.separator
        contentView.addSubview(divider)
        divider.snp.makeConstraints {
            $0.top.equalToSuperview()
            $0.leading.equalTo(textStack)
            $0.trailing.equalToSuperview().inset(20)
            $0.height.equalTo(1)
        }
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    /// What one row shows. `translatesTitle` runs the title through the Korean-to-locale translation (building names).
    struct Content {
        var title: String
        var subtitle: String?
        var glyph: MapRowTileView.Glyph
        var selected = false
        var showsDivider: Bool
        var accessibilityLabel: String
        var translatesTitle: Bool
    }

    func configure(_ content: Content) {
        if content.translatesTitle { titleLabel.setKoreanTranslatedText(content.title) } else { titleLabel.text = content.title }
        subtitleLabel.isHidden = content.subtitle == nil
        subtitleLabel.setKoreanTranslatedText(content.subtitle)
        tile.apply(glyph: content.glyph, selected: content.selected)
        selectedRow = content.selected
        contentView.backgroundColor = content.selected ? SettingsStyle.Android.brandTint : .clear
        divider.isHidden = !content.showsDivider
        accessibilityLabel = content.accessibilityLabel
        accessibilityTraits = content.selected ? [.button, .selected] : .button
    }

    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        guard !selectedRow else { return }
        contentView.backgroundColor = highlighted ? SettingsStyle.Color.segmentBackground : .clear
    }
}

/// List header (Android `MapSectionHeader`): title on the left, "N곳" on the right, 8 (or 16) above and 6 below.
final class MapSectionHeaderCell: UITableViewCell {
    static let reuseIdentifier = "MapSectionHeaderCell"

    private let titleLabel = UILabel()
    private let countLabel = UILabel()
    private var topConstraint: Constraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        titleLabel.font = SettingsStyle.font(13, bold: true)
        titleLabel.textColor = SettingsStyle.Color.secondaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        countLabel.font = SettingsStyle.monospacedDigitFont(13, bold: true)
        countLabel.textColor = SettingsStyle.Color.secondaryText
        countLabel.adjustsFontForContentSizeCategory = true
        countLabel.setContentHuggingPriority(.required, for: .horizontal)
        countLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        contentView.addSubview(titleLabel)
        contentView.addSubview(countLabel)
        titleLabel.snp.makeConstraints {
            topConstraint = $0.top.equalToSuperview().offset(8).constraint
            $0.bottom.equalToSuperview().inset(6)
            $0.leading.equalToSuperview().inset(20)
        }
        countLabel.snp.makeConstraints {
            $0.firstBaseline.equalTo(titleLabel)
            $0.leading.greaterThanOrEqualTo(titleLabel.snp.trailing).offset(8)
            $0.trailing.equalToSuperview().inset(20)
        }
        isAccessibilityElement = true
        accessibilityTraits = .header
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(title: String, count: Int?, topPadding: CGFloat) {
        titleLabel.text = title
        countLabel.text = count.map { String(format: String(localized: "map.c.count"), $0) }
        countLabel.isHidden = count == nil
        topConstraint?.update(offset: topPadding)
        accessibilityLabel = [title, countLabel.text].compactMap { $0 }.joined(separator: ", ")
    }
}

/// Header of the recent searches shown for an empty query: the title on the left, "Clear all" on the right.
final class MapRecentsHeaderCell: UITableViewCell {
    static let reuseIdentifier = "MapRecentsHeaderCell"

    let clearButton = UIButton(type: .system)
    var onClear: (() -> Void)?
    private let titleLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        titleLabel.text = String(localized: "map.recent.title")
        titleLabel.font = SettingsStyle.font(13, bold: true)
        titleLabel.textColor = SettingsStyle.Color.secondaryText
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "map.recent.clear"),
            attributes: AttributeContainer([.font: SettingsStyle.font(13, bold: true)])
        )
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        clearButton.configuration = config
        clearButton.accessibilityIdentifier = "map.recents_clear"
        clearButton.setContentHuggingPriority(.required, for: .horizontal)
        clearButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        clearButton.addAction(UIAction { [weak self] _ in self?.onClear?() }, for: .touchUpInside)
        contentView.addSubview(titleLabel)
        contentView.addSubview(clearButton)
        titleLabel.snp.makeConstraints {
            $0.top.equalToSuperview().offset(16)
            $0.bottom.equalToSuperview().inset(6)
            $0.leading.equalToSuperview().inset(20)
        }
        // The button's own 12pt inset reaches into the 20pt margin, like the search row's cancel button.
        clearButton.snp.makeConstraints {
            $0.centerY.equalTo(titleLabel)
            $0.leading.greaterThanOrEqualTo(titleLabel.snp.trailing).offset(8)
            $0.trailing.equalToSuperview().inset(8)
            $0.height.greaterThanOrEqualTo(HYUMetrics.Layout.headerButtonHitHeight)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
