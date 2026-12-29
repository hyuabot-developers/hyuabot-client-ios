//
//  BuildingRoomsVC.swift
//  hyuabot
//

import SnapKit
import UIKit

/// "View rooms" (Android `BuildingRoomsSheet`): a building's rooms by floor, in the same sheet as the guide.
/// Picking a room closes the sheet and shows that room on the map. A building with indoor drawings also has a
/// button that opens its indoor map.
final class BuildingRoomsVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    /// Both are called after the sheet has closed.
    var onSelectRoom: ((MapCatalogRoom) -> Void)?
    var onOpenIndoor: (() -> Void)?

    private let building: MapCatalogBuilding
    private let selectedNumber: String?
    private let sections: [MapFloorSection]
    private var floorIndex: Int
    private let captionLabel = UILabel()
    private let titleLabel = UILabel()
    private let chipBar = MapFloorChipBarView()
    private let indoorButton = UIButton(type: .system)
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var closeTrailing: Constraint?
    private var didScrollToSelection = false

    private var rooms: [MapCatalogRoom] { sections.indices.contains(floorIndex) ? sections[floorIndex].rooms : [] }

    /// `selectedNumber` is the room the screen was opened from: its floor is shown and its row is marked.
    init(building: MapCatalogBuilding, selectedNumber: String? = nil) {
        self.building = building
        self.selectedNumber = selectedNumber
        sections = MapCatalogLogic.floors(building)
        let initial = MapCatalogLogic.initialFloor(sections, roomNumber: selectedNumber)
        floorIndex = sections.firstIndex { $0.floor == initial } ?? 0
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        HYUSheet.configure(self, detents: [.large()])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        HYUSheet.applyBackground(to: view)
        configureHeader()
        configureBody()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.mapRooms)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // On the cover display the close button must clear the system strip; wide has no strip over the sheet.
        closeTrailing?.update(offset: -9 - duoHorizontalSafeInsets.right)
        scrollToSelectionIfNeeded()
    }

    private func configureHeader() {
        captionLabel.text = String(localized: "map.c.section_room")
        captionLabel.font = SettingsStyle.font(13)
        captionLabel.textColor = SettingsStyle.Color.secondaryText
        captionLabel.adjustsFontForContentSizeCategory = true
        titleLabel.setKoreanTranslatedText(building.name)
        titleLabel.font = SettingsStyle.font(20, bold: true)
        titleLabel.textColor = SettingsStyle.Color.text
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        let header = UIStackView(arrangedSubviews: [captionLabel, titleLabel])
        header.axis = .vertical
        header.spacing = 2
        view.addSubview(header)

        let closeButton = HYUSheetCloseButton()
        closeButton.accessibilityIdentifier = "map.rooms.close"
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(closeButton)
        header.snp.makeConstraints { make in
            make.top.equalTo(view.safeAreaLayoutGuide).offset(20)
            make.leading.equalToSuperview().offset(HYUMetrics.Layout.sheetHorizontalInset)
            make.trailing.lessThanOrEqualTo(closeButton.snp.leading).offset(-12)
        }
        closeButton.snp.makeConstraints { make in
            make.size.equalTo(44)
            closeTrailing = make.trailing.equalToSuperview().offset(-9).constraint
            make.centerY.equalTo(header.snp.centerY)
        }
    }

    private func configureBody() {
        // One floor needs no selector.
        chipBar.isHidden = sections.count < 2
        chipBar.configure(titles: sections.map { MapCatalogLogic.floorLabel($0.floor) }, selected: floorIndex)
        chipBar.onSelect = { [weak self] in self?.selectFloor($0) }

        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        tableView.sectionHeaderTopPadding = 0
        tableView.accessibilityIdentifier = "map.rooms.list"
        tableView.register(MapListRowCell.self, forCellReuseIdentifier: MapListRowCell.reuseIdentifier)
        tableView.dataSource = self
        tableView.delegate = self

        configureIndoorButton()
        let indoorRow = UIStackView(arrangedSubviews: [indoorButton])
        indoorRow.isLayoutMarginsRelativeArrangement = true
        indoorRow.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 0, leading: HYUMetrics.Layout.sheetHorizontalInset, bottom: 4, trailing: HYUMetrics.Layout.sheetHorizontalInset
        )
        // Only buildings with drawings in the bundled indoor data have an indoor map; asked without reading them.
        indoorRow.isHidden = !IndoorMapStore.shared.hasDrawings(buildingID: building.seq)

        let body = UIStackView(arrangedSubviews: [indoorRow, chipBar, tableView])
        body.axis = .vertical
        body.spacing = 4
        view.addSubview(body)
        body.snp.makeConstraints { make in
            make.top.equalTo(titleLabel.snp.bottom).offset(12)
            make.leading.trailing.bottom.equalToSuperview()
        }
    }

    private func configureIndoorButton() {
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "map.indoor.open"), attributes: AttributeContainer([.font: SettingsStyle.font(15, bold: true)])
        )
        config.image = UIImage(systemName: "map", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular))
        config.imagePadding = 8
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        config.background.cornerRadius = 22
        config.background.strokeWidth = 1
        config.background.strokeColor = SettingsStyle.Android.outline
        config.cornerStyle = .fixed
        indoorButton.configuration = config
        indoorButton.accessibilityIdentifier = "map.rooms.open_indoor"
        indoorButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        indoorButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let open = onOpenIndoor
            dismiss(animated: true) { open?() }
        }, for: .touchUpInside)
    }

    private func selectFloor(_ index: Int) {
        guard sections.indices.contains(index) else { return }
        floorIndex = index
        tableView.reloadData()
        if !rooms.isEmpty { tableView.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: false) }
        UIAccessibility.post(notification: .announcement, argument: MapCatalogLogic.floorLabel(sections[index].floor))
    }

    /// Opened from a room: once the list has a size, bring that room's row and its floor chip into view.
    private func scrollToSelectionIfNeeded() {
        guard !didScrollToSelection, !tableView.bounds.isEmpty else { return }
        didScrollToSelection = true
        chipBar.revealSelected(animated: false)
        guard let selectedNumber, let row = rooms.firstIndex(where: { $0.number == selectedNumber }) else { return }
        tableView.layoutIfNeeded()
        tableView.scrollToRow(at: IndexPath(row: row, section: 0), at: .middle, animated: false)
    }

    @objc
    private func closeTapped() {
        dismiss(animated: true)
    }

    // MARK: Table

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rooms.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: MapListRowCell.reuseIdentifier, for: indexPath)
        let room = rooms[indexPath.row]
        let title = MapSearchLogic.cardTitle(number: room.number, name: room.name)
        let selected = room.number == selectedNumber
        // Room titles stay untranslated, as in the search rows and the selection panel: every translated string is
        // written to the UserDefaults cache, and a building has up to 200 rooms.
        (cell as? MapListRowCell)?.configure(.init(
            title: title, subtitle: nil, glyph: .door, selected: selected, showsDivider: indexPath.row > 0,
            accessibilityLabel: String(format: String(localized: selected ? "map.c.row_selected" : "map.c.result_room_a11y"), title),
            translatesTitle: false
        ))
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let room = rooms[indexPath.row]
        let select = onSelectRoom
        dismiss(animated: true) { select?(room) }
    }
}

#if DEBUG
    extension BuildingRoomsVC {
        static func presentDebug(in rootVC: RootVC, name: String?, room: String?) {
            rootVC.openCampus(.map)
            let building = debugFixture(name: name ?? "Debug Building")
            rootVC.campusNC.topViewController?.present(BuildingRoomsVC(building: building, selectedNumber: room), animated: false)
        }

        /// Fixture for hyuabot://debug/map-rooms-sheet: real number patterns over five floors.
        static func debugFixture(name: String) -> MapCatalogBuilding {
            let rooms = [
                ("B01", "전기실"), ("B01-1", "학생회실"), ("101", "행정팀"), ("101-1", "회의실"), ("102", "102호 강의실"),
                ("103-2", "세미나실1"), ("201", "교수연구실"), ("301", "교수연구실"), ("304", "304호 강의실"),
                ("324", "예비실"), ("M01", "연구원"), ("01~22", "생활관")
            ]
            return MapCatalogBuilding(
                seq: "debug", name: name, latitude: 37.2975, longitude: 126.8354, url: nil,
                rooms: rooms.map { MapCatalogRoom(name: $0.1, number: $0.0) }
            )
        }
    }
#endif
