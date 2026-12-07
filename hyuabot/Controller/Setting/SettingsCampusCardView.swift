//
//  SettingsCampusCardView.swift
//  hyuabot
//
//  Seoul and ERICA as two radio cards side by side (SettingScreen.kt CampusChoices). They stack at large
//  text sizes.
//

import SnapKit
import UIKit

final class SettingsCampusCardView: UIView {
    var onSelectCampus: ((Int) -> Void)?
    private let seoulCard = SettingsCampusChoiceCard(campusID: 1, name: String(localized: "campus.seoul"))
    private let ericaCard = SettingsCampusChoiceCard(campusID: 2, name: String(localized: "campus.erica"))
    private let stack = UIStackView()
    private(set) var campusID = 1

    init() {
        super.init(frame: .zero)
        // The group keeps the identifier tests look for; each card is its own radio element.
        accessibilityIdentifier = "setting.campus_control"
        accessibilityContainerType = .semanticGroup
        accessibilityLabel = String(localized: "setting.c.campus_label")
        stack.axis = .horizontal
        stack.spacing = 12
        stack.distribution = .fillEqually
        stack.alignment = .fill
        stack.addArrangedSubview(seoulCard)
        stack.addArrangedSubview(ericaCard)
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
        for card in [seoulCard, ericaCard] {
            card.addAction(UIAction { [weak self, weak card] _ in
                guard let self, let card else { return }
                let previous = self.campusID
                self.setCampusID(card.campusID)
                if card.campusID != previous { self.onSelectCampus?(card.campusID) }
            }, for: .touchUpInside)
        }
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            self.updateAxis()
        }
        updateAxis()
        setCampusID(1)
    }

    func setCampusID(_ campusID: Int) {
        self.campusID = campusID
        seoulCard.isSelected = campusID == 1
        ericaCard.isSelected = campusID != 1
    }

    /// Android stacks the cards at font scale 1.3 and above.
    private func updateAxis() {
        stack.axis = traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge ? .vertical : .horizontal
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// One campus card: radius 16, minimum 104, padding 16. Selected = brandTint + 2pt primary border.
private final class SettingsCampusChoiceCard: UIControl {
    let campusID: Int
    private let name: String
    private let radio = SettingsRadioMarkView()

    init(campusID: Int, name: String) {
        self.campusID = campusID
        self.name = name
        super.init(frame: .zero)
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        accessibilityIdentifier = campusID == 1 ? "setting.campus_option.seoul" : "setting.campus_option.erica"
        isAccessibilityElement = true
        let icon = UIImageView(image: UIImage(
            systemName: "graduationcap",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Color.accent
        icon.contentMode = .center
        icon.isUserInteractionEnabled = false
        let topRow = UIView()
        topRow.isUserInteractionEnabled = false
        topRow.addSubview(icon)
        topRow.addSubview(radio)
        icon.snp.makeConstraints { make in
            make.leading.top.bottom.equalToSuperview()
            make.size.equalTo(24)
        }
        radio.snp.makeConstraints { make in
            make.trailing.centerY.equalToSuperview()
        }
        let label = UILabel()
        label.text = name
        label.font = SettingsStyle.font(17, bold: true)
        label.textColor = SettingsStyle.Color.text
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.isUserInteractionEnabled = false
        addSubview(topRow)
        addSubview(label)
        topRow.snp.makeConstraints { make in
            make.top.leading.trailing.equalToSuperview().inset(16)
        }
        label.snp.makeConstraints { make in
            make.top.greaterThanOrEqualTo(topRow.snp.bottom).offset(12)
            make.leading.trailing.bottom.equalToSuperview().inset(16)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(104) }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.updateAppearance() }
        updateAppearance()
    }

    override var isSelected: Bool {
        didSet { updateAppearance() }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }

    /// Always just a button: the label already says "in use", so a .selected trait (which UIKit may add for a
    /// selected control) would make VoiceOver announce the state twice.
    override var accessibilityTraits: UIAccessibilityTraits {
        get { .button }
        set { _ = newValue }
    }

    private func updateAppearance() {
        radio.isSelected = isSelected
        backgroundColor = isSelected ? SettingsStyle.Android.brandTint : SettingsStyle.Color.card
        layer.borderWidth = isSelected ? 2 : 0
        layer.borderColor = SettingsStyle.Color.accent.resolvedColor(with: traitCollection).cgColor
        accessibilityLabel = isSelected
            ? String(format: String(localized: "setting.c.campus_selected"), name)
            : name
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
