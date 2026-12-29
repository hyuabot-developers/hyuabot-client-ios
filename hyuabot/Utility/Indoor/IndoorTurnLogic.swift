//
//  IndoorTurnLogic.swift
//  hyuabot
//

import CoreGraphics
import Foundation

/// Floor plans are mostly wide, so a tall screen shows them small. A building whose floors come out larger when
/// they are turned a quarter turn clockwise is shown turned. Only the drawing turns: the data, the router and
/// the positions on the campus map keep the frame of the files.
enum IndoorTurnLogic {
    /// How much larger the turned floors must be for the building to be shown turned.
    static let gain: CGFloat = 1.15

    /// The largest floor width and the largest floor height of a building, in pixels. The two can come from
    /// different floors.
    static func extent(_ building: IndoorBuilding) -> CGSize {
        CGSize(width: building.floors.map(\.width).max() ?? 0, height: building.floors.map(\.height).max() ?? 0)
    }

    /// Whether a building of this extent is shown turned in a view of this size. One answer for every floor of
    /// the building; asked again when the view changes its size.
    static func isTurned(extent: CGSize, view: CGSize) -> Bool {
        guard extent.width > 0, extent.height > 0, view.width > 0, view.height > 0 else { return false }
        let plain = min(view.width / extent.width, view.height / extent.height)
        let turned = min(view.width / extent.height, view.height / extent.width)
        return turned >= gain * plain
    }

    /// A point of a floor that is `height` pixels high, after the quarter turn clockwise: the left end of the
    /// floor comes to the top.
    static func turned(_ point: IndoorPoint, height: Int) -> IndoorPoint {
        IndoorPoint(x: height - point.y, y: point.x)
    }

    static func turned(_ points: [IndoorPoint], height: Int) -> [IndoorPoint] {
        points.map { turned($0, height: height) }
    }

    static func turned(_ rect: CGRect, height: Int) -> CGRect {
        CGRect(x: CGFloat(height) - rect.maxY, y: rect.minX, width: rect.height, height: rect.width)
    }

    /// The place on the floor as stored of a position on the turned floor: the turn undone.
    static func restored(_ point: CGPoint, height: Int) -> CGPoint {
        CGPoint(x: point.y, y: CGFloat(height) - point.x)
    }

    /// The turned copy of what is drawn of a floor: its size, corridors, spaces, room label points and nodes.
    /// Indices of spaces, rooms and nodes stay the same. `geo` still belongs to the floor as stored, so the copy
    /// is for drawing only.
    static func turned(_ floor: IndoorFloor) -> IndoorFloor {
        let height = floor.height
        let spaces = floor.spaces.map { space in
            IndoorSpace(
                kind: space.kind,
                polygon: turned(space.polygon, height: height),
                rooms: space.rooms.map { turned($0, height: height) }
            )
        }
        let nodes = floor.nodes.map { node in
            let point = turned(node.point, height: height)
            return IndoorNode(x: point.x, y: point.y, kind: node.kind, space: node.space, approx: node.approx)
        }
        return IndoorFloor(
            index: floor.index, name: floor.name, short: floor.short, level: floor.level,
            width: floor.height, height: floor.width, metresPerPixel: floor.metresPerPixel, geo: floor.geo,
            corridors: floor.corridors.map { turned($0, height: height) }, spaces: spaces, nodes: nodes, edges: floor.edges
        )
    }

    static func turned(_ room: IndoorRoom, height: Int) -> IndoorRoom {
        let point = turned(room.point, height: height)
        return IndoorRoom(number: room.number, name: room.name, x: point.x, y: point.y)
    }
}
