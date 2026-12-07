//
//  SettingsComponents.swift
//  hyuabot
//

import SnapKit
import UIKit

final class SettingsIconTileView: UIView {
    init(
        symbolName: String,
        color: UIColor,
        size: CGFloat = 30,
        radius: CGFloat = 8,
        glyphPointSize: CGFloat = 16,
        glyphColor: UIColor = .white
    ) {
        super.init(frame: .zero)
        backgroundColor = color
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        isAccessibilityElement = false
        isUserInteractionEnabled = false
        let image = UIImageView(image: UIImage(
            systemName: symbolName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: glyphPointSize, weight: .semibold)
        ))
        image.tintColor = glyphColor
        image.contentMode = .scaleAspectFit
        image.isUserInteractionEnabled = false
        addSubview(image)
        snp.makeConstraints { $0.size.equalTo(size) }
        image.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.width.height.equalTo(glyphPointSize)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class SettingsAppInfoFooterView: UIView {
    init(appName: String, versionText: String, developerText: String) {
        super.init(frame: .zero)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        // SettingScreen.kt AppInfoFooter: 20 sides, 32 top, 40 bottom, lines 4 apart.
        stack.spacing = 4
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(32)
            make.leading.trailing.equalToSuperview().inset(20)
            make.bottom.equalToSuperview().inset(40)
        }
        let name = label(appName, size: 15, color: SettingsStyle.Color.text)
        name.font = SettingsStyle.font(15, bold: true)
        stack.addArrangedSubview(name)
        let version = label(versionText, size: 13, color: SettingsStyle.Color.secondaryText)
        version.font = SettingsStyle.monospacedDigitFont(13)
        stack.addArrangedSubview(version)
        stack.addArrangedSubview(label(developerText, size: 13, color: SettingsStyle.Color.secondaryText))
    }

    private func label(_ text: String, size: CGFloat, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = SettingsStyle.font(size)
        label.textColor = color
        label.textAlignment = .center
        label.numberOfLines = 0
        return label
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
