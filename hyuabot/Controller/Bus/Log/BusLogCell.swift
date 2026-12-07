//
//  BusLogCell.swift
//  hyuabot
//
//  Android LogColumn time row: min 36, radius 10, 15/20 tnum. Past rows are regular in secondary text,
//  upcoming rows bold, and the next departure bold in primary on a brandTint fill.
//

import UIKit

class BusLogCell: UITableViewCell {
    static let reuseIdentifier = "BusLogCell"
    private let busTimeLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        contentView.addSubview(busTimeLabel)
        busTimeLabel.textAlignment = .center
        busTimeLabel.layer.cornerRadius = 10
        busTimeLabel.layer.cornerCurve = .continuous
        busTimeLabel.clipsToBounds = true
        busTimeLabel.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        isAccessibilityElement = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ row: BusDepartureLogRowModel) {
        backgroundColor = .clear
        busTimeLabel.text = row.time
        busTimeLabel.font = SettingsStyle.monospacedDigitFont(15, bold: !row.isPast)
        busTimeLabel.textColor = row.isNext ? SettingsStyle.Color.accent
            : row.isPast ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text
        busTimeLabel.backgroundColor = row.isNext ? SettingsStyle.Android.brandTint : .clear
        accessibilityLabel = row.isNext
            ? String(format: String(localized: "bus.log.next.%@"), row.time) : row.time
        accessibilityIdentifier = row.isNext ? "bus.log.next" : "bus.log.time"
    }
}
