//
//  ShuttleFavoritesComponentTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class ShuttleFavoritesComponentTests: XCTestCase {
    func testFavoritesTabShowsOnlyWithFavoritesAndClearsStopSelection() throws {
        let header = ShuttleRealtimeListHeaderView(stopTitles: ["North", "South", "West"])
        let track = try XCTUnwrap(header.favoritesButton.superview)
        XCTAssertEqual(header.favoritesButton.accessibilityIdentifier, "shuttle.favorites.tab")
        XCTAssertTrue(track.isHidden)

        header.setFavorites(visible: true, selected: false)
        XCTAssertFalse(track.isHidden)
        XCTAssertFalse(header.favoritesButton.accessibilityTraits.contains(.selected))
        XCTAssertEqual(header.segmentView.selectedIndex, 0)

        var selections = 0
        header.onSelectFavorites = { selections += 1 }
        header.favoritesButton.sendActions(for: .touchUpInside)
        XCTAssertEqual(selections, 1)

        header.setFavorites(visible: true, selected: true)
        XCTAssertTrue(header.isFavoritesSelected)
        XCTAssertTrue(header.favoritesButton.accessibilityTraits.contains(.selected))
        XCTAssertEqual(header.segmentView.selectedIndex, -1)

        header.setFavorites(visible: false, selected: false)
        XCTAssertTrue(track.isHidden)
        XCTAssertFalse(header.isFavoritesSelected)
    }

    func testFavoritesLocationStateHidesStopInfoAndPresence() throws {
        let header = ShuttleRealtimeListHeaderView(stopTitles: ["North", "South", "West"])
        let locationButton = try XCTUnwrap(
            descendants(of: header).compactMap { $0 as? UIButton }.first { $0.accessibilityIdentifier == "shuttle.location.source" }
        )
        header.setLocationSource(.nearest)
        XCTAssertFalse(locationButton.isEnabled)
        XCTAssertFalse(header.stopInfoButton.isHidden)

        header.setPresence(text: "3", accessibilityLabel: "3 viewers", dotColor: .systemGreen)
        header.setLocationSource(.favorites)
        let pill = try XCTUnwrap(descendants(of: header).first { $0.accessibilityLabel == "3 viewers" })
        XCTAssertTrue(pill.isHidden)
        XCTAssertTrue(header.stopInfoButton.isHidden)
        XCTAssertTrue(locationButton.isEnabled)
        XCTAssertEqual(locationButton.accessibilityLabel, String(localized: "shuttle.realtime.location.favorites.a11y"))
        let locationLabel = try XCTUnwrap(
            descendants(of: header).compactMap { $0 as? UILabel }
                .first { $0.text == String(localized: "shuttle.realtime.location.nearest") }
        )
        XCTAssertEqual(locationLabel.textColor, SettingsStyle.Color.commuterFaint)
        // Presence updates stay hidden until a stop is chosen again.
        header.setPresence(text: "4", accessibilityLabel: "3 viewers", dotColor: .systemGreen)
        XCTAssertTrue(pill.isHidden)

        header.setLocationSource(.manual)
        XCTAssertFalse(header.stopInfoButton.isHidden)
        XCTAssertEqual(locationButton.accessibilityLabel, String(localized: "shuttle.realtime.location.manual"))
    }

    func testSegmentClearSelectionAllowsRetappingThePreviousStop() throws {
        let segment = SubwaySegmentView(buttonIdentifierPrefix: "test", columns: 3)
        segment.configure(items: ["A", "B", "C"].map { SubwaySegmentView.Item(title: $0, dotColors: [], count: nil) }, selected: 1)
        var selected: [Int] = []
        segment.onSelect = { selected.append($0) }
        let button = try XCTUnwrap(segment.button(at: 1) as? UIButton)
        button.sendActions(for: .touchUpInside)
        XCTAssertEqual(selected, [])

        segment.clearSelection()
        XCTAssertFalse(button.accessibilityTraits.contains(.selected))
        button.sendActions(for: .touchUpInside)
        XCTAssertEqual(selected, [1])
        XCTAssertEqual(segment.selectedIndex, 1)
    }

    func testFavoritesTabTitlesCardsWithStopAndDirection() throws {
        let suiteName = "ShuttleComponentTests.favoritesTab"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = ShuttleFavoritesStore(defaults: defaults)
        let favorites = ShuttleFavorite.list(["station|CAMPUS", "dormitory_o|TERMINAL"])
        favorites.forEach(store.toggle)

        let tab = ShuttleRealtimeTabVC(
            stopID: .dormiotryOut,
            refreshMethod: {},
            showEntireTimetable: { _, _ in },
            showViaVCByOrder: { _ in },
            showViaVCByDestination: { _ in },
            showStopVC: { _ in },
            showBusAlternativeStop: { _, _ in },
            showAlarmVC: { _, _ in },
            favorites: favorites,
            favoritesStore: store
        )
        tab.loadViewIfNeeded()
        XCTAssertTrue(tab.isFavorites)
        XCTAssertEqual(tab.sections, [
            ShuttleRealtimeSectionRef(stop: .dormiotryOut, section: 1),
            ShuttleRealtimeSectionRef(stop: .station, section: 0)
        ])
        let table = tab.visibleTableView
        XCTAssertEqual(tab.numberOfSections(in: table), 2)
        let header = try XCTUnwrap(tab.tableView(table, viewForHeaderInSection: 1) as? ShuttleRealtimeHeaderView)
        let station = String(localized: "shuttle.stop.station")
        let campus = String(localized: "shuttle.realtime.favorite.direction.campus")
        let title = String(format: String(localized: "shuttle.realtime.favorite.header.%@.%@"), station, campus)
        XCTAssertTrue(visibleTexts(header).contains(title))
        let spoken = String(format: String(localized: "shuttle.realtime.favorite.a11y_name.%@.%@"), station, campus)
        XCTAssertTrue(descendants(of: header).contains { $0.accessibilityLabel == spoken })
        XCTAssertEqual(
            header.favoriteButton.accessibilityLabel,
            String(format: String(localized: "shuttle.realtime.favorite.remove.a11y.%@"), spoken)
        )

        tab.updateSections(Array(favorites.prefix(1)))
        XCTAssertEqual(tab.numberOfSections(in: table), 1)
    }

    private func visibleTexts(_ view: UIView) -> [String] {
        descendants(of: view)
            .compactMap { $0 as? UILabel }
            .filter { !$0.isHidden }
            .compactMap(\.text)
            .filter { !$0.isEmpty }
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
