//
//  IndoorTurnTests.swift
//  hyuabotTests
//

import CoreGraphics
@testable import hyuabot
import XCTest

/// The quarter turn of floor plans that are larger when turned.
final class IndoorTurnTests: XCTestCase {
    private let portrait = CGSize(width: 400, height: 700)
    private let landscape = CGSize(width: 700, height: 400)

    private func floor(index: Int = 0, width: Int, height: Int, spaces: [IndoorSpace] = []) -> IndoorFloor {
        IndoorFloor(
            index: index, name: "\(index + 1)F", short: "\(index + 1)F", level: nil, width: width, height: height,
            metresPerPixel: nil, geo: nil,
            corridors: [[IndoorPoint(x: 0, y: 40), IndoorPoint(x: width, y: 40), IndoorPoint(x: width, y: 60), IndoorPoint(x: 0, y: 60)]],
            spaces: spaces, nodes: [IndoorNode(x: 10, y: 50, kind: "path"), IndoorNode(x: 30, y: 20, kind: "room", space: 0)],
            edges: [[0, 1]]
        )
    }

    private func building(_ floors: [IndoorFloor]) -> IndoorBuilding {
        IndoorBuilding(version: 1, id: "1", name: "Hall", floors: floors, links: [])
    }

    private func room(_ number: String, x: Int, y: Int) -> IndoorRoom {
        IndoorRoom(number: number, name: "", x: x, y: y)
    }

    private func rectangle(x: Int, y: Int, width: Int, height: Int) -> [IndoorPoint] {
        [
            IndoorPoint(x: x, y: y), IndoorPoint(x: x + width, y: y),
            IndoorPoint(x: x + width, y: y + height), IndoorPoint(x: x, y: y + height)
        ]
    }

    // MARK: Decision

    func testAWideBuildingOnAPortraitViewIsTurned() {
        // Plain 400 / 1000 = 0.4; turned min(400 / 300, 700 / 1000) = 0.7.
        XCTAssertTrue(IndoorTurnLogic.isTurned(extent: CGSize(width: 1000, height: 300), view: portrait))
    }

    func testANearSquareBuildingIsNotTurned() {
        // Plain 400 / 1000 = 0.4; turned 400 / 900 = 0.444, less than 1.15 times as large.
        XCTAssertFalse(IndoorTurnLogic.isTurned(extent: CGSize(width: 1000, height: 900), view: portrait))
    }

    func testALandscapeViewDoesNotTurnAWideBuilding() {
        XCTAssertFalse(IndoorTurnLogic.isTurned(extent: CGSize(width: 1000, height: 300), view: landscape))
    }

    func testATallBuildingIsTurnedOnALandscapeView() {
        XCTAssertTrue(IndoorTurnLogic.isTurned(extent: CGSize(width: 300, height: 1000), view: landscape))
        XCTAssertFalse(IndoorTurnLogic.isTurned(extent: CGSize(width: 300, height: 1000), view: portrait))
    }

    func testTheGainIsNeeded() {
        // Turned 100 / 200 = 0.5. Plain 100 / 231 is 1.155 times smaller, plain 100 / 229 only 1.145 times.
        XCTAssertTrue(IndoorTurnLogic.isTurned(extent: CGSize(width: 231, height: 200), view: CGSize(width: 100, height: 200)))
        XCTAssertFalse(IndoorTurnLogic.isTurned(extent: CGSize(width: 229, height: 200), view: CGSize(width: 100, height: 200)))
    }

    func testNothingToDecideWithoutASize() {
        XCTAssertFalse(IndoorTurnLogic.isTurned(extent: .zero, view: portrait))
        XCTAssertFalse(IndoorTurnLogic.isTurned(extent: CGSize(width: 1000, height: 300), view: .zero))
    }

    func testTheExtentTakesTheLargestWidthAndHeightOfAllFloors() {
        let mixed = building([floor(index: 0, width: 1000, height: 200), floor(index: 1, width: 600, height: 550)])
        XCTAssertEqual(IndoorTurnLogic.extent(mixed), CGSize(width: 1000, height: 550))
        XCTAssertEqual(IndoorTurnLogic.extent(building([])), .zero)
        // One answer for the building: the second floor alone would stay plain on this view.
        let view = CGSize(width: 400, height: 500)
        XCTAssertTrue(IndoorTurnLogic.isTurned(extent: IndoorTurnLogic.extent(mixed), view: view))
        XCTAssertFalse(IndoorTurnLogic.isTurned(extent: CGSize(width: 600, height: 550), view: view))
    }

    // MARK: Mapping

    func testAPointTurnsAQuarterTurnClockwise() {
        // A floor of 1000 × 300: its corners, top-left first and clockwise.
        XCTAssertEqual(IndoorTurnLogic.turned(IndoorPoint(x: 0, y: 0), height: 300), IndoorPoint(x: 300, y: 0))
        XCTAssertEqual(IndoorTurnLogic.turned(IndoorPoint(x: 1000, y: 0), height: 300), IndoorPoint(x: 300, y: 1000))
        XCTAssertEqual(IndoorTurnLogic.turned(IndoorPoint(x: 1000, y: 300), height: 300), IndoorPoint(x: 0, y: 1000))
        XCTAssertEqual(IndoorTurnLogic.turned(IndoorPoint(x: 0, y: 300), height: 300), IndoorPoint(x: 0, y: 0))
        XCTAssertEqual(IndoorTurnLogic.turned(IndoorPoint(x: 120, y: 40), height: 300), IndoorPoint(x: 260, y: 120))
    }

    func testTheTurnIsUndone() {
        let point = IndoorPoint(x: 120, y: 40)
        let shown = IndoorTurnLogic.turned(point, height: 300)
        XCTAssertEqual(IndoorTurnLogic.restored(CGPoint(x: shown.x, y: shown.y), height: 300), CGPoint(x: 120, y: 40))
        XCTAssertEqual(IndoorTurnLogic.restored(CGPoint(x: 260.5, y: 119.5), height: 300), CGPoint(x: 119.5, y: 39.5))
    }

    func testARectangleTurnsWithItsCorners() {
        let rect = CGRect(x: 100, y: 20, width: 400, height: 50)
        XCTAssertEqual(IndoorTurnLogic.turned(rect, height: 300), CGRect(x: 230, y: 100, width: 50, height: 400))
    }

    func testATurnedFloorSwapsItsSizeAndKeepsItsIndices() {
        let spaces = [
            IndoorSpace(kind: .room, polygon: rectangle(x: 20, y: 0, width: 200, height: 40), rooms: [room("101", x: 120, y: 20)]),
            IndoorSpace(kind: .stairs, polygon: rectangle(x: 900, y: 60, width: 100, height: 40), rooms: [])
        ]
        let plain = floor(width: 1000, height: 300, spaces: spaces)
        let turned = IndoorTurnLogic.turned(plain)
        XCTAssertEqual(turned.width, 300)
        XCTAssertEqual(turned.height, 1000)
        XCTAssertEqual(turned.index, plain.index)
        XCTAssertEqual(turned.name, plain.name)
        XCTAssertEqual(turned.edges, plain.edges)
        XCTAssertEqual(turned.spaces.map(\.kind), [.room, .stairs])
        XCTAssertEqual(
            turned.spaces[0].polygon,
            [IndoorPoint(x: 300, y: 20), IndoorPoint(x: 300, y: 220), IndoorPoint(x: 260, y: 220), IndoorPoint(x: 260, y: 20)]
        )
        XCTAssertEqual(turned.spaces[0].rooms, [room("101", x: 280, y: 120)])
        XCTAssertEqual(
            turned.corridors,
            [[IndoorPoint(x: 260, y: 0), IndoorPoint(x: 260, y: 1000), IndoorPoint(x: 240, y: 1000), IndoorPoint(x: 240, y: 0)]]
        )
        XCTAssertEqual(turned.nodes.map(\.point), [IndoorPoint(x: 250, y: 10), IndoorPoint(x: 280, y: 30)])
        XCTAssertEqual(turned.nodes.map(\.space), [nil, 0])
        // The left end of the floor is at the top, and what was along the top is on the right.
        XCTAssertEqual(IndoorMapLogic.bounds(turned.spaces[1].polygon), CGRect(x: 200, y: 900, width: 40, height: 100))
    }

    func testEachFloorTurnsByItsOwnHeight() {
        let low = IndoorTurnLogic.turned(floor(index: 0, width: 1000, height: 200))
        let high = IndoorTurnLogic.turned(floor(index: 1, width: 600, height: 450))
        XCTAssertEqual(low.corridors[0][0], IndoorPoint(x: 160, y: 0))
        XCTAssertEqual(high.corridors[0][0], IndoorPoint(x: 410, y: 0))
        XCTAssertEqual(CGSize(width: high.width, height: high.height), CGSize(width: 450, height: 600))
    }

    func testARoutePolylineTurnsPointByPoint() {
        // Along the corridor to the right, then up into a room.
        let route = [IndoorPoint(x: 10, y: 50), IndoorPoint(x: 120, y: 50), IndoorPoint(x: 120, y: 20)]
        XCTAssertEqual(
            IndoorTurnLogic.turned(route, height: 300),
            [IndoorPoint(x: 250, y: 10), IndoorPoint(x: 250, y: 120), IndoorPoint(x: 280, y: 120)]
        )
        XCTAssertEqual(IndoorTurnLogic.turned([], height: 300), [])
    }

    func testAHitOnTheTurnedFloorIsTheRoomOfTheStoredFloor() {
        let spaces = [
            IndoorSpace(kind: .room, polygon: rectangle(x: 20, y: 0, width: 200, height: 40), rooms: [room("101", x: 120, y: 20)]),
            IndoorSpace(kind: .room, polygon: rectangle(x: 20, y: 60, width: 200, height: 40), rooms: [room("102", x: 120, y: 80)])
        ]
        let plain = floor(width: 1000, height: 300, spaces: spaces)
        // 101 is drawn right of the corridor and 102 left of it; a mirrored mapping would swap them.
        let right = IndoorTurnLogic.restored(CGPoint(x: 280, y: 120), height: plain.height)
        let left = IndoorTurnLogic.restored(CGPoint(x: 220, y: 120), height: plain.height)
        XCTAssertEqual(IndoorMapLogic.room(at: right, on: plain, tolerance: 0)?.room.number, "101")
        XCTAssertEqual(IndoorMapLogic.room(at: left, on: plain, tolerance: 0)?.room.number, "102")
    }

    // MARK: Labels

    func testTheLabelBoxOfATurnedRoomIsTheBoxOnItsSide() {
        let space = IndoorSpace(
            kind: .room, polygon: rectangle(x: 20, y: 0, width: 200, height: 40), rooms: [room("101", x: 100, y: 10)]
        )
        let plain = floor(width: 1000, height: 300, spaces: [space])
        let turned = IndoorTurnLogic.turned(plain)
        let before = IndoorMapLogic.labelBox(polygon: space.polygon, point: space.rooms[0].point, others: [])
        let after = IndoorMapLogic.labelBox(
            polygon: turned.spaces[0].polygon, point: turned.spaces[0].rooms[0].point, others: []
        )
        XCTAssertEqual(before, CGSize(width: 160, height: 20))
        XCTAssertEqual(after, CGSize(width: 20, height: 160))
    }

    func testRoomsSideBySideAreStackedAfterTheTurn() {
        let space = IndoorSpace(
            kind: .room, polygon: rectangle(x: 0, y: 0, width: 200, height: 40),
            rooms: [room("101", x: 70, y: 20), room("102", x: 130, y: 20)]
        )
        let turned = IndoorTurnLogic.turned(floor(width: 1000, height: 300, spaces: [space])).spaces[0]
        let box = IndoorMapLogic.labelBox(polygon: turned.polygon, point: turned.rooms[0].point, others: [turned.rooms[1].point])
        // Plain: the neighbour 60 px to the right leaves 60 × 40. Turned: it is 60 px below and leaves 40 × 60.
        XCTAssertEqual(box, CGSize(width: 40, height: 60))
    }
}
