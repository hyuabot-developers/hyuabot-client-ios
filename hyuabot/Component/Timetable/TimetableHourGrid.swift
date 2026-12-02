//
//  TimetableHourGrid.swift
//  hyuabot
//

import SnapKit
import UIKit

/// One departure tile in a timetable hour block (Android ShuttleHourBlock / bus and subway HourBlock cells):
/// the minute on top and a short caption (route or terminal) below, on a 52pt rounded surface.
struct TimetableGridTile: Equatable {
    enum Surface: Equatable {
        /// The next departure: a solid fill.
        case filled(UIColor)
        /// A past departure shown after unfolding: a 1pt outline and no fill.
        case outlined
        /// Any other departure: the card colour.
        case plain
    }

    struct Dot: Equatable {
        let color: UIColor
        /// A 1.5pt white ring, used on the filled tile.
        let ringed: Bool
    }

    let minute: String
    let caption: String
    let minuteColor: UIColor
    let minuteBold: Bool
    let captionColor: UIColor
    let captionBold: Bool
    let surface: Surface
    let accessibilityLabel: String
    var accessibilityHint: String?
    var dot: Dot?
    var horizontalPadding: CGFloat = 10
    /// Runs the caption through KoreanTextTranslator (station names that arrive in Korean).
    var translatesCaption = false
}

/// One hour row of the timetable grid: the hour column and the departures of that hour.
struct TimetableHourBlock: Equatable {
    let hourText: String
    let hourColor: UIColor
    /// A second line under the hour ("after midnight"), or nil.
    var hourSubtitle: String?
    let accessibilityLabel: String
    let tiles: [TimetableGridTile]
}

enum TimetableHourGrid {
    static let gutter: CGFloat = 20
    static let tileSpacing: CGFloat = 6
    static let hourColumnMinWidth: CGFloat = 44
    static let tileMinHeight: CGFloat = 52

    /// Four columns, or three once the text is about 1.3x larger (Android isLargeFont, fontScale >= 1.3).
    static func columns(for category: UIContentSizeCategory) -> Int {
        category >= .extraExtraExtraLarge ? 3 : 4
    }

    /// Gap above a block: 16 for the first block (4 under the fold button) and 12 below a divider.
    static func topInset(isFirst: Bool, belowFold: Bool) -> CGFloat {
        isFirst ? (belowFold ? 4 : 16) : 12
    }
}

/// A departure tile. It is a control so screens can make tiles tappable (shuttle opens the stop list).
final class TimetableGridTileView: UIControl {
    private let minuteLabel = UILabel()
    private let captionLabel = UILabel()
    private let dotView = UIView()
    private let captionRow = UIStackView()
    private var stackInsets: Constraint?
    private var tile: TimetableGridTile?

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        accessibilityIdentifier = "timetable.grid.tile"
        isAccessibilityElement = true
        let stack = UIStackView(arrangedSubviews: [minuteLabel, captionRow])
        stack.axis = .vertical
        stack.spacing = 1
        stack.alignment = .leading
        stack.isUserInteractionEnabled = false
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.centerY.equalToSuperview()
            $0.top.greaterThanOrEqualToSuperview().inset(6)
            $0.bottom.lessThanOrEqualToSuperview().inset(6)
            stackInsets = $0.leading.trailing.equalToSuperview().inset(10).constraint
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(TimetableHourGrid.tileMinHeight) }
        captionRow.axis = .horizontal
        captionRow.alignment = .center
        captionRow.spacing = 4
        captionRow.addArrangedSubview(dotView)
        captionRow.addArrangedSubview(captionLabel)
        dotView.layer.cornerRadius = 3
        dotView.snp.makeConstraints { $0.size.equalTo(6) }
        minuteLabel.numberOfLines = 1
        captionLabel.numberOfLines = 1
        captionLabel.lineBreakMode = .byTruncatingTail
        captionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.applySurface()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var minuteText: String? { minuteLabel.text }
    var captionText: String? { captionLabel.text }
    var minuteTextColor: UIColor? { minuteLabel.textColor }
    var captionTextColor: UIColor? { captionLabel.textColor }

    func configure(_ tile: TimetableGridTile) {
        self.tile = tile
        stackInsets?.update(inset: tile.horizontalPadding)
        minuteLabel.attributedText = SettingsStyle.attributedText(
            tile.minute,
            font: SettingsStyle.monospacedDigitFont(17, bold: tile.minuteBold),
            color: tile.minuteColor,
            lineHeight: 22
        )
        minuteLabel.textColor = tile.minuteColor
        applyCaption(tile.caption, tile: tile)
        if tile.translatesCaption {
            Task { [weak self] in
                let translated = await KoreanTextTranslator.shared.translate(tile.caption)
                guard let self, self.tile == tile, translated != tile.caption else { return }
                applyCaption(translated, tile: tile)
            }
        }
        dotView.isHidden = tile.dot == nil
        dotView.backgroundColor = tile.dot?.color
        accessibilityLabel = tile.accessibilityLabel
        accessibilityHint = tile.accessibilityHint
        applySurface()
    }

    private func applyCaption(_ text: String, tile: TimetableGridTile) {
        captionLabel.attributedText = SettingsStyle.attributedText(
            text,
            font: SettingsStyle.font(12, bold: tile.captionBold),
            color: tile.captionColor,
            lineHeight: 16,
            lineBreakMode: .byTruncatingTail
        )
        captionLabel.textColor = tile.captionColor
    }

    private func applySurface() {
        guard let tile else { return }
        switch tile.surface {
        case let .filled(color):
            backgroundColor = color
            layer.borderWidth = 0
        case .outlined:
            backgroundColor = .clear
            layer.borderWidth = 1
            layer.borderColor = SettingsStyle.Color.separator.resolvedColor(with: traitCollection).cgColor
        case .plain:
            backgroundColor = SettingsStyle.Color.card
            layer.borderWidth = 0
        }
        if let dot = tile.dot, dot.ringed {
            dotView.layer.borderWidth = 1.5
            dotView.layer.borderColor = UIColor.white.cgColor
        } else {
            dotView.layer.borderWidth = 0
        }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.6 : 1 }
    }
}

/// A table row holding one hour block: the hour column (min 44pt) and the tiles in 4 columns (3 at large text sizes),
/// with a full-width divider above every block but the first.
final class TimetableHourBlockCell: UITableViewCell {
    static let reuseIdentifier = "TimetableHourBlockCell"

    /// Called with the tile index when a tappable tile is pressed.
    var onSelectTile: ((Int) -> Void)?

    private let divider = UIView()
    private let hourLabel = UILabel()
    private let hourSubtitleLabel = UILabel()
    private let hourColumn = UIStackView()
    private let gridStack = UIStackView()
    private var topInset: Constraint?
    private(set) var tileViews: [TimetableGridTileView] = []

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        divider.backgroundColor = SettingsStyle.Color.separator
        contentView.addSubview(divider)
        divider.snp.makeConstraints {
            $0.top.leading.trailing.equalToSuperview()
            $0.height.equalTo(1)
        }
        hourLabel.numberOfLines = 1
        hourLabel.accessibilityTraits = .header
        hourLabel.setContentHuggingPriority(.required, for: .horizontal)
        hourLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        hourSubtitleLabel.numberOfLines = 0
        hourSubtitleLabel.isAccessibilityElement = false
        hourColumn.axis = .vertical
        hourColumn.alignment = .leading
        hourColumn.addArrangedSubview(hourLabel)
        hourColumn.addArrangedSubview(hourSubtitleLabel)
        contentView.addSubview(hourColumn)
        gridStack.axis = .vertical
        gridStack.spacing = TimetableHourGrid.tileSpacing
        contentView.addSubview(gridStack)
        hourColumn.snp.makeConstraints {
            $0.leading.equalToSuperview().inset(TimetableHourGrid.gutter)
            $0.top.equalTo(gridStack).offset(16)
            $0.width.greaterThanOrEqualTo(TimetableHourGrid.hourColumnMinWidth)
            // Stay at the minimum width unless the hour text needs more (Android widthIn(min = 44)).
            $0.width.equalTo(0).priority(.low)
            $0.bottom.lessThanOrEqualToSuperview().inset(12)
        }
        hourColumn.setContentHuggingPriority(.required, for: .horizontal)
        gridStack.snp.makeConstraints {
            topInset = $0.top.equalToSuperview().inset(16).constraint
            $0.leading.equalTo(hourColumn.snp.trailing).offset(12)
            $0.trailing.equalToSuperview().inset(TimetableHourGrid.gutter)
            $0.bottom.equalToSuperview().inset(12)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        onSelectTile = nil
    }

    /// `topInset` overrides the gap above the block (the subway grid pads every block by 12).
    func configure(
        _ block: TimetableHourBlock,
        columns: Int,
        isFirst: Bool,
        belowFold: Bool,
        tappable: Bool,
        topInset: CGFloat? = nil
    ) {
        divider.isHidden = isFirst
        self.topInset?.update(inset: topInset ?? TimetableHourGrid.topInset(isFirst: isFirst, belowFold: belowFold))
        hourLabel.attributedText = SettingsStyle.attributedText(
            block.hourText,
            font: SettingsStyle.monospacedDigitFont(15, bold: true),
            color: block.hourColor,
            lineHeight: 20
        )
        hourLabel.accessibilityLabel = block.accessibilityLabel
        hourSubtitleLabel.isHidden = block.hourSubtitle == nil
        hourSubtitleLabel.attributedText = block.hourSubtitle.map {
            SettingsStyle.attributedText($0, font: SettingsStyle.font(12), color: SettingsStyle.Color.secondaryText, lineHeight: 16)
        }
        gridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        tileViews = block.tiles.enumerated().map { index, tile in
            let view = TimetableGridTileView()
            view.configure(tile)
            view.tag = index
            view.isUserInteractionEnabled = tappable
            if tappable {
                view.accessibilityTraits = .button
                view.addTarget(self, action: #selector(tileTapped(_:)), for: .touchUpInside)
            } else {
                view.accessibilityTraits = .staticText
            }
            return view
        }
        let columns = max(1, columns)
        stride(from: 0, to: tileViews.count, by: columns).forEach { start in
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.alignment = .fill
            row.spacing = TimetableHourGrid.tileSpacing
            let rowTiles = tileViews[start ..< min(start + columns, tileViews.count)]
            rowTiles.forEach { row.addArrangedSubview($0) }
            // Empty slots keep the tiles in the last row at the same width as the rows above.
            (rowTiles.count ..< columns).forEach { _ in row.addArrangedSubview(UIView()) }
            gridStack.addArrangedSubview(row)
        }
        accessibilityElements = [hourLabel] + tileViews
    }

    @objc
    private func tileTapped(_ sender: TimetableGridTileView) {
        onSelectTile?(sender.tag)
    }
}

/// Loading placeholder: five hour blocks of an hour bar and four 52pt tiles (Android TimetableSkeleton).
final class TimetableGridSkeletonView: UIView {
    private var bars: [UIView] = []

    init(hourBarWidth: CGFloat = 32, horizontalInset: CGFloat = TimetableHourGrid.gutter) {
        super.init(frame: .zero)
        isAccessibilityElement = false
        let blocks = UIStackView()
        blocks.axis = .vertical
        blocks.spacing = 16
        addSubview(blocks)
        blocks.snp.makeConstraints {
            $0.top.equalToSuperview().inset(16)
            $0.leading.trailing.equalToSuperview().inset(horizontalInset)
            $0.bottom.equalToSuperview()
        }
        for _ in 0 ..< 5 {
            let row = UIView()
            let hour = bar(radius: 6)
            row.addSubview(hour)
            hour.snp.makeConstraints {
                $0.leading.equalToSuperview()
                $0.top.equalToSuperview().inset(16)
                $0.size.equalTo(CGSize(width: hourBarWidth, height: 20))
            }
            let tiles = UIStackView()
            tiles.axis = .horizontal
            tiles.distribution = .fillEqually
            tiles.spacing = TimetableHourGrid.tileSpacing
            for _ in 0 ..< 4 {
                tiles.addArrangedSubview(bar(radius: 12))
            }
            row.addSubview(tiles)
            tiles.snp.makeConstraints {
                $0.top.bottom.trailing.equalToSuperview()
                $0.leading.equalToSuperview().offset(TimetableHourGrid.hourColumnMinWidth + 12)
                $0.height.equalTo(TimetableHourGrid.tileMinHeight)
            }
            blocks.addArrangedSubview(row)
        }
        startAnimating()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { startAnimating() }
    }

    private func bar(radius: CGFloat) -> UIView {
        let view = UIView()
        view.backgroundColor = SettingsStyle.Color.separator
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        bars.append(view)
        return view
    }

    private func startAnimating() {
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.45
        pulse.duration = 0.8
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        for view in bars {
            view.layer.removeAnimation(forKey: "timetable.grid.skeleton")
            view.layer.add(pulse, forKey: "timetable.grid.skeleton")
        }
    }
}

/// "Show N earlier departures" under the day tabs (Android BusFoldButton): centred text 15pt bold with a down chevron.
final class TimetableFoldButton: UIButton {
    init(identifier: String) {
        super.init(frame: .zero)
        accessibilityIdentifier = identifier
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, color: UIColor) {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "chevron.down")?.applyingSymbolConfiguration(
            UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        )
        config.imagePlacement = .trailing
        config.imagePadding = 6
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)
        config.baseForegroundColor = color
        config.titleLineBreakMode = .byWordWrapping
        config.attributedTitle = AttributedString(SettingsStyle.attributedText(
            title,
            font: SettingsStyle.font(15, bold: true),
            color: color,
            lineHeight: 20,
            alignment: .center
        ))
        configuration = config
    }
}
