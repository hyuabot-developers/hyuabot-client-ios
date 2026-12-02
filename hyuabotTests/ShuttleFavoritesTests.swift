//
//  ShuttleFavoritesTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class ShuttleFavoritesTests: XCTestCase {
    private var suiteNames: [String] = []

    override func setUp() async throws {
        try await super.setUp()
        ShuttleFavoritesModePolicy.resetProcessMemory()
    }

    override func tearDown() async throws {
        for name in suiteNames {
            UserDefaults().removePersistentDomain(forName: name)
        }
        suiteNames.removeAll()
        ShuttleFavoritesModePolicy.resetProcessMemory()
        try await super.tearDown()
    }

    private func makeDefaults(_ name: String = #function) throws -> UserDefaults {
        let suiteName = "ShuttleFavoritesTests.\(name)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        suiteNames.append(suiteName)
        return defaults
    }

    // MARK: - Keys

    func testKeyRoundTripsInAndroidFormat() throws {
        let favorite = try XCTUnwrap(ShuttleFavorite(stop: .dormiotryOut, destination: "STATION"))
        XCTAssertEqual(favorite.key, "dormitory_o|STATION")
        XCTAssertEqual(ShuttleFavorite.from("dormitory_o|STATION"), favorite)
        XCTAssertEqual(ShuttleFavorite.from("jungang_stn|CAMPUS")?.stop, .jungangStation)
        XCTAssertEqual(ShuttleFavorite.from("station|JUNGANG")?.section, 2)
        XCTAssertEqual(ShuttleFavorite.from("shuttlecock_i|CAMPUS")?.section, 0)
    }

    func testEveryValidPairParsesAndInvalidKeysAreDropped() {
        let valid = [
            "dormitory_o|STATION", "dormitory_o|TERMINAL", "dormitory_o|JUNGANG",
            "shuttlecock_o|STATION", "shuttlecock_o|TERMINAL", "shuttlecock_o|JUNGANG",
            "station|CAMPUS", "station|TERMINAL", "station|JUNGANG",
            "terminal|CAMPUS", "jungang_stn|CAMPUS", "shuttlecock_i|CAMPUS"
        ]
        XCTAssertEqual(valid.compactMap(ShuttleFavorite.from).map(\.key), valid)
        for key in ["terminal|STATION", "unknown|CAMPUS", "dormitory_o", "dormitory_o|", "dormitory_o|STATION|x", "station|STATION"] {
            XCTAssertNil(ShuttleFavorite.from(key), key)
        }
    }

    func testListOrdersByStopThenCardAndDropsInvalidKeys() {
        let list = ShuttleFavorite.list([
            "station|JUNGANG", "dormitory_o|TERMINAL", "station|CAMPUS", "dormitory_o|STATION", "bad", "station|CAMPUS"
        ])
        XCTAssertEqual(list.map(\.key), ["dormitory_o|STATION", "dormitory_o|TERMINAL", "station|CAMPUS", "station|JUNGANG"])
    }

    func testBareNamesForHeadersAndSpokenLabels() throws {
        let favorite = try XCTUnwrap(ShuttleFavorite.from("station|CAMPUS"))
        XCTAssertEqual(favorite.stopName, String(localized: "shuttle.stop.station"))
        XCTAssertEqual(favorite.directionName, String(localized: "shuttle.realtime.favorite.direction.campus"))
        XCTAssertEqual(ShuttleFavorite.from("dormitory_o|JUNGANG")?.directionName, String(localized: "shuttle.stop.jungang.station"))
    }

    // MARK: - Store

    func testToggleAddsRemovesAndPersists() throws {
        let defaults = try makeDefaults()
        let store = ShuttleFavoritesStore(defaults: defaults)
        XCTAssertTrue(store.favorites.isEmpty)
        let station = try XCTUnwrap(ShuttleFavorite.from("station|JUNGANG"))
        let dormitory = try XCTUnwrap(ShuttleFavorite.from("dormitory_o|STATION"))

        store.toggle(station)
        store.toggle(dormitory)
        XCTAssertEqual(store.favorites, [dormitory, station])
        XCTAssertTrue(store.contains(station))
        XCTAssertEqual(Set(defaults.stringArray(forKey: ShuttleFavoritesStore.storageKey) ?? []), [station.key, dormitory.key])

        // A new store reads what the previous one saved.
        XCTAssertEqual(ShuttleFavoritesStore(defaults: defaults).favorites, [dormitory, station])

        store.toggle(station)
        XCTAssertEqual(store.favorites, [dormitory])
        XCTAssertFalse(store.contains(station))
        XCTAssertEqual(defaults.stringArray(forKey: ShuttleFavoritesStore.storageKey), [dormitory.key])
    }

    func testToggleRemovesDuplicatedStoredKeysAndChangesEmit() throws {
        let defaults = try makeDefaults()
        defaults.set(["terminal|CAMPUS", "terminal|CAMPUS", "bad|KEY"], forKey: ShuttleFavoritesStore.storageKey)
        let store = ShuttleFavoritesStore(defaults: defaults)
        XCTAssertEqual(store.favorites.map(\.key), ["terminal|CAMPUS"])

        var emitted: [[String]] = []
        let subscription = store.changes.subscribe(onNext: { emitted.append($0.map(\.key)) })
        defer { subscription.dispose() }
        store.toggle(try XCTUnwrap(ShuttleFavorite.from("terminal|CAMPUS")))

        XCTAssertTrue(store.favorites.isEmpty)
        XCTAssertEqual(emitted, [["terminal|CAMPUS"], []])
        XCTAssertEqual(defaults.stringArray(forKey: ShuttleFavoritesStore.storageKey), ["bad|KEY"])
    }

    // MARK: - Mode policy (Android ShuttleViewModelTest favorites tests)

    func testSavedFavoritesOpenTheFavoritesTabByDefault() {
        let policy = ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false)
        XCTAssertTrue(policy.isFavoritesMode)
    }

    func testWithoutFavoritesTheStopScreenStaysAndAddingOneDoesNotSwitch() {
        var policy = ShuttleFavoritesModePolicy(hasFavorites: false, deepLinkStop: false)
        XCTAssertFalse(policy.isFavoritesMode)
        XCTAssertFalse(policy.onFavoritesChanged(hasFavorites: true))
        XCTAssertFalse(policy.isFavoritesMode)
    }

    func testChoosingAStopOrNearestLeavesFavoritesAndTheTabCanBeReselected() {
        var policy = ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false)
        XCTAssertTrue(policy.isFavoritesMode)
        policy.selectStop()
        XCTAssertFalse(policy.isFavoritesMode)
        policy.selectFavorites(hasFavorites: true)
        XCTAssertTrue(policy.isFavoritesMode)
        policy.returnToNearest()
        XCTAssertFalse(policy.isFavoritesMode)
        policy.selectFavorites(hasFavorites: false)
        XCTAssertFalse(policy.isFavoritesMode)
    }

    func testRemovingTheLastFavoriteFallsBackToTheStopScreen() {
        var policy = ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false)
        XCTAssertFalse(policy.onFavoritesChanged(hasFavorites: true))
        XCTAssertTrue(policy.isFavoritesMode)
        XCTAssertTrue(policy.onFavoritesChanged(hasFavorites: false))
        XCTAssertFalse(policy.isFavoritesMode)
    }

    func testFavoritesTabSurvivesANewScreenInTheSameProcess() {
        var first = ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false)
        XCTAssertTrue(ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false).isFavoritesMode)

        // After choosing a stop, a new screen stays on stops instead of switching back to favorites.
        first.selectStop()
        XCTAssertFalse(ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false).isFavoritesMode)
    }

    func testFirstReadWithoutFavoritesStillDecidesTheMode() {
        var first = ShuttleFavoritesModePolicy(hasFavorites: false, deepLinkStop: false)
        first.onFavoritesChanged(hasFavorites: true)
        // The process already decided on stops, so a later screen does not jump to favorites.
        XCTAssertFalse(ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false).isFavoritesMode)
    }

    func testADeepLinkOverridesFavorites() {
        let policy = ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: true)
        XCTAssertFalse(policy.isFavoritesMode)
        XCTAssertFalse(ShuttleFavoritesModePolicy(hasFavorites: true, deepLinkStop: false).isFavoritesMode)
    }
}
