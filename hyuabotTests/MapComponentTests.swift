//
//  MapComponentTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class MapComponentTests: XCTestCase {
    func testSearchBarKeepsIdentifierAndTogglesClear() {
        let view = MapSearchBarView()
        XCTAssertEqual(view.textField.accessibilityIdentifier, "map.search_text_field")
        view.text = "304"
        XCTAssertEqual(view.textField.text, "304")
    }

    func testSearchBarForwardsTextChanges() {
        let view = MapSearchBarView()
        var received: String?
        view.onTextChange = { received = $0 }
        view.textField.text = "공학"
        view.textField.sendActions(for: .editingChanged)
        XCTAssertEqual(received, "공학")
    }

    func testSearchBarShowsSpinnerOnlyWithoutText() {
        let view = MapSearchBarView()
        view.isLoading = true
        let spinner = descendants(of: view).compactMap { $0 as? UIActivityIndicatorView }.first
        XCTAssertEqual(spinner?.superview?.isHidden, false)
        view.text = "304"
        XCTAssertEqual(spinner?.superview?.isHidden, true)
    }

    func testSelectionPanelPinOutsideCatalogKeepsGuideAlone() {
        let view = MapSelectionPanelView()
        let actions = MapCatalogLogic.panelActions(catalogLoaded: true, building: nil, fallbackGuide: false)
        view.apply(.init(title: "컨퍼런스홀", caption: nil, isRoom: false, actions: actions))
        XCTAssertFalse(view.guideButton.isHidden)
        XCTAssertFalse(view.guideButton.isEnabled)
        XCTAssertTrue(view.roomsButton.isHidden)
        XCTAssertTrue(view.showAllButton.isHidden)
    }

    func testSelectionPanelRoomShowsAllActions() {
        let view = MapSelectionPanelView()
        let building = MapCatalogBuilding(
            seq: "303", name: "제3공학관", latitude: 1, longitude: 2, url: "hanyang.ac.kr",
            rooms: [MapCatalogRoom(name: "컴퓨터실습실", number: "304")]
        )
        let actions = MapCatalogLogic.panelActions(catalogLoaded: true, building: building, fallbackGuide: false)
        view.apply(.init(title: "304호", caption: "제3공학관", isRoom: true, actions: actions))
        XCTAssertTrue(view.guideButton.isEnabled)
        XCTAssertTrue(view.roomsButton.isEnabled)
        XCTAssertFalse(view.roomsButton.isHidden)
        XCTAssertFalse(view.showAllButton.isHidden)
    }

    func testSelectionPanelWithoutCatalogDisablesRooms() {
        let view = MapSelectionPanelView()
        let actions = MapCatalogLogic.panelActions(catalogLoaded: false, building: nil, fallbackGuide: true)
        view.apply(.init(title: "제3공학관", caption: nil, isRoom: false, actions: actions))
        XCTAssertTrue(view.guideButton.isEnabled)
        XCTAssertFalse(view.roomsButton.isHidden)
        XCTAssertFalse(view.roomsButton.isEnabled)
    }

    func testSelectionPanelWithoutRoomsOrGuideShowsCaption() {
        let view = MapSelectionPanelView()
        let building = MapCatalogBuilding(seq: "315", name: "BMR센터", latitude: 1, longitude: 2, url: nil, rooms: [])
        let actions = MapCatalogLogic.panelActions(catalogLoaded: true, building: building, fallbackGuide: false)
        XCTAssertTrue(actions.showsNoInfo)
        view.apply(.init(title: "BMR센터", caption: nil, isRoom: false, actions: actions))
        XCTAssertTrue(view.guideButton.isHidden)
        XCTAssertTrue(view.roomsButton.isHidden)
        let caption = descendants(of: view).compactMap { $0 as? UILabel }.first { $0.accessibilityIdentifier == "map.no_info" }
        XCTAssertEqual(caption?.isHidden, false)
        XCTAssertEqual(caption?.text, String(localized: "map.building.no_info"))
        // Back on a building with rooms, the caption goes and the buttons return.
        let withRooms = MapCatalogBuilding(
            seq: "303", name: "제3공학관", latitude: 1, longitude: 2, url: nil, rooms: [MapCatalogRoom(name: "강의실", number: "101")]
        )
        view.apply(.init(
            title: "제3공학관", caption: nil, isRoom: false,
            actions: MapCatalogLogic.panelActions(catalogLoaded: true, building: withRooms, fallbackGuide: false)
        ))
        XCTAssertEqual(caption?.isHidden, true)
        XCTAssertTrue(view.roomsButton.isEnabled)
        XCTAssertFalse(view.guideButton.isHidden)
        XCTAssertFalse(view.guideButton.isEnabled)
    }

    func testRowCellAccessibilityLabel() {
        let cell = MapListRowCell(style: .default, reuseIdentifier: nil)
        cell.configure(.init(
            title: "304호 컴퓨터실습실", subtitle: "제3공학관", glyph: .door, selected: false, showsDivider: false,
            accessibilityLabel: String(format: String(localized: "map.c.result_room_a11y"), "제3공학관 304호"),
            translatesTitle: false
        ))
        XCTAssertTrue(cell.accessibilityLabel?.contains("제3공학관") == true)
        XCTAssertTrue(cell.accessibilityLabel?.contains("304") == true)
    }

    func testBrowseRowsListVisibleBuildingsUnderHeader() {
        let buildings = [
            MapBuilding(name: "제4공학관", latitude: 1, longitude: 2),
            MapBuilding(name: "학생복지관", latitude: 1, longitude: 3)
        ]
        let rows = MapSheetRow.rows(mode: .browse, buildings: buildings, query: "", search: .idle)
        XCTAssertEqual(rows.count, 3)
        guard case .header(_, let count, _) = rows[0] else { return XCTFail("header first") }
        XCTAssertEqual(count, 2)
        XCTAssertEqual(rows[1], .building(buildings[0], selected: false, divider: false, isResult: false))
        XCTAssertEqual(rows[2], .building(buildings[1], selected: false, divider: true, isResult: false))
    }

    func testSearchRowsSplitBuildingsAndRooms() {
        let building = MapBuilding(name: "제3공학관", latitude: 1, longitude: 2)
        let room = RoomItem(name: "컴퓨터실습실", number: "304", building: "제3공학관", latitude: 1, longitude: 2)
        let results = MapSearchResults(buildings: [building], rooms: [room])
        let rows = MapSheetRow.rows(mode: .searching, buildings: [], query: "공학", search: .done(results))
        XCTAssertEqual(rows.count, 4)
        XCTAssertEqual(rows[1], .building(building, selected: false, divider: false, isResult: true))
        XCTAssertEqual(rows[3], .room(room, divider: false))
        XCTAssertEqual(MapSheetRow.rows(mode: .searching, buildings: [], query: "x", search: .loading).count, 6)
        XCTAssertEqual(MapSheetRow.rows(mode: .searching, buildings: [], query: "x", search: .failed), [.failed])
        XCTAssertEqual(
            MapSheetRow.rows(mode: .searching, buildings: [], query: " x ", search: .done(.init(buildings: [], rooms: []))),
            [.empty(keyword: "x")]
        )
        XCTAssertEqual(MapSheetRow.rows(mode: .searching, buildings: [], query: "", search: .idle), [])
    }

    func testSearchRowsUseRealRoomTotalInHeader() {
        let room = RoomItem(name: "강의실", number: "301", building: "제3공학관", latitude: 1, longitude: 2)
        let results = MapSearchResults(buildings: [], rooms: [room], roomTotal: 460)
        let rows = MapSheetRow.rows(mode: .searching, buildings: [], query: "3", search: .done(results))
        guard case .header(_, let count, _) = rows[0] else { return XCTFail("header first") }
        XCTAssertEqual(count, 460)
        XCTAssertEqual(rows.count, 2)
    }

    func testEmptyQueryShowsRecentsOnlyInSearchMode() {
        let building = MapCatalogBuilding(
            seq: "303", name: "제3공학관", latitude: 1, longitude: 2, url: nil, rooms: [MapCatalogRoom(name: "강의실", number: "301")]
        )
        let match = MapCatalogRoomMatch(building: building, room: building.rooms[0])
        let recents: [MapRecentItem] = [.room(match), .building(building)]
        let rows = MapSheetRow.rows(mode: .searching, buildings: [], query: " ", search: .idle, recents: recents)
        XCTAssertEqual(rows, [
            .recentsHeader,
            .room(RoomItem(match), divider: false),
            .building(MapBuilding(building), selected: false, divider: true, isResult: true)
        ])
        XCTAssertEqual(MapSheetRow.rows(mode: .searching, buildings: [], query: "", search: .idle, recents: []), [])
        // A typed query shows results, not recents.
        let typed = MapSheetRow.rows(mode: .searching, buildings: [], query: "x", search: .failed, recents: recents)
        XCTAssertEqual(typed, [.failed])
        XCTAssertFalse(MapSheetRow.rows(mode: .browse, buildings: [], query: "", search: .idle, recents: recents).contains(.recentsHeader))
    }

    func testRecentsHeaderCellClears() {
        let cell = MapRecentsHeaderCell(style: .default, reuseIdentifier: nil)
        var cleared = false
        cell.onClear = { cleared = true }
        cell.clearButton.sendActions(for: .touchUpInside)
        XCTAssertTrue(cleared)
        XCTAssertEqual(cell.clearButton.accessibilityIdentifier, "map.recents_clear")
    }

    func testRoomsScreenOpensOnSelectedRoomFloor() {
        let building = MapCatalogBuilding(
            seq: "1", name: "제3공학관", latitude: 1, longitude: 2, url: nil,
            rooms: ["B01", "101", "102", "301", "304"].map { MapCatalogRoom(name: "강의실", number: $0) }
        )
        let screen = BuildingRoomsVC(building: building, selectedNumber: "304")
        var picked: MapCatalogRoom?
        screen.onSelectRoom = { picked = $0 }
        screen.loadViewIfNeeded()
        let table = descendants(of: screen.view).compactMap { $0 as? UITableView }.first
        XCTAssertEqual(table?.accessibilityIdentifier, "map.rooms.list")
        XCTAssertEqual(table?.numberOfRows(inSection: 0), 2)
        let chips = descendants(of: screen.view).filter { $0.accessibilityIdentifier?.hasPrefix("map.rooms.floor.") == true }
        XCTAssertEqual(chips.map(\.accessibilityLabel), ["지하 1층", "1층", "3층"])
        XCTAssertEqual(chips.map { $0.accessibilityTraits.contains(.selected) }, [false, false, true])
        guard let table else { return }
        screen.tableView(table, didSelectRowAt: IndexPath(row: 1, section: 0))
        XCTAssertEqual(picked?.number, "304")

        let plain = BuildingRoomsVC(building: building)
        plain.loadViewIfNeeded()
        let plainTable = descendants(of: plain.view).compactMap { $0 as? UITableView }.first
        XCTAssertEqual(plainTable?.numberOfRows(inSection: 0), 2)
        let selected = descendants(of: plain.view).first { $0.accessibilityIdentifier == "map.rooms.floor.1" }
        XCTAssertEqual(selected?.accessibilityTraits.contains(.selected), true)
    }

    func testRoomsScreenHidesSelectorForOneFloor() {
        let building = MapCatalogBuilding(
            seq: "1", name: "행복관", latitude: 1, longitude: 2, url: nil,
            rooms: ["01~12", "56~75"].map { MapCatalogRoom(name: "생활관", number: $0) }
        )
        let screen = BuildingRoomsVC(building: building)
        screen.loadViewIfNeeded()
        let bar = descendants(of: screen.view).compactMap { $0 as? MapFloorChipBarView }.first
        XCTAssertEqual(bar?.isHidden, true)
    }

    func testSheetLogic() {
        let span = MapSheetLogic.span(zoom: 16, size: CGSize(width: 512, height: 512), latitude: 0)
        XCTAssertEqual(span.longitudeDelta, 360 / 65536, accuracy: 1e-9)
        XCTAssertEqual(span.latitudeDelta, span.longitudeDelta, accuracy: 1e-9)
        let closer = MapSheetLogic.span(zoom: 17, size: CGSize(width: 512, height: 512), latitude: 0)
        XCTAssertEqual(closer.longitudeDelta, 360 / 131_072, accuracy: 1e-9)
        let found = [
            MapBuilding(name: "제3공학관", latitude: 1, longitude: 2),
            MapBuilding(name: "제3공학관", latitude: 1, longitude: 2),
            MapBuilding(name: "학술정보관", latitude: 1, longitude: 2)
        ]
        XCTAssertEqual(MapSheetLogic.matchBuildings(keyword: " 공학 ", in: found).map(\.name), ["제3공학관"])
        XCTAssertEqual(MapSheetLogic.matchBuildings(keyword: "", in: found), [])
        XCTAssertNil(MapSheetLogic.guideURL("  "))
        XCTAssertEqual(MapSheetLogic.guideURL("hanyang.ac.kr")?.absoluteString, "https://hanyang.ac.kr")
        XCTAssertEqual(MapSheetLogic.expandedHeight(containerHeight: 800, topInset: 100), 692)
        XCTAssertEqual(MapSheetLogic.expandedHeight(containerHeight: 300, topInset: 100), 261)
        XCTAssertEqual(MapSheetLogic.clusterDistance(from: 600), 500)
        XCTAssertEqual(MapSheetLogic.clusterDistance(from: 4000), 4000 / pow(2, 1.5), accuracy: 0.001)
    }

    func testMapEmptyCellKeywordPresentation() {
        let cell = SearchEmptyCellView(style: .default, reuseIdentifier: nil)
        cell.configure(keyword: "xyz")
        let visibleLabels = labels(in: cell.contentView).filter(isVisible)
        XCTAssertTrue(visibleLabels.contains { $0.text == String(localized: "map.c.empty_title") })
        XCTAssertTrue(visibleLabels.contains { $0.text?.contains("xyz") == true })
        XCTAssertTrue(cell.contentView.subviews.compactMap { $0 as? StateView }.first?.isHidden == true)
    }

    func testMapEmptyCellFailurePresentation() {
        let cell = SearchEmptyCellView(style: .default, reuseIdentifier: nil)
        cell.configureFailure()
        let visibleLabels = labels(in: cell.contentView).filter(isVisible)
        XCTAssertTrue(visibleLabels.contains { $0.text == String(localized: "map.c.failed_title") })
        XCTAssertFalse(visibleLabels.contains { $0.text?.contains("xyz") == true })
    }

    func testMapEmptyCellLegacyConfigureShowsStateView() {
        let cell = SearchEmptyCellView(style: .default, reuseIdentifier: nil)
        cell.configure(.empty(message: "m"))
        XCTAssertFalse(cell.contentView.subviews.compactMap { $0 as? StateView }.first?.isHidden ?? true)
    }

    func testSkeletonCellLaysOutWithDistinctWidths() {
        let cell = MapSearchSkeletonCellView(style: .default, reuseIdentifier: nil)
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 80))
        host.addSubview(cell)
        cell.frame = host.bounds
        cell.configure(index: 0, isFirst: true, isLast: false)
        host.setNeedsLayout()
        host.layoutIfNeeded()
        let stack = verticalStack(in: cell.contentView)
        let firstWidth = stack?.arrangedSubviews.first?.bounds.width
        let stackWidth = stack?.bounds.width

        cell.configure(index: 1, isFirst: false, isLast: true)
        host.setNeedsLayout()
        host.layoutIfNeeded()
        let secondWidth = verticalStack(in: cell.contentView)?.arrangedSubviews.first?.bounds.width
        XCTAssertNotNil(firstWidth)
        XCTAssertNotNil(secondWidth)
        XCTAssertNotEqual(firstWidth, secondWidth)
        XCTAssertTrue((firstWidth ?? 0) < (stackWidth ?? 0))
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews + view.subviews.flatMap(descendants(of:))
    }

    private func labels(in view: UIView) -> [UILabel] {
        ([view] + view.subviews.flatMap(labels(in:))).compactMap { $0 as? UILabel }
    }

    private func verticalStack(in view: UIView) -> UIStackView? {
        if let stack = view as? UIStackView, stack.axis == .vertical, stack.arrangedSubviews.count == 2 {
            return stack
        }
        for subview in view.subviews {
            if let stack = verticalStack(in: subview) { return stack }
        }
        return nil
    }

    private func isVisible(_ label: UILabel) -> Bool {
        var current: UIView? = label
        while let view = current {
            if view.isHidden { return false }
            current = view.superview
        }
        return true
    }
}
