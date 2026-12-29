//
//  IndoorMapModels.swift
//  hyuabot
//

import Foundation

/// Models of the bundled indoor data, format version 1 (`campus.json` and `buildings/<id>.json`).
/// Every floor has its own pixel coordinate system: the origin is the top-left corner and y grows downwards.
enum IndoorMapFormat {
    static let version = 1
    static let stairsMetres = 15.0
    static let elevatorMetres = 25.0
    static let defaultMetresPerPixel = 0.1
}

/// A pixel position on one floor, stored in the files as `[x, y]`.
struct IndoorPoint: Decodable, Equatable {
    let x: Int
    let y: Int

    init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }

    init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        x = try container.decode(Int.self)
        y = try container.decode(Int.self)
    }
}

/// A position on the campus map, stored in the files as `[lat, lon]`.
struct IndoorCoordinate: Decodable, Equatable {
    let latitude: Double
    let longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        latitude = try container.decode(Double.self)
        longitude = try container.decode(Double.self)
    }
}

enum IndoorSpaceKind: String, Decodable {
    case room
    case toilet
    case stairs
    case elevator
    /// A space without a name.
    case cell
    /// A kind this version of the app does not know; drawn like `cell`.
    case other

    init(from decoder: any Decoder) throws {
        self = IndoorSpaceKind(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .other
    }
}

/// One room number inside a space. `x`, `y` is where the number is written on the floor.
struct IndoorRoom: Decodable, Equatable {
    let number: String
    let name: String
    let x: Int
    let y: Int

    var point: IndoorPoint { IndoorPoint(x: x, y: y) }
}

struct IndoorSpace: Decodable, Equatable {
    let kind: IndoorSpaceKind
    /// May be empty: a room whose position is known but whose shape is not.
    let polygon: [IndoorPoint]
    /// One space can hold several room numbers.
    let rooms: [IndoorRoom]
}

struct IndoorNode: Decodable, Equatable {
    let x: Int
    let y: Int
    /// room | toilet | stairs | elevator | door | exit | passage | path
    let kind: String
    /// Index into the floor's `spaces`, for room, toilet, stairs and elevator nodes only.
    let space: Int?
    /// The position is an estimate.
    let approx: Bool

    var point: IndoorPoint { IndoorPoint(x: x, y: y) }

    private enum CodingKeys: String, CodingKey {
        case x, y, kind, space, approx
    }

    init(x: Int, y: Int, kind: String, space: Int? = nil, approx: Bool = false) {
        self.x = x
        self.y = y
        self.kind = kind
        self.space = space
        self.approx = approx
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        x = try container.decode(Int.self, forKey: .x)
        y = try container.decode(Int.self, forKey: .y)
        kind = try container.decode(String.self, forKey: .kind)
        space = try container.decodeIfPresent(Int.self, forKey: .space)
        approx = try container.decodeIfPresent(Bool.self, forKey: .approx) ?? false
    }
}

/// Pixel → latitude and longitude: `lat = a*x + b*y + c`.
struct IndoorGeo: Decodable, Equatable {
    let lat: [Double]
    let lon: [Double]
    /// good | fair | inherited | inherited_unverified | weak
    let position: String
}

struct IndoorFloor: Decodable, Equatable {
    /// 0 for the lowest floor; `links` and `campus.json` refer to floors by this value.
    let index: Int
    let name: String
    /// The short label for a floor chip: B1, 1F, M1, 3F+.
    let short: String
    let level: Double?
    let width: Int
    let height: Int
    let metresPerPixel: Double?
    let geo: IndoorGeo?
    let corridors: [[IndoorPoint]]
    let spaces: [IndoorSpace]
    let nodes: [IndoorNode]
    /// Pairs of indices into `nodes`.
    let edges: [[Int]]

    var scale: Double { metresPerPixel ?? IndoorMapFormat.defaultMetresPerPixel }

    private enum CodingKeys: String, CodingKey {
        case index, name, short, level, width, height, geo, corridors, spaces, nodes, edges
        case metresPerPixel = "metres_per_pixel"
    }
}

/// A staircase or an elevator between two floors. `from` and `to` are `[floor index, node index]`.
struct IndoorLink: Decodable, Equatable {
    let kind: String
    let from: [Int]
    let to: [Int]
    /// The number of floors crossed.
    let floors: Int?

    var isStairs: Bool { kind == "stairs" }
    var metres: Double {
        (isStairs ? IndoorMapFormat.stairsMetres : IndoorMapFormat.elevatorMetres) * Double(floors ?? 1)
    }
}

struct IndoorBuilding: Decodable, Equatable {
    let version: Int
    /// `Building.seq` of the API, as a string.
    let id: String
    let name: String
    let floors: [IndoorFloor]
    let links: [IndoorLink]

    func floor(index: Int) -> IndoorFloor? {
        if floors.indices.contains(index), floors[index].index == index { return floors[index] }
        return floors.first { $0.index == index }
    }
}

struct IndoorFloorSummary: Decodable, Equatable {
    let index: Int
    let name: String
    let short: String
}

/// An exit node of a floor and the outdoor path node it joins, `metres` away.
struct IndoorExit: Decodable, Equatable {
    let floor: Int
    let node: Int
    let lat: Double
    let lon: Double
    let path: Int
    let metres: Double

    var coordinate: IndoorCoordinate { IndoorCoordinate(latitude: lat, longitude: lon) }
}

/// The building's map pin and the outdoor path node it joins.
struct IndoorPin: Decodable, Equatable {
    let lat: Double
    let lon: Double
    let path: Int
    let metres: Double

    var coordinate: IndoorCoordinate { IndoorCoordinate(latitude: lat, longitude: lon) }
}

struct IndoorCampusBuilding: Decodable, Equatable {
    let id: String
    let name: String
    /// Whether `buildings/<id>.json` exists.
    let indoor: Bool
    let floors: [IndoorFloorSummary]
    let exits: [IndoorExit]
    let pin: IndoorPin?

    private enum CodingKeys: String, CodingKey {
        case id, name, indoor, floors, exits, pin
    }

    init(id: String, name: String, indoor: Bool, floors: [IndoorFloorSummary] = [], exits: [IndoorExit] = [], pin: IndoorPin?) {
        self.id = id
        self.name = name
        self.indoor = indoor
        self.floors = floors
        self.exits = exits
        self.pin = pin
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        indoor = try container.decode(Bool.self, forKey: .indoor)
        floors = try container.decodeIfPresent([IndoorFloorSummary].self, forKey: .floors) ?? []
        exits = try container.decodeIfPresent([IndoorExit].self, forKey: .exits) ?? []
        pin = try container.decodeIfPresent(IndoorPin.self, forKey: .pin)
    }
}

/// An outdoor path edge, stored in the files as `[a, b, metres]`.
struct IndoorPathEdge: Decodable, Equatable {
    let from: Int
    let to: Int
    let metres: Double

    init(from: Int, to: Int, metres: Double) {
        self.from = from
        self.to = to
        self.metres = metres
    }

    init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        from = try container.decode(Int.self)
        to = try container.decode(Int.self)
        metres = try container.decode(Double.self)
    }
}

struct IndoorPaths: Decodable, Equatable {
    let nodes: [IndoorCoordinate]
    let edges: [IndoorPathEdge]
}

struct IndoorCampus: Decodable, Equatable {
    let version: Int
    /// Must be shown wherever an outdoor route is shown (ODbL).
    let attribution: String
    let buildings: [IndoorCampusBuilding]
    let paths: IndoorPaths

    func building(id: String) -> IndoorCampusBuilding? {
        buildings.first { $0.id == id }
    }
}
