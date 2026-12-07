//
//  ShuttleFavoritesTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

final class ShuttleFavoritesTests: XCTestCase {
    func testKeysMatchAndroidFormat() {
        XCTAssertEqual(ShuttleStopDirection(stop: .dormiotryOut, section: 0)?.favoriteKey, "dormitory_o|STATION")
        XCTAssertEqual(ShuttleStopDirection(stop: .station, section: 0)?.favoriteKey, "station|CAMPUS")
        XCTAssertEqual(ShuttleStopDirection(stop: .station, section: 2)?.favoriteKey, "station|JUNGANG")
        XCTAssertEqual(ShuttleStopDirection(stop: .shuttlecockIn, section: 0)?.favoriteKey, "shuttlecock_i|CAMPUS")
    }

    func testKeysRoundTripForEveryDirection() {
        for stop in ShuttleStopDirection.stopOrder {
            for direction in ShuttleStopDirection.all(of: stop) {
                XCTAssertEqual(ShuttleStopDirection(favoriteKey: direction.favoriteKey), direction)
            }
        }
    }

    func testRejectsUnknownKeysAndDirectionsTheStopDoesNotHave() {
        XCTAssertNil(ShuttleStopDirection(favoriteKey: "unknown|STATION"))
        XCTAssertNil(ShuttleStopDirection(favoriteKey: "terminal|STATION"))
        XCTAssertNil(ShuttleStopDirection(favoriteKey: "dormitory_o|CAMPUS"))
        XCTAssertNil(ShuttleStopDirection(favoriteKey: "dormitory_o"))
        XCTAssertNil(ShuttleStopDirection(favoriteKey: "dormitory_o|STATION|x"))
        XCTAssertNil(ShuttleStopDirection(stop: .terminal, section: 1))
    }

    func testFavoritesAreDedupedAndSortedByStopThenCard() {
        let favorites = ShuttleStopDirection.favorites(from: [
            "shuttlecock_i|CAMPUS",
            "station|JUNGANG",
            "dormitory_o|TERMINAL",
            "station|CAMPUS",
            "dormitory_o|TERMINAL",
            "bogus"
        ])
        XCTAssertEqual(favorites.map(\.favoriteKey), [
            "dormitory_o|TERMINAL",
            "station|CAMPUS",
            "station|JUNGANG",
            "shuttlecock_i|CAMPUS"
        ])
    }

    @MainActor
    func testStoreTogglesAndNotifies() throws {
        let suite = "ShuttleFavoritesTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = ShuttleFavoriteStore(defaults: defaults)
        let terminal = try XCTUnwrap(ShuttleStopDirection(stop: .terminal, section: 0))
        let dormitory = try XCTUnwrap(ShuttleStopDirection(stop: .dormiotryOut, section: 1))

        let notified = expectation(forNotification: ShuttleFavoriteStore.didChange, object: store)
        store.toggle(terminal)
        wait(for: [notified], timeout: 1)
        store.toggle(dormitory)
        XCTAssertEqual(store.favorites, [dormitory, terminal])
        XCTAssertEqual(defaults.stringArray(forKey: ShuttleFavoriteStore.storageKey), ["dormitory_o|TERMINAL", "terminal|CAMPUS"])

        store.toggle(dormitory)
        XCTAssertEqual(store.favorites, [terminal])
        XCTAssertFalse(store.contains(dormitory))
    }
}
