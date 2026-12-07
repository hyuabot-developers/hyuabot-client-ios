//
//  MapVC+Search.swift
//  hyuabot
//

import Api
import MapKit
import UIKit

/// One row of the sheet table. Browse shows the visible-building list; search shows the skeleton,
/// a message, or the 건물 / 강의실 sections.
enum MapSheetRow: Equatable {
    case header(title: String, count: Int?, topPadding: CGFloat)
    case building(MapBuilding, selected: Bool, divider: Bool, isResult: Bool)
    case room(RoomItem, divider: Bool)
    case skeleton(index: Int)
    case empty(keyword: String)
    case failed

    static func rows(mode: MapScreenMode, buildings: [MapBuilding], query: String, search: MapSearchState) -> [MapSheetRow] {
        switch mode {
        case .building, .result:
            return []
        case .browse:
            let header = MapSheetRow.header(title: String(localized: "map.c.list_title"), count: buildings.count, topPadding: 8)
            return [header] + buildings.enumerated().map { index, building in
                .building(building, selected: false, divider: index > 0, isResult: false)
            }
        case .searching:
            guard MapSearchLogic.isSearchResultVisible(keyword: query) else { return [] }
            switch search {
            case .idle:
                return []
            case .loading:
                let header = MapSheetRow.header(title: String(localized: "map.c.searching"), count: nil, topPadding: 16)
                return [header] + (0..<MapSheetLogic.skeletonRowCount).map { .skeleton(index: $0) }
            case .failed:
                return [.failed]
            case .done(let results):
                guard !results.isEmpty else {
                    return [.empty(keyword: query.trimmingCharacters(in: .whitespacesAndNewlines))]
                }
                var rows: [MapSheetRow] = []
                if !results.buildings.isEmpty {
                    rows.append(.header(title: String(localized: "map.c.section_building"), count: results.buildings.count, topPadding: 16))
                    rows += results.buildings.enumerated().map { .building($1, selected: false, divider: $0 > 0, isResult: true) }
                }
                if !results.rooms.isEmpty {
                    rows.append(.header(title: String(localized: "map.c.section_room"), count: results.rooms.count, topPadding: 16))
                    rows += results.rooms.enumerated().map { .room($1, divider: $0 > 0) }
                }
                return rows
            }
        }
    }
}

extension MapVC: UITableViewDataSource, UITableViewDelegate {
    // MARK: Query

    func onQueryChange(_ text: String) {
        query = text
        if isSelectionMode { mode = .searching }
        let visible = MapSearchLogic.isSearchResultVisible(keyword: text)
        search = visible ? .loading : .idle
        render(animated: false)
        scheduleSearch(text)
    }

    /// Clear: only the query; a room result goes back to browse.
    func clearQuery() {
        if isResultMode {
            showAllBuildings()
            return
        }
        invalidateSearch()
        query = ""
        search = .idle
        render(animated: false)
    }

    func retrySearch() {
        guard MapSearchLogic.isSearchResultVisible(keyword: query) else { return }
        search = .loading
        render(animated: false)
        scheduleSearch(query, debounce: false)
    }

    /// Waits 300ms after typing; only the latest query's response is used.
    func scheduleSearch(_ keyword: String, debounce: Bool = true) {
        invalidateSearch()
        guard MapSearchLogic.isSearchResultVisible(keyword: keyword) else { return }
        let token = searchGate.begin()
        searchTask = Task { [weak self] in
            if debounce {
                try? await Task.sleep(for: .milliseconds(MapSheetLogic.searchDebounceMilliseconds))
            }
            guard !Task.isCancelled, let self, self.searchGate.isCurrent(token) else { return }
            let response = try? await Network.shared.client.fetch(query: MapPageSearchQuery(keyword: keyword))
            guard self.searchGate.isCurrent(token), self.isSearchMode, self.query == keyword else { return }
            if let data = response?.data {
                let found = data.building.map { MapBuilding(name: $0.name, latitude: $0.latitude, longitude: $0.longitude) }
                let rooms = data.building.flatMap { building in
                    building.rooms.map { room in
                        RoomItem(
                            name: room.name,
                            number: room.number,
                            building: building.name,
                            latitude: building.latitude,
                            longitude: building.longitude
                        )
                    }
                }
                let results = MapSearchResults(buildings: MapSheetLogic.matchBuildings(keyword: keyword, in: found), rooms: rooms)
                self.search = .done(results)
                UIAccessibility.post(
                    notification: .announcement,
                    argument: String(format: String(localized: "map.c.results_summary"), results.buildings.count, results.rooms.count)
                )
            } else {
                self.search = .failed
            }
            self.render(animated: false)
        }
    }

    // MARK: Table

    func numberOfSections(in tableView: UITableView) -> Int { 1 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rows.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch rows[indexPath.row] {
        case let .header(title, count, topPadding):
            let cell = tableView.dequeueReusableCell(withIdentifier: MapSectionHeaderCell.reuseIdentifier, for: indexPath)
            (cell as? MapSectionHeaderCell)?.configure(title: title, count: count, topPadding: topPadding)
            return cell
        case let .building(building, selected, divider, isResult):
            let cell = tableView.dequeueReusableCell(withIdentifier: MapListRowCell.reuseIdentifier, for: indexPath)
            let label = isResult
                ? String(format: String(localized: "map.c.result_building_a11y"), building.name)
                : (selected ? String(format: String(localized: "map.c.row_selected"), building.name) : building.name)
            (cell as? MapListRowCell)?.configure(.init(
                title: building.name, subtitle: nil, glyph: .building, selected: selected,
                showsDivider: divider, accessibilityLabel: label, translatesTitle: true
            ))
            return cell
        case let .room(room, divider):
            let cell = tableView.dequeueReusableCell(withIdentifier: MapListRowCell.reuseIdentifier, for: indexPath)
            let title = MapSearchLogic.cardTitle(number: room.number, name: room.name)
            (cell as? MapListRowCell)?.configure(.init(
                title: title, subtitle: room.building, glyph: .door, selected: false, showsDivider: divider,
                accessibilityLabel: String(format: String(localized: "map.c.result_room_a11y"), "\(room.building) \(title)"),
                translatesTitle: false
            ))
            return cell
        case .skeleton(let index):
            let cell = tableView.dequeueReusableCell(withIdentifier: MapSearchSkeletonCellView.reuseIdentifier, for: indexPath)
            (cell as? MapSearchSkeletonCellView)?.configure(
                index: index, isFirst: index == 0, isLast: index == MapSheetLogic.skeletonRowCount - 1
            )
            return cell
        case .empty(let keyword):
            let cell = tableView.dequeueReusableCell(withIdentifier: SearchEmptyCellView.reuseIdentifier, for: indexPath)
            (cell as? SearchEmptyCellView)?.configure(keyword: keyword)
            (cell as? SearchEmptyCellView)?.onAction = { [weak self] in self?.clearQuery() }
            return cell
        case .failed:
            let cell = tableView.dequeueReusableCell(withIdentifier: SearchEmptyCellView.reuseIdentifier, for: indexPath)
            (cell as? SearchEmptyCellView)?.configureFailure()
            (cell as? SearchEmptyCellView)?.onAction = { [weak self] in self?.retrySearch() }
            return cell
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        switch rows[indexPath.row] {
        case .building(let building, _, _, _): selectBuilding(building, moveCamera: true)
        case .room(let room, _): selectResult(room)
        default: break
        }
    }

    func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        switch rows[indexPath.row] {
        case .building, .room: true
        default: false
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        // Scrolling the results drops the keyboard so it does not cover them.
        if isSearchMode { view.endEditing(true) }
    }
}
