//
//  ShuttleWeatherTokenView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// "☁︎ 4° · 15시부터 비" at the leading edge of the navigation bar. Hidden while there is no weather.
/// Static text, not a control: it only describes the weather.
final class ShuttleWeatherTokenView: UIView {
    private let icon = UIImageView()
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        accessibilityIdentifier = "shuttle.weather.token"
        icon.contentMode = .scaleAspectFit
        icon.setContentHuggingPriority(.required, for: .horizontal)
        label.font = SettingsStyle.monospacedDigitFont(14)
        label.adjustsFontForContentSizeCategory = true
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        label.setContentHuggingPriority(.required, for: .horizontal)
        let content = UIStackView(arrangedSubviews: [icon, label])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 4
        content.isUserInteractionEnabled = false
        addSubview(content)
        content.snp.makeConstraints { $0.edges.equalToSuperview() }
        icon.snp.makeConstraints { $0.size.equalTo(18) }
        // The navigation bar keeps its height, so the token stops growing past this size.
        maximumContentSizeCategory = .extraExtraLarge
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ weather: ShuttleWeather?) {
        guard let weather else {
            isHidden = true
            return
        }
        icon.image = UIImage(
            systemName: weather.symbolName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        )
        label.text = ShuttleWeatherLogic.tokenText(weather)
        label.isHidden = label.text == nil
        // Rain, sleet and snow take the link blue; clear and cloudy stay quiet gray.
        let tint = weather.isEmphasized ? SettingsStyle.Color.link : SettingsStyle.Color.secondaryText
        icon.tintColor = tint
        label.textColor = tint
        accessibilityLabel = ShuttleWeatherLogic.accessibilityLabel(weather)
        isHidden = false
    }
}
