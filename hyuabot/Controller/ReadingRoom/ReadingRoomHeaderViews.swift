//
//  ReadingRoomHeaderViews.swift
//  hyuabot
//

import SnapKit
import UIKit

final class ReadingRoomListFooterView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.attributedText = SettingsStyle.attributedText(
            String(localized: "reading_room.footer.bell_hint"),
            font: SettingsStyle.font(12.5),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: 18
        )
        addSubview(label)
        label.snp.makeConstraints { make in
            make.top.equalToSuperview().offset(HYUMetrics.Layout.contentToFootnote)
            make.leading.trailing.equalToSuperview().inset(24)
            make.bottom.equalToSuperview()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
