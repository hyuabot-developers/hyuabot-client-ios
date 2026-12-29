//
//  IndoorOutdoorRoute.swift
//  hyuabot
//

import Foundation

/// What the route screen shows between two places: the walk outdoors from door to door, or nothing to walk.
enum IndoorOutdoorRoute: Equatable {
    /// `points` run from the door the walk leaves by to the door it arrives at; `metres` is its length.
    case walk(points: [IndoorCoordinate], metres: Double)
    /// Both ends are in one building, or the way has no part outdoors. `door` is where the building is marked.
    case sameBuilding(door: IndoorCoordinate?)
}

/// The route screen leads from building to building only: a room counts as its building, and the way inside a
/// building is not shown. No UIKit.
enum IndoorOutdoorRouteLogic {
    /// The place the router is asked for: the building, with the room dropped.
    static func routed(_ place: IndoorRoutePlace) -> IndoorRoutePlace {
        IndoorRoutePlace(building: place.building)
    }

    /// Nil when a building is not in `campus.json` or there is no way between the two. `find` is the router.
    static func route(
        from origin: IndoorRoutePlace, to destination: IndoorRoutePlace, campus: IndoorCampus,
        find: (IndoorRoutePlace, IndoorRoutePlace) -> IndoorRoute?
    ) -> IndoorOutdoorRoute? {
        guard let start = campus.building(id: origin.building), campus.building(id: destination.building) != nil else { return nil }
        if origin.building == destination.building { return .sameBuilding(door: door(of: start, campus: campus)) }
        guard let found = find(routed(origin), routed(destination)) else { return nil }
        for leg in found.legs {
            if case let .outdoor(points, metres) = leg, points.count > 1 { return .walk(points: points, metres: metres) }
        }
        return .sameBuilding(door: door(of: start, campus: campus))
    }

    /// Where the start and the end are marked: the two ends of the drawn line, which are the doors the route uses.
    /// One key for a pair of buildings, the same whichever is the start.
    static func pairKey(_ first: String, _ second: String) -> String {
        [first, second].sorted().joined(separator: "|")
    }

    static func markers(_ points: [IndoorCoordinate]) -> (start: IndoorCoordinate, end: IndoorCoordinate)? {
        guard let first = points.first, let last = points.last else { return nil }
        return (first, last)
    }

    /// The door a building is marked at when there is no walk: the outdoor path node its pin joins, which is
    /// where a route to the building alone ends; else the pin itself. Nil for a building without a pin.
    static func door(of building: IndoorCampusBuilding, campus: IndoorCampus) -> IndoorCoordinate? {
        guard let pin = building.pin else { return nil }
        return campus.paths.nodes.indices.contains(pin.path) ? campus.paths.nodes[pin.path] : pin.coordinate
    }
}
