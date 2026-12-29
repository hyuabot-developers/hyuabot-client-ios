//
//  IndoorMapTests.swift
//  hyuabotTests
//

import CoreGraphics
@testable import hyuabot
import XCTest

private struct CasePlace: Decodable {
    let building: String
    let room: String?
}

private struct RouteCase: Decodable {
    let from: CasePlace
    let to: CasePlace
    let metres: Double?
}

private struct RouteCases: Decodable {
    let version: Int
    let stairsMetres: Double
    let elevatorMetres: Double
    let toleranceMetres: Double
    let cases: [RouteCase]

    enum CodingKeys: String, CodingKey {
        case version, cases
        case stairsMetres = "stairs_m"
        case elevatorMetres = "elevator_m"
        case toleranceMetres = "tolerance_m"
    }
}

/// A campus and a building small enough to work out by hand.
private enum IndoorFixture {
    /// The shared cases hold no pair without a way, so the rule is checked on a small campus:
    /// A and B hang on path nodes 0 and 1, C on node 2 which nothing reaches, D has no pin.
    static func smallCampus() -> IndoorCampus {
        func building(_ id: String, path: Int?) -> IndoorCampusBuilding {
            IndoorCampusBuilding(
                id: id, name: id, indoor: false,
                pin: path.map { IndoorPin(lat: 37 + Double($0), lon: 126, path: $0, metres: 5) }
            )
        }
        return IndoorCampus(
            version: 1, attribution: "test",
            buildings: [building("A", path: 0), building("B", path: 1), building("C", path: 2), building("D", path: nil)],
            paths: IndoorPaths(
                nodes: [0, 1, 2].map { IndoorCoordinate(latitude: 37, longitude: 126 + Double($0)) },
                edges: [IndoorPathEdge(from: 0, to: 1, metres: 100)]
            )
        )
    }

    /// Two floors, 0.5 m per pixel. Floor 0: room 001 – corridor – stairs, and an exit. Floor 1: stairs – room 101.
    /// A third floor is only passed on the way up to room 201.
    static func smallBuilding() -> IndoorBuilding {
        func room(_ number: String, x: Int) -> IndoorSpace {
            IndoorSpace(
                kind: .room,
                polygon: [(x - 10, 0), (x + 10, 0), (x + 10, 20), (x - 10, 20)].map { IndoorPoint(x: $0.0, y: $0.1) },
                rooms: [IndoorRoom(number: number, name: "Room \(number)", x: x, y: 10)]
            )
        }
        func floor(_ index: Int, room number: String?) -> IndoorFloor {
            var nodes = [IndoorNode(x: 100, y: 30, kind: "stairs"), IndoorNode(x: 0, y: 30, kind: "exit")]
            var edges = [[0, 1]]
            if number != nil {
                nodes.append(IndoorNode(x: 40, y: 10, kind: "room", space: 0, approx: true))
                edges.append([0, 2])
            }
            return IndoorFloor(
                index: index, name: "\(index)", short: "\(index + 1)F", level: Double(index + 1), width: 200, height: 100,
                metresPerPixel: index == 0 ? 0.5 : nil, geo: nil, corridors: [], spaces: number.map { [room($0, x: 40)] } ?? [],
                nodes: nodes, edges: edges
            )
        }
        return IndoorBuilding(
            version: 1, id: "A", name: "A",
            floors: [floor(0, room: "001"), floor(1, room: nil), floor(2, room: "201")],
            links: [
                IndoorLink(kind: "stairs", from: [0, 0], to: [1, 0], floors: 1),
                IndoorLink(kind: "stairs", from: [1, 0], to: [2, 0], floors: 1),
                IndoorLink(kind: "elevator", from: [0, 0], to: [2, 0], floors: 2)
            ]
        )
    }

    static func smallRouter() -> IndoorRouter {
        let campus = IndoorCampus(
            version: 1, attribution: "test",
            buildings: [
                IndoorCampusBuilding(
                    id: "A", name: "A", indoor: true,
                    exits: [IndoorExit(floor: 0, node: 1, lat: 37.1, lon: 126.1, path: 0, metres: 4)],
                    pin: IndoorPin(lat: 37.2, lon: 126.2, path: 0, metres: 7)
                ),
                IndoorCampusBuilding(id: "B", name: "B", indoor: false, pin: IndoorPin(lat: 37.3, lon: 126.3, path: 1, metres: 6))
            ],
            paths: IndoorPaths(
                nodes: [IndoorCoordinate(latitude: 37, longitude: 126), IndoorCoordinate(latitude: 37, longitude: 127)],
                edges: [IndoorPathEdge(from: 0, to: 1, metres: 50)]
            )
        )
        let building = smallBuilding()
        return IndoorRouter(campus: campus) { $0 == "A" ? building : nil }
    }
}

/// The bundled indoor data (format version 1) and the router, against the cases shared with the reference
/// router in `IndoorRouteCases.json` (`route_cases.json` of the data export).
final class IndoorMapTests: XCTestCase {
    private let store = IndoorMapStore.shared

    private func routeCases() throws -> RouteCases {
        let url = try XCTUnwrap(Bundle(for: IndoorMapTests.self).url(forResource: "IndoorRouteCases", withExtension: "json"))
        return try JSONDecoder().decode(RouteCases.self, from: Data(contentsOf: url))
    }

    // MARK: Data

    func testCampusDecodes() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: IndoorMapStore.campusResource, withExtension: "json"))
        let campus = try JSONDecoder().decode(IndoorCampus.self, from: Data(contentsOf: url))
        XCTAssertEqual(campus.version, IndoorMapFormat.version)
        XCTAssertEqual(campus.attribution, "© OpenStreetMap contributors")
        // Lower bounds: the data grows as buildings are drawn.
        XCTAssertGreaterThanOrEqual(campus.buildings.count, 46)
        XCTAssertGreaterThanOrEqual(campus.buildings.filter(\.indoor).count, 32)
        XCTAssertFalse(campus.paths.nodes.isEmpty)
        XCTAssertFalse(campus.paths.edges.isEmpty)
        XCTAssertEqual(store.campus, campus)
    }

    func testEveryBuildingFileDecodes() throws {
        let campus = try XCTUnwrap(store.campus)
        var decoded = 0
        for info in campus.buildings where info.indoor {
            let resource = IndoorMapStore.buildingResource(id: info.id)
            let url = try XCTUnwrap(Bundle.main.url(forResource: resource, withExtension: "json"), resource)
            let building = try JSONDecoder().decode(IndoorBuilding.self, from: Data(contentsOf: url))
            XCTAssertEqual(building.version, IndoorMapFormat.version, resource)
            XCTAssertEqual(building.id, info.id)
            XCTAssertEqual(building.floors.map(\.index), info.floors.map(\.index), resource)
            XCTAssertEqual(building.floors.map(\.short), info.floors.map(\.short), resource)
            XCTAssertEqual(store.building(id: info.id), building)
            for floor in building.floors {
                XCTAssertTrue(floor.edges.allSatisfy { $0.count == 2 && $0.allSatisfy(floor.nodes.indices.contains) }, resource)
                XCTAssertTrue(floor.nodes.allSatisfy { $0.space.map(floor.spaces.indices.contains) ?? true }, resource)
            }
            for exit in info.exits {
                XCTAssertEqual(building.floor(index: exit.floor)?.nodes.indices.contains(exit.node), true, resource)
                XCTAssertTrue(campus.paths.nodes.indices.contains(exit.path), resource)
            }
            decoded += 1
        }
        XCTAssertEqual(decoded, campus.buildings.filter(\.indoor).count)
        XCTAssertGreaterThanOrEqual(decoded, 32)
    }

    func testBuildingWithoutDrawingsHasNone() throws {
        let campus = try XCTUnwrap(store.campus)
        let plain = try XCTUnwrap(campus.buildings.first { !$0.indoor })
        XCTAssertNil(store.building(id: plain.id))
        XCTAssertFalse(store.hasDrawings(buildingID: plain.id))
        XCTAssertFalse(store.hasDrawings(buildingID: "no-such-building"))
        XCTAssertFalse(store.hasDrawings(buildingID: nil))
        XCTAssertTrue(store.hasDrawings(buildingID: "303"))
    }

    func testBundledCatalogListsEveryBuildingWithItsRooms() throws {
        let catalog = store.bundledCatalog
        // Buildings without a pin are left out.
        XCTAssertEqual(catalog.count, try XCTUnwrap(store.campus).buildings.filter { $0.pin != nil }.count)
        let engineering = try XCTUnwrap(MapCatalogLogic.building(key: "303", in: catalog))
        XCTAssertTrue(engineering.rooms.contains { $0.number == "301" })
    }

    // MARK: Route cases

    func testRouteCasesMatchTheReferenceRouter() throws {
        let file = try routeCases()
        XCTAssertEqual(file.version, IndoorMapFormat.version)
        XCTAssertEqual(file.stairsMetres, IndoorMapFormat.stairsMetres)
        XCTAssertEqual(file.elevatorMetres, IndoorMapFormat.elevatorMetres)
        XCTAssertGreaterThanOrEqual(file.cases.count, 60)   // the count follows the data: cut-off rooms add cases
        for (index, item) in file.cases.enumerated() {
            let label = "case \(index): \(item.from.building)/\(item.from.room ?? "-") → \(item.to.building)/\(item.to.room ?? "-")"
            let route = store.route(
                from: IndoorRoutePlace(building: item.from.building, room: item.from.room),
                to: IndoorRoutePlace(building: item.to.building, room: item.to.room)
            )
            guard let expected = item.metres else {
                XCTAssertNil(route, label)
                continue
            }
            let found = try XCTUnwrap(route, label)
            XCTAssertEqual(found.metres, expected, accuracy: file.toleranceMetres, label)
            XCTAssertEqual(found.connectors.count, max(0, found.legs.count - 1), label)
            XCTAssertLessThanOrEqual(found.legs.reduce(0) { $0 + $1.metres }, found.metres + 0.001, label)
            for leg in found.legs {
                switch leg {
                case let .indoor(building, floor, points, _):
                    XCTAssertFalse(points.isEmpty, label)
                    XCTAssertNotNil(store.building(id: building)?.floor(index: floor), label)
                case .outdoor(let points, _):
                    XCTAssertGreaterThanOrEqual(points.count, 2, label)
                }
            }
        }
    }

    // MARK: Room lookup and pin fallback

    func testRoomLookup() throws {
        let location = try XCTUnwrap(store.locate(buildingID: "303", room: "301"))
        let building = try XCTUnwrap(store.building(id: "303"))
        XCTAssertEqual(building.floors[location.floor].short, "3F")
        XCTAssertEqual(location.room.number, "301")
        XCTAssertEqual(building.floors[location.floor].nodes[location.node].space, location.space)
        XCTAssertTrue(building.floors[location.floor].spaces[location.space].rooms.contains(location.room))

        XCTAssertNil(store.locate(buildingID: "303", room: "no-such-room"))
        XCTAssertNil(store.locate(buildingID: "303", room: nil))
        XCTAssertNil(store.locate(buildingID: "303", room: ""))
        XCTAssertNil(store.locate(buildingID: "no-such-building", room: "301"))
        XCTAssertNil(store.locate(buildingID: nil, room: "301"))
        // A building without drawings.
        XCTAssertNil(store.locate(buildingID: "306", room: "101"))
    }

    func testRoomNotOnTheDrawingsStartsFromThePin() throws {
        let campus = try XCTUnwrap(store.campus)
        let pin = try XCTUnwrap(campus.building(id: "101")?.pin)
        let destination = IndoorRoutePlace(building: "101", room: "101")
        let unknown = try XCTUnwrap(store.route(from: IndoorRoutePlace(building: "101", room: "no-such-room"), to: destination))
        let fromBuilding = try XCTUnwrap(store.route(from: IndoorRoutePlace(building: "101"), to: destination))
        XCTAssertEqual(unknown, fromBuilding)
        XCTAssertFalse(unknown.originOnDrawing)
        XCTAssertTrue(unknown.destinationOnDrawing)
        guard case .outdoor(let points, _) = try XCTUnwrap(unknown.legs.first) else { return XCTFail("the first leg is outdoors") }
        let exits = try XCTUnwrap(campus.building(id: "101")?.exits.map(\.coordinate))
        // "The building" starts at whichever of its doors is nearest: the pin's own door or another exit's.
        XCTAssertTrue(([pin.coordinate] + exits).contains(try XCTUnwrap(points.first)))
        XCTAssertTrue(exits.contains(try XCTUnwrap(points.last)))
        XCTAssertEqual(unknown.connectors.first, .exit)
    }

    func testBuildingWithoutDrawingsUsesItsPin() throws {
        let campus = try XCTUnwrap(store.campus)
        // 306 and 307 have no drawings.
        let route = try XCTUnwrap(store.route(from: IndoorRoutePlace(building: "306", room: "101"), to: IndoorRoutePlace(building: "307")))
        XCTAssertFalse(route.originOnDrawing)
        XCTAssertFalse(route.destinationOnDrawing)
        XCTAssertEqual(route.legs.count, 1)
        guard case let .outdoor(points, metres) = try XCTUnwrap(route.legs.first) else { return XCTFail("one outdoor leg") }
        XCTAssertEqual(points.first, campus.building(id: "306")?.pin?.coordinate)
        XCTAssertEqual(points.last, campus.building(id: "307")?.pin?.coordinate)
        XCTAssertEqual(metres, route.metres, accuracy: 0.001)
    }

    func testSamePlaceIsZeroMetres() throws {
        let place = IndoorRoutePlace(building: "101")
        let route = try XCTUnwrap(store.route(from: place, to: place))
        XCTAssertEqual(route.metres, 0)
        XCTAssertTrue(route.legs.isEmpty)
    }

    func testOutdoorLegRunsBetweenExits() throws {
        let campus = try XCTUnwrap(store.campus)
        let route = try XCTUnwrap(store.route(
            from: IndoorRoutePlace(building: "304", room: "314"), to: IndoorRoutePlace(building: "203", room: "205")
        ))
        XCTAssertTrue(route.originOnDrawing)
        XCTAssertTrue(route.destinationOnDrawing)
        let outdoor = route.legs.compactMap { leg -> [IndoorCoordinate]? in
            if case .outdoor(let points, _) = leg { return points }
            return nil
        }
        XCTAssertEqual(outdoor.count, 1)
        let points = try XCTUnwrap(outdoor.first)
        XCTAssertTrue(try XCTUnwrap(campus.building(id: "304")).exits.map(\.coordinate).contains(try XCTUnwrap(points.first)))
        XCTAssertTrue(try XCTUnwrap(campus.building(id: "203")).exits.map(\.coordinate).contains(try XCTUnwrap(points.last)))
        guard case let .indoor(building, floor, _, _) = try XCTUnwrap(route.legs.first) else { return XCTFail("starts indoors") }
        XCTAssertEqual(building, "304")
        XCTAssertEqual(store.building(id: "304")?.floor(index: floor)?.short, "3F")
    }
}

/// The routing rules and the display helpers on data small enough to work out by hand.
final class IndoorRouterLogicTests: XCTestCase {
    private let store = IndoorMapStore.shared

    // MARK: No way

    func testNoWayReturnsNil() throws {
        let router = IndoorRouter(campus: IndoorFixture.smallCampus()) { _ in nil }
        let reachable = try XCTUnwrap(router.route(from: IndoorRoutePlace(building: "A"), to: IndoorRoutePlace(building: "B")))
        XCTAssertEqual(reachable.metres, 110, accuracy: 0.001)
        XCTAssertNil(router.route(from: IndoorRoutePlace(building: "A"), to: IndoorRoutePlace(building: "C")))
        XCTAssertNil(router.route(from: IndoorRoutePlace(building: "C"), to: IndoorRoutePlace(building: "A")))
        // No pin and no drawings: nothing to start from.
        XCTAssertNil(router.route(from: IndoorRoutePlace(building: "D"), to: IndoorRoutePlace(building: "A")))
        XCTAssertNil(router.route(from: IndoorRoutePlace(building: "A"), to: IndoorRoutePlace(building: "D")))
        // A building the campus file does not list.
        XCTAssertNil(router.route(from: IndoorRoutePlace(building: "A"), to: IndoorRoutePlace(building: "Z")))
    }

    // MARK: Small building

    func testCostsAndLegsOfASmallBuilding() throws {
        let router = IndoorFixture.smallRouter()
        let origin = IndoorRoutePlace(building: "A", room: "001")
        let destination = IndoorRoutePlace(building: "A", room: "201")
        let route = try XCTUnwrap(router.route(from: origin, to: destination))
        // Floor 0 is 0.5 m per pixel, floor 2 falls back to 0.1; two flights of stairs (30 m) beat the elevator (50 m).
        let walk = hypot(60.0, 20.0)
        XCTAssertEqual(route.metres, walk * 0.5 + 30 + walk * 0.1, accuracy: 0.001)
        XCTAssertEqual(route.legs.count, 3)
        XCTAssertEqual(route.connectors, [.stairs, .stairs])
        XCTAssertEqual(route.legs[1], .indoor(building: "A", floor: 1, points: [IndoorPoint(x: 100, y: 30)], metres: 0))
    }

    /// Room 101 of building A is on the drawings, but its floor has no way to the stairs or to an exit.
    private func routerWithACutOffRoom() -> IndoorRouter {
        let base = IndoorFixture.smallRouter()
        var building = IndoorFixture.smallBuilding()
        let room = IndoorSpace(kind: .room, polygon: [], rooms: [IndoorRoom(number: "101", name: "Cut off", x: 150, y: 60)])
        let middle = building.floors[1]
        let cutOff = IndoorFloor(
            index: middle.index, name: middle.name, short: middle.short, level: middle.level, width: middle.width,
            height: middle.height, metresPerPixel: middle.metresPerPixel, geo: nil, corridors: [], spaces: [room],
            nodes: middle.nodes + [IndoorNode(x: 150, y: 60, kind: "room", space: 0)], edges: middle.edges
        )
        building = IndoorBuilding(
            version: 1, id: "A", name: "A", floors: [building.floors[0], cutOff, building.floors[2]], links: building.links
        )
        return IndoorRouter(campus: base.campus) { [building] in $0 == "A" ? building : nil }
    }

    func testRoomThatCannotReachOutdoorsFallsBackToThePin() throws {
        let router = routerWithACutOffRoom()
        let cutOff = IndoorRoutePlace(building: "A", room: "101")
        XCTAssertNotNil(IndoorRouter.locate(room: "101", in: router.building("A")))
        // To another building: from the pin of A (7 m to path 0), 50 m of path, 6 m to the pin of B.
        let away = try XCTUnwrap(router.route(from: cutOff, to: IndoorRoutePlace(building: "B")))
        XCTAssertEqual(away.metres, 63, accuracy: 0.001)
        XCTAssertFalse(away.originOnDrawing)
        // To a room of the same building: pin, path 0, the exit (4 m), 100 px at 0.5 m to the stairs, then to room 001.
        let first = IndoorRoutePlace(building: "A", room: "001")
        let inside = try XCTUnwrap(router.route(from: first, to: cutOff))
        XCTAssertEqual(inside.metres, hypot(60.0, 20.0) * 0.5 + 50 + 4 + 7, accuracy: 0.001)
        XCTAssertTrue(inside.originOnDrawing)
        XCTAssertFalse(inside.destinationOnDrawing)
        // The same room at both ends is found at the first attempt, so nothing is replaced.
        let same = try XCTUnwrap(router.route(from: cutOff, to: cutOff))
        XCTAssertEqual(same.metres, 0)
        XCTAssertTrue(same.originOnDrawing)
    }

    func testStepsThroughAnExitToABuildingWithoutDrawings() throws {
        let router = IndoorFixture.smallRouter()
        let origin = IndoorRoutePlace(building: "A", room: "201")
        let destination = IndoorRoutePlace(building: "B", room: "9")
        let route = try XCTUnwrap(router.route(from: origin, to: destination))
        let walk = hypot(60.0, 20.0)
        XCTAssertEqual(route.metres, walk * 0.1 + 30 + 100 * 0.5 + 4 + 50 + 6, accuracy: 0.001)
        guard case .outdoor(let points, _) = try XCTUnwrap(route.legs.last) else { return XCTFail("ends outdoors") }
        XCTAssertEqual(points.first, IndoorCoordinate(latitude: 37.1, longitude: 126.1))
        // A pin end lies at the path node next to it on the route, not at the pin's own place.
        XCTAssertEqual(points.last, IndoorCoordinate(latitude: 37, longitude: 127))
        XCTAssertEqual(points.count, 4)
    }

    // MARK: Display

    func testWalkingMinutes() {
        XCTAssertEqual(IndoorMapLogic.walkingMinutes(metres: 0), 1)
        XCTAssertEqual(IndoorMapLogic.walkingMinutes(metres: 67), 1)
        XCTAssertEqual(IndoorMapLogic.walkingMinutes(metres: 68), 2)
        XCTAssertEqual(IndoorMapLogic.walkingMinutes(metres: 580.1), 9)
        XCTAssertEqual(IndoorMapLogic.roundedMetres(189.6), 190)
    }

    func testInitialFloor() throws {
        XCTAssertEqual(IndoorMapLogic.initialFloor(IndoorFixture.smallBuilding()), 0)
        let building = try XCTUnwrap(store.building(id: "303"))
        XCTAssertEqual(building.floors[IndoorMapLogic.initialFloor(building)].short, "1F")
    }

    func testContentBoundsCoverShapesAndNumbers() {
        let floor = IndoorFixture.smallBuilding().floors[0]
        XCTAssertEqual(IndoorMapLogic.contentBounds(floor), CGRect(x: 30, y: 0, width: 20, height: 20))
        XCTAssertNil(IndoorMapLogic.contentBounds(IndoorFixture.smallBuilding().floors[1]))
    }

    func testRouteWordsUseTheShortFloorLabelOutsideKorean() {
        let floor = IndoorFixture.smallBuilding().floors[0]
        XCTAssertEqual(IndoorRouteText.floorName(floor, korean: true), "0")
        XCTAssertEqual(IndoorRouteText.floorName(floor, korean: false), "1F")
        let place = IndoorPlace(buildingID: "303", buildingName: "제3공학관", roomNumber: "301")
        XCTAssertEqual(place.routePlace, IndoorRoutePlace(building: "303", room: "301"))
        XCTAssertEqual(IndoorPlace(buildingID: "303", buildingName: "제3공학관").title, "제3공학관")
    }

    func testRoomUnderAPoint() {
        let floor = IndoorFixture.smallBuilding().floors[0]
        XCTAssertEqual(IndoorMapLogic.room(at: CGPoint(x: 45, y: 15), on: floor, tolerance: 5)?.room.number, "001")
        // Outside the shape but next to the number.
        XCTAssertEqual(IndoorMapLogic.room(at: CGPoint(x: 40, y: 23), on: floor, tolerance: 15)?.room.number, "001")
        XCTAssertNil(IndoorMapLogic.room(at: CGPoint(x: 150, y: 80), on: floor, tolerance: 15))
        XCTAssertTrue(IndoorMapLogic.contains(floor.spaces[0].polygon, CGPoint(x: 31, y: 1)))
        XCTAssertFalse(IndoorMapLogic.contains(floor.spaces[0].polygon, CGPoint(x: 29, y: 1)))
        XCTAssertFalse(IndoorMapLogic.contains([], .zero))
    }

    func testEveryRoomWithAShapeIsFoundAtItsNumber() throws {
        // Tapping the number of a room selects a room of the same space.
        let building = try XCTUnwrap(store.building(id: "303"))
        for floor in building.floors {
            for (index, space) in floor.spaces.enumerated() {
                for room in space.rooms {
                    let hit = IndoorMapLogic.room(at: CGPoint(x: room.x, y: room.y), on: floor, tolerance: 12)
                    XCTAssertNotNil(hit, "\(floor.short) \(room.number)")
                    if IndoorMapLogic.contains(space.polygon, CGPoint(x: room.x, y: room.y)) {
                        XCTAssertEqual(hit?.space, index, "\(floor.short) \(room.number)")
                    }
                }
            }
        }
    }
}
