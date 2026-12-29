//
//  IndoorMapVC.swift
//  hyuabot
//

import SnapKit
import UIKit

/// The card under the floor while a room is chosen: its number and name, the floor, and the two route actions.
final class IndoorRoomCardView: UIView {
    var onClose: (() -> Void)?
    var onRouteFrom: (() -> Void)?
    var onRouteTo: (() -> Void)?

    private let tile = MapRowTileView(side: 40, cornerRadius: 10, iconSize: 22)
    private let titleLabel = UILabel()
    private let captionLabel = UILabel()
    private let closeButton = HYUSheetCloseButton()
    private let fromButton = UIButton(type: .system)
    private let toButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.sheet
        layer.cornerRadius = HYUMetrics.Radius.sheet
        layer.cornerCurve = .continuous
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        accessibilityIdentifier = "map.indoor.room_card"
        tile.apply(glyph: .door, selected: false)
        titleLabel.font = SettingsStyle.monospacedDigitFont(17, bold: true)
        titleLabel.textColor = SettingsStyle.Color.text
        titleLabel.numberOfLines = 2
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        captionLabel.font = SettingsStyle.font(13)
        captionLabel.textColor = SettingsStyle.Color.secondaryText
        captionLabel.adjustsFontForContentSizeCategory = true
        let textStack = UIStackView(arrangedSubviews: [titleLabel, captionLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        closeButton.accessibilityIdentifier = "map.indoor.room_close"
        closeButton.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)

        fromButton.configuration = Self.buttonConfiguration(title: String(localized: "map.indoor.route_from"), filled: false)
        fromButton.accessibilityIdentifier = "map.indoor.route_from"
        fromButton.addAction(UIAction { [weak self] _ in self?.onRouteFrom?() }, for: .touchUpInside)
        toButton.configuration = Self.buttonConfiguration(title: String(localized: "map.indoor.route_to"), filled: true)
        toButton.accessibilityIdentifier = "map.indoor.route_to"
        toButton.addAction(UIAction { [weak self] _ in self?.onRouteTo?() }, for: .touchUpInside)
        let buttons = UIStackView(arrangedSubviews: [fromButton, toButton])
        buttons.axis = .horizontal
        buttons.distribution = .fillEqually
        buttons.spacing = 8
        [fromButton, toButton].forEach { button in button.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) } }

        [tile, textStack, closeButton, buttons].forEach(addSubview)
        tile.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(HYUMetrics.Layout.sheetHorizontalInset)
            $0.centerY.equalTo(textStack)
        }
        textStack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(16)
            $0.leading.equalTo(tile.snp.trailing).offset(12)
            $0.trailing.equalTo(closeButton.snp.leading).offset(-4)
            $0.height.greaterThanOrEqualTo(40)
        }
        closeButton.snp.makeConstraints {
            $0.size.equalTo(44)
            $0.trailing.equalToSuperview().offset(-9)
            $0.centerY.equalTo(textStack)
        }
        buttons.snp.makeConstraints {
            $0.top.equalTo(textStack.snp.bottom).offset(16)
            $0.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.sheetHorizontalInset)
            $0.bottom.equalTo(safeAreaLayoutGuide).inset(12)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func apply(number: String, name: String, caption: String) {
        // Room titles stay untranslated, as in the rooms list.
        titleLabel.text = MapSearchLogic.cardTitle(number: number, name: name)
        captionLabel.text = caption
    }

    private static func buttonConfiguration(title: String, filled: Bool) -> UIButton.Configuration {
        var config = filled ? UIButton.Configuration.filled() : UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: SettingsStyle.font(15, bold: true)]))
        config.titleLineBreakMode = .byTruncatingTail
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        config.background.cornerRadius = 22
        config.cornerStyle = .fixed
        if filled {
            config.baseBackgroundColor = SettingsStyle.Color.accent
            config.baseForegroundColor = SettingsStyle.Color.onAccent
        } else {
            config.baseForegroundColor = SettingsStyle.Color.accent
            config.background.strokeWidth = 1
            config.background.strokeColor = SettingsStyle.Android.outline
        }
        return config
    }
}

/// The indoor map of one building: a floor drawn from the bundled vector data, a floor selector, and the room
/// card. Opened for a room, it starts on that room's floor with the room marked.
final class IndoorMapVC: UIViewController, SettingsStyledScreen {
    private let building: IndoorBuilding
    private let buildingName: String
    /// The building's name in the language of the app, once it has been translated; what the title and the
    /// card say.
    private var shownBuildingName: String
    private var floorPosition: Int
    /// The floor whose chip was last brought into view.
    private var revealedFloor: Int?
    private var selected: IndoorRoomHit?
    private let chipBar = MapFloorChipBarView()
    private let floorView = IndoorFloorView()
    private let card = IndoorRoomCardView()

    private var floor: IndoorFloor { building.floors[floorPosition] }

    /// `buildingName` is the name the rest of the app uses for the building; `room` is a room number to open on.
    init(building: IndoorBuilding, buildingName: String, room: String? = nil) {
        self.building = building
        self.buildingName = buildingName
        shownBuildingName = buildingName
        let location = IndoorRouter.locate(room: room, in: building)
        floorPosition = location?.floor ?? IndoorMapLogic.initialFloor(building)
        selected = location.map { IndoorRoomHit(space: $0.space, room: $0.room) }
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Nil when the building has no drawings.
    static func make(buildingID: String?, buildingName: String, room: String? = nil) -> IndoorMapVC? {
        guard let buildingID, let building = IndoorMapStore.shared.building(id: buildingID) else { return nil }
        return IndoorMapVC(building: building, buildingName: buildingName, room: room)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = IndoorFloorStyle.background
        navigationItem.title = buildingName
        SettingsNavigationStyle.apply(to: self)
        navigationItem.scrollEdgeAppearance = SettingsNavigationStyle.makeAppearance()
        setupUI()
        showFloor(focusOnSelection: true)
        Task { [weak self, buildingName] in
            let translated = await KoreanTextTranslator.shared.translate(buildingName)
            self?.navigationItem.title = translated
            self?.shownBuildingName = translated
            self?.applyCard()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        SettingsNavigationStyle.screenWillAppear(self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.mapIndoor)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    private func setupUI() {
        chipBar.isHidden = building.floors.count < 2
        chipBar.configure(titles: building.floors.map(\.short), selected: floorPosition)
        chipBar.onSelect = { [weak self] in self?.selectFloor($0) }
        floorView.onTapRoom = { [weak self] in self?.select($0) }
        card.onClose = { [weak self] in self?.select(nil) }
        card.onRouteFrom = { [weak self] in self?.openRoute(asOrigin: true) }
        card.onRouteTo = { [weak self] in self?.openRoute(asOrigin: false) }

        [chipBar, floorView, card].forEach(view.addSubview)
        chipBar.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(4)
            $0.leading.trailing.equalToSuperview()
        }
        floorView.snp.makeConstraints {
            if chipBar.isHidden { $0.top.equalTo(view.safeAreaLayoutGuide) } else { $0.top.equalTo(chipBar.snp.bottom).offset(4) }
            $0.leading.trailing.bottom.equalToSuperview()
        }
        // The card lies over the floor, so choosing a room keeps the zoom and the position.
        card.snp.makeConstraints { $0.leading.trailing.bottom.equalToSuperview() }
        card.isHidden = true
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Only for a floor not shown yet: a later layout must not pull the chips back while they are scrolled.
        if revealedFloor != floorPosition, chipBar.bounds.width > 0 {
            revealedFloor = floorPosition
            chipBar.revealSelected(animated: false)
        }
        floorView.bottomCover = card.isHidden ? 0 : card.bounds.height
    }

    private func selectFloor(_ position: Int) {
        guard building.floors.indices.contains(position), position != floorPosition else { return }
        floorPosition = position
        selected = nil
        // The bar has already brought the tapped chip into view.
        revealedFloor = position
        showFloor(focusOnSelection: false)
        UIAccessibility.post(notification: .announcement, argument: IndoorRouteText.floorName(floor))
    }

    private func showFloor(focusOnSelection: Bool) {
        let focus = focusOnSelection ? selected.map { IndoorFloorView.focus(on: $0.room, of: floor) } : nil
        applyCard()
        floorView.show(floor, of: building, selected: selected, focus: focus)
    }

    private func select(_ hit: IndoorRoomHit?) {
        guard hit != selected else { return }
        selected = hit
        floorView.selected = hit
        applyCard()
        view.setNeedsLayout()
        if hit != nil { UIAccessibility.post(notification: .layoutChanged, argument: card) }
    }

    private func applyCard() {
        card.isHidden = selected == nil
        guard let selected else { return }
        let caption = "\(shownBuildingName) · \(IndoorRouteText.floorName(floor))"
        // The name written on the drawing: the same on the plan, for VoiceOver and here.
        card.apply(number: selected.room.number, name: selected.room.name, caption: caption)
    }

    private func openRoute(asOrigin: Bool) {
        guard let selected else { return }
        let place = IndoorPlace(buildingID: building.id, buildingName: buildingName, roomNumber: selected.room.number)
        AnalyticsManager.logSelect(asOrigin ? .mapIndoorRouteFrom : .mapIndoorRouteTo, destinationID: building.id)
        let route = IndoorRouteVC(origin: asOrigin ? place : nil, destination: asOrigin ? nil : place)
        navigationController?.pushViewController(route, animated: true)
    }
}
