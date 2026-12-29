//
//  IndoorPlacePickerVC.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Chooses one end of a route: a building, or a room of a building. It searches the same catalog with the same
/// rules as the map search; without a query it lists every building.
final class IndoorPlacePickerVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private enum Row {
        case header(title: String, count: Int)
        case building(MapCatalogBuilding, divider: Bool)
        case room(MapCatalogRoomMatch, divider: Bool)
        case empty(keyword: String)
    }

    /// Called after the sheet has closed.
    var onSelect: ((IndoorPlace) -> Void)?

    private let catalog: [MapCatalogBuilding]
    private let titleLabel = HYUSheet.makeTitleLabel()
    private let searchBar = MapSearchBarView()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var rows: [Row] = []
    private var closeTrailing: Constraint?

    init(title: String, catalog: [MapCatalogBuilding]) {
        self.catalog = catalog
        super.init(nibName: nil, bundle: nil)
        HYUSheet.setTitle(title, on: titleLabel)
        modalPresentationStyle = .pageSheet
        HYUSheet.configure(self, detents: [.large()])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        HYUSheet.applyBackground(to: view)
        let closeButton = HYUSheetCloseButton()
        closeButton.accessibilityIdentifier = "map.route.picker_close"
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        searchBar.onTextChange = { [weak self] in self?.reload(query: $0) }
        searchBar.onClear = { [weak self] in self?.reload(query: "") }

        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        tableView.sectionHeaderTopPadding = 0
        tableView.keyboardDismissMode = .onDrag
        tableView.accessibilityIdentifier = "map.route.picker_list"
        tableView.register(MapListRowCell.self, forCellReuseIdentifier: MapListRowCell.reuseIdentifier)
        tableView.register(MapSectionHeaderCell.self, forCellReuseIdentifier: MapSectionHeaderCell.reuseIdentifier)
        tableView.register(SearchEmptyCellView.self, forCellReuseIdentifier: SearchEmptyCellView.reuseIdentifier)
        tableView.dataSource = self
        tableView.delegate = self

        [titleLabel, closeButton, searchBar, tableView].forEach(view.addSubview)
        titleLabel.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(24)
            $0.leading.equalToSuperview().offset(HYUMetrics.Layout.sheetHorizontalInset)
            $0.trailing.lessThanOrEqualTo(closeButton.snp.leading).offset(-12)
        }
        closeButton.snp.makeConstraints {
            $0.size.equalTo(44)
            closeTrailing = $0.trailing.equalToSuperview().offset(-9).constraint
            $0.centerY.equalTo(titleLabel)
        }
        searchBar.snp.makeConstraints {
            $0.top.equalTo(titleLabel.snp.bottom).offset(14)
            $0.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.sheetHorizontalInset)
            $0.height.equalTo(MapSearchBarView.height)
        }
        tableView.snp.makeConstraints {
            $0.top.equalTo(searchBar.snp.bottom).offset(4)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }
        reload(query: "")
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        closeTrailing?.update(offset: -9 - duoHorizontalSafeInsets.right)
    }

    private func reload(query: String) {
        defer { tableView.reloadData() }
        guard MapSearchLogic.isSearchResultVisible(keyword: query) else {
            rows = [.header(title: String(localized: "map.c.section_building"), count: catalog.count)]
                + catalog.enumerated().map { .building($1, divider: $0 > 0) }
            return
        }
        let result = MapCatalogLogic.search(query, in: catalog)
        rows = []
        if !result.buildings.isEmpty {
            rows.append(.header(title: String(localized: "map.c.section_building"), count: result.buildings.count))
            rows += result.buildings.enumerated().map { .building($1, divider: $0 > 0) }
        }
        if !result.rooms.isEmpty {
            rows.append(.header(title: String(localized: "map.c.section_room"), count: result.roomTotal))
            rows += result.rooms.enumerated().map { .room($1, divider: $0 > 0) }
        }
        if rows.isEmpty { rows = [.empty(keyword: query.trimmingCharacters(in: .whitespacesAndNewlines))] }
    }

    // MARK: Table

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rows.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch rows[indexPath.row] {
        case let .header(title, count):
            let cell = tableView.dequeueReusableCell(withIdentifier: MapSectionHeaderCell.reuseIdentifier, for: indexPath)
            (cell as? MapSectionHeaderCell)?.configure(title: title, count: count, topPadding: 12)
            return cell
        case let .building(building, divider):
            let cell = tableView.dequeueReusableCell(withIdentifier: MapListRowCell.reuseIdentifier, for: indexPath)
            (cell as? MapListRowCell)?.configure(.init(
                title: building.name, subtitle: nil, glyph: .building, selected: false, showsDivider: divider,
                accessibilityLabel: String(format: String(localized: "map.c.result_building_a11y"), building.name),
                translatesTitle: true
            ))
            return cell
        case let .room(match, divider):
            let cell = tableView.dequeueReusableCell(withIdentifier: MapListRowCell.reuseIdentifier, for: indexPath)
            let title = MapSearchLogic.cardTitle(number: match.room.number, name: match.room.name)
            (cell as? MapListRowCell)?.configure(.init(
                title: title, subtitle: match.building.name, glyph: .door, selected: false, showsDivider: divider,
                accessibilityLabel: String(format: String(localized: "map.c.result_room_a11y"), "\(match.building.name) \(title)"),
                translatesTitle: false
            ))
            return cell
        case .empty(let keyword):
            let cell = tableView.dequeueReusableCell(withIdentifier: SearchEmptyCellView.reuseIdentifier, for: indexPath)
            (cell as? SearchEmptyCellView)?.configure(keyword: keyword)
            (cell as? SearchEmptyCellView)?.onAction = { [weak self] in
                self?.searchBar.text = ""
                self?.reload(query: "")
            }
            return cell
        }
    }

    func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        switch rows[indexPath.row] {
        case .building, .room: true
        default: false
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let place: IndoorPlace
        switch rows[indexPath.row] {
        case .building(let building, _): place = IndoorPlace(building)
        case .room(let match, _): place = IndoorPlace(match.building, room: match.room)
        default: return
        }
        let select = onSelect
        dismiss(animated: true) { select?(place) }
    }
}
