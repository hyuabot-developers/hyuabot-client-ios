//
//  IndoorOutdoorRouteTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

/// The route screen: the walk outdoors between two buildings, a room counting as its building.
final class IndoorOutdoorRouteTests: XCTestCase {
    private let store = IndoorMapStore.shared

    private func route(_ origin: IndoorRoutePlace, _ destination: IndoorRoutePlace) throws -> IndoorOutdoorRoute? {
        IndoorOutdoorRouteLogic.route(from: origin, to: destination, campus: try XCTUnwrap(store.campus)) {
            self.store.outdoorRoute(from: $0, to: $1)
        }
    }

    /// Two buildings, each with a pin on its own path node, and a third without a pin.
    private func campus(pinPath: Int = 0) -> IndoorCampus {
        IndoorCampus(
            version: 1, attribution: "",
            buildings: [
                IndoorCampusBuilding(id: "A", name: "A", indoor: false, pin: IndoorPin(lat: 37.5, lon: 126.5, path: pinPath, metres: 5)),
                IndoorCampusBuilding(id: "B", name: "B", indoor: false, pin: IndoorPin(lat: 37.6, lon: 126.6, path: 1, metres: 5)),
                IndoorCampusBuilding(id: "C", name: "C", indoor: false, pin: nil)
            ],
            paths: IndoorPaths(
                nodes: [IndoorCoordinate(latitude: 37, longitude: 126), IndoorCoordinate(latitude: 38, longitude: 127)],
                edges: [IndoorPathEdge(from: 0, to: 1, metres: 100)]
            )
        )
    }

    func testARoomCountsAsItsBuilding() throws {
        XCTAssertEqual(IndoorOutdoorRouteLogic.routed(IndoorRoutePlace(building: "303", room: "301")), IndoorRoutePlace(building: "303"))
        let rooms = try route(IndoorRoutePlace(building: "303", room: "301"), IndoorRoutePlace(building: "305", room: "101"))
        let buildings = try route(IndoorRoutePlace(building: "303"), IndoorRoutePlace(building: "305"))
        XCTAssertNotNil(rooms)
        XCTAssertEqual(rooms, buildings)
    }

    func testTheRouterIsAskedForTheBuildingsOnly() {
        var asked: [IndoorRoutePlace] = []
        _ = IndoorOutdoorRouteLogic.route(
            from: IndoorRoutePlace(building: "A", room: "101"), to: IndoorRoutePlace(building: "B", room: "9"), campus: campus()
        ) { origin, destination in
            asked = [origin, destination]
            return nil
        }
        XCTAssertEqual(asked, [IndoorRoutePlace(building: "A"), IndoorRoutePlace(building: "B")])
    }

    func testTheWalkIsTheOutdoorLegOfTheBuildingRoute() throws {
        let ends = (IndoorRoutePlace(building: "303"), IndoorRoutePlace(building: "305"))
        let found = try XCTUnwrap(store.outdoorRoute(from: ends.0, to: ends.1))
        // Rooms are dropped before the router is asked, and it gets no drawings: one leg, outdoors.
        XCTAssertEqual(store.outdoorRoute(from: IndoorRoutePlace(building: "303", room: "301"), to: ends.1), found)
        XCTAssertEqual(found.legs.count, 1)
        XCTAssertFalse(found.originOnDrawing)
        XCTAssertFalse(found.destinationOnDrawing)
        guard case let .outdoor(points, metres) = try XCTUnwrap(found.legs.first) else { return XCTFail("one outdoor leg") }
        let shown = try route(IndoorRoutePlace(building: "303", room: "301"), IndoorRoutePlace(building: "305", room: "101"))
        XCTAssertEqual(shown, .walk(points: points, metres: metres))
        XCTAssertEqual(metres, found.metres, accuracy: 0.001)
    }

    func testTheMarkersStandAtTheEndsOfTheLineWhichAreDoors() throws {
        let campus = try XCTUnwrap(store.campus)
        let shown = try route(IndoorRoutePlace(building: "101", room: "101"), IndoorRoutePlace(building: "305"))
        guard case .walk(let points, _) = shown else { return XCTFail("a walk") }
        let marks = try XCTUnwrap(IndoorOutdoorRouteLogic.markers(points))
        XCTAssertEqual(marks.start, points.first)
        XCTAssertEqual(marks.end, points.last)
        XCTAssertGreaterThan(points.count, 1)
        /// The outdoor path nodes a building's pin and exits join: its doors on the map.
        func doors(_ id: String) throws -> [IndoorCoordinate] {
            let building = try XCTUnwrap(campus.building(id: id))
            return ([building.pin?.path].compactMap { $0 } + building.exits.map(\.path)).map { campus.paths.nodes[$0] }
        }
        XCTAssertTrue(try doors("101").contains(marks.start))
        XCTAssertTrue(try doors("305").contains(marks.end))
    }

    func testNoPointsHaveNoMarkers() {
        XCTAssertNil(IndoorOutdoorRouteLogic.markers([]))
        let point = IndoorCoordinate(latitude: 37, longitude: 126)
        XCTAssertEqual(IndoorOutdoorRouteLogic.markers([point])?.start, point)
        XCTAssertEqual(IndoorOutdoorRouteLogic.markers([point])?.end, point)
    }

    func testTwoRoomsOfOneBuildingAreTheSameBuilding() throws {
        let campus = try XCTUnwrap(store.campus)
        let pin = try XCTUnwrap(campus.building(id: "305")?.pin)
        let shown = try route(IndoorRoutePlace(building: "305", room: "301"), IndoorRoutePlace(building: "305", room: "128"))
        XCTAssertEqual(shown, .sameBuilding(door: campus.paths.nodes[pin.path]))
        XCTAssertEqual(try route(IndoorRoutePlace(building: "305"), IndoorRoutePlace(building: "305")), shown)
        XCTAssertNotEqual(String(localized: "map.route.same_building"), "map.route.same_building")
    }

    func testTheSameBuildingDoesNotAskTheRouter() {
        var asked = false
        let shown = IndoorOutdoorRouteLogic.route(
            from: IndoorRoutePlace(building: "A", room: "1"), to: IndoorRoutePlace(building: "A", room: "2"), campus: campus()
        ) { _, _ in
            asked = true
            return nil
        }
        XCTAssertFalse(asked)
        XCTAssertEqual(shown, .sameBuilding(door: IndoorCoordinate(latitude: 37, longitude: 126)))
    }

    func testARouteWithoutAnOutdoorLegIsTheSameBuilding() {
        let indoors = IndoorRoute(
            metres: 3, legs: [.indoor(building: "A", floor: 0, points: [], metres: 3), .outdoor(points: [], metres: 0)],
            connectors: [.exit], originOnDrawing: true, destinationOnDrawing: true
        )
        let shown = IndoorOutdoorRouteLogic.route(
            from: IndoorRoutePlace(building: "A"), to: IndoorRoutePlace(building: "B"), campus: campus()
        ) { _, _ in indoors }
        XCTAssertEqual(shown, .sameBuilding(door: IndoorCoordinate(latitude: 37, longitude: 126)))
    }

    func testNoWayAndUnknownBuildingsShowNothing() {
        let places = (IndoorRoutePlace(building: "A"), IndoorRoutePlace(building: "B"))
        XCTAssertNil(IndoorOutdoorRouteLogic.route(from: places.0, to: places.1, campus: campus()) { _, _ in nil })
        let unknown = IndoorRoutePlace(building: "Z")
        let refused: (IndoorRoutePlace, IndoorRoutePlace) -> IndoorRoute? = { _, _ in
            XCTFail("the router is not asked")
            return nil
        }
        XCTAssertNil(IndoorOutdoorRouteLogic.route(from: unknown, to: places.1, campus: campus(), find: refused))
        XCTAssertNil(IndoorOutdoorRouteLogic.route(from: places.0, to: unknown, campus: campus(), find: refused))
        XCTAssertNil(IndoorOutdoorRouteLogic.route(from: unknown, to: unknown, campus: campus(), find: refused))
    }

    func testTheDoorOfABuilding() throws {
        let plain = campus()
        XCTAssertEqual(
            IndoorOutdoorRouteLogic.door(of: try XCTUnwrap(plain.building(id: "B")), campus: plain),
            IndoorCoordinate(latitude: 38, longitude: 127)
        )
        // A pin that names no path node is marked where it is; a building without a pin is not marked.
        let loose = campus(pinPath: 9)
        XCTAssertEqual(
            IndoorOutdoorRouteLogic.door(of: try XCTUnwrap(loose.building(id: "A")), campus: loose),
            IndoorCoordinate(latitude: 37.5, longitude: 126.5)
        )
        XCTAssertNil(IndoorOutdoorRouteLogic.door(of: try XCTUnwrap(plain.building(id: "C")), campus: plain))
    }

    func testEveryPairOfBuildingsHasOneOutdoorLegOrNone() throws {
        let campus = try XCTUnwrap(store.campus)
        let ids = campus.buildings.filter { $0.pin != nil }.map(\.id)
        let first = try XCTUnwrap(ids.first)
        for id in ids.dropFirst() {
            let ends = (IndoorRoutePlace(building: first), IndoorRoutePlace(building: id))
            guard let found = store.outdoorRoute(from: ends.0, to: ends.1) else { continue }
            XCTAssertEqual(found.legs.count, 1, id)
            guard case .outdoor = found.legs[0] else { return XCTFail("\(id): the leg is outdoors") }
        }
    }

    func testAFoundRouteIsLoggedOncePerPairOfBuildings() {
        XCTAssertEqual(IndoorOutdoorRouteLogic.pairKey("303", "305"), IndoorOutdoorRouteLogic.pairKey("305", "303"))
        XCTAssertNotEqual(IndoorOutdoorRouteLogic.pairKey("303", "305"), IndoorOutdoorRouteLogic.pairKey("303", "101"))
        let parameters = AnalyticsManager.routeFoundParameters(destinationID: "305")
        XCTAssertEqual(parameters[AnalyticsParameter.destinationID] as? String, "305")
        XCTAssertEqual(parameters[AnalyticsParameter.sourceScreen] as? String, "map_route")
        XCTAssertEqual(parameters[AnalyticsParameter.schemaVersion] as? String, analyticsSchemaVersion)
        XCTAssertEqual(parameters.count, 3)
        // A result has its own event; it is not one of the things a user selects.
        XCTAssertEqual(analyticsEventMapRouteFound, "map_route_found")
        XCTAssertFalse(AnalyticsItem.allCases.map(\.rawValue).contains(analyticsEventMapRouteFound))
    }

    func testABuildingIsARouteEndWithoutTheServerCatalog() throws {
        let place = try XCTUnwrap(store.place(buildingNamed: "제5공학관", room: "101"))
        XCTAssertEqual(place, IndoorPlace(buildingID: "305", buildingName: "제5공학관", roomNumber: "101"))
        XCTAssertEqual(store.place(buildingNamed: "제5공학관")?.roomNumber, nil)
        XCTAssertNil(store.place(buildingNamed: "no such building"))
    }

    func testAnEndIsWrittenWithTheNameItIsGiven() {
        let room = IndoorPlace(buildingID: "303", buildingName: "제3공학관", roomNumber: "301")
        XCTAssertEqual(room.title, room.title(building: "제3공학관"))
        XCTAssertTrue(room.title(building: "Engineering Building 3").hasPrefix("Engineering Building 3"))
        let building = IndoorPlace(buildingID: "303", buildingName: "제3공학관")
        XCTAssertEqual(building.title(building: "Engineering Building 3"), "Engineering Building 3")
    }

    func testTheSummaryIsTheLengthOfTheWalk() {
        XCTAssertEqual(
            IndoorRouteText.summary(metres: 254.6),
            String(format: String(localized: "map.route.summary"), 255, IndoorMapLogic.walkingMinutes(metres: 254.6))
        )
    }
}
