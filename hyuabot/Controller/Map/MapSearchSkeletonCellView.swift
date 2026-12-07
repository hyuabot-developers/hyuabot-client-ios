//
//  MapSearchSkeletonCellView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// One skeleton row while a search runs (Android `MapSearchSkeleton`): a 32 tile and two bars,
/// with the title bar width cycling 56/44/64/48/40% and a divider from the second row on.
final class MapSearchSkeletonCellView: UITableViewCell {
    static let reuseIdentifier = "MapSearchSkeletonCellView"
    static let widths: [CGFloat] = [0.56, 0.44, 0.64, 0.48, 0.40]

    private let separator = UIView()
    private let tile = UIView()
    private let textStack = UIStackView()
    private let barA = UIView()
    private let barB = UIView()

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
        let bar = SettingsStyle.Android.outlineVariant
        tile.backgroundColor = bar
        tile.layer.cornerRadius = 9
        tile.layer.cornerCurve = .continuous
        contentView.addSubview(tile)
        tile.snp.makeConstraints { $0.size.equalTo(32); $0.leading.equalToSuperview().offset(20); $0.centerY.equalToSuperview() }
        textStack.axis = .vertical
        textStack.alignment = .leading
        textStack.spacing = 8
        [barA, barB].forEach {
            $0.backgroundColor = bar
            $0.layer.cornerRadius = 6
            $0.layer.cornerCurve = .continuous
            textStack.addArrangedSubview($0)
        }
        contentView.addSubview(textStack)
        textStack.snp.makeConstraints {
            $0.leading.equalTo(tile.snp.trailing).offset(12)
            $0.trailing.equalToSuperview().inset(20)
            $0.centerY.equalToSuperview()
            $0.top.greaterThanOrEqualToSuperview().offset(8)
            $0.bottom.lessThanOrEqualToSuperview().inset(8)
        }
        // A guide holds the 56pt row height; constraining contentView itself would turn off its autoresizing mask.
        let minimumHeight = UILayoutGuide()
        contentView.addLayoutGuide(minimumHeight)
        minimumHeight.snp.makeConstraints {
            $0.top.bottom.leading.equalToSuperview()
            $0.width.equalTo(0)
            $0.height.greaterThanOrEqualTo(56).priority(.high)
        }
        barA.snp.makeConstraints { $0.height.equalTo(14); $0.width.equalTo(textStack.snp.width).multipliedBy(Self.widths[0]) }
        barB.snp.makeConstraints { $0.height.equalTo(10); $0.width.equalTo(textStack.snp.width).multipliedBy(0.28) }
        separator.backgroundColor = bar
        contentView.addSubview(separator)
        separator.snp.makeConstraints {
            $0.top.equalToSuperview()
            $0.leading.equalTo(textStack)
            $0.trailing.equalToSuperview().inset(20)
            $0.height.equalTo(1)
        }
        isAccessibilityElement = false
    }

    func configure(index: Int, isFirst: Bool, isLast: Bool) {
        let fraction = Self.widths[index % Self.widths.count]
        barA.snp.remakeConstraints { $0.height.equalTo(14); $0.width.equalTo(textStack.snp.width).multipliedBy(fraction) }
        separator.isHidden = isFirst
    }
}
