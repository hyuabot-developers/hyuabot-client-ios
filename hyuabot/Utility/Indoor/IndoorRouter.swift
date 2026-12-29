//
//  IndoorRouter.swift
//  hyuabot
//

import Foundation

/// One end of a route: a building, and optionally a room number of that building.
struct IndoorRoutePlace: Equatable {
    let building: String
    let room: String?

    init(building: String, room: String? = nil) {
        self.building = building
        self.room = room
    }
}

/// How two consecutive legs are joined.
enum IndoorRouteConnector: Equatable {
    case stairs
    case elevator
    /// A building exit, between an indoor leg and the outdoor leg.
    case exit
}

enum IndoorRouteLeg: Equatable {
    /// `floor` is the floor index; `points` are pixels of that floor.
    case indoor(building: String, floor: Int, points: [IndoorPoint], metres: Double)
    /// The first and the last point are the exit, or the building pin, the leg starts and ends at.
    case outdoor(points: [IndoorCoordinate], metres: Double)

    var metres: Double {
        switch self {
        case let .indoor(_, _, _, metres), let .outdoor(_, metres): metres
        }
    }
}

struct IndoorRoute: Equatable {
    /// The whole length, stairs and elevators included.
    let metres: Double
    let legs: [IndoorRouteLeg]
    /// `connectors[i]` joins `legs[i]` and `legs[i + 1]`.
    let connectors: [IndoorRouteConnector]
    /// False when the route starts from the building pin: no room was given, the building has no drawings,
    /// or the room is not on the drawings.
    let originOnDrawing: Bool
    let destinationOnDrawing: Bool
}

/// Where a room is on the drawings: positions in `IndoorBuilding.floors`, `IndoorFloor.nodes` and `.spaces`.
struct IndoorRoomLocation: Equatable {
    let floor: Int
    let node: Int
    let space: Int
    let room: IndoorRoom
}

/// Room-to-room routes over the bundled data. The app currently routes building to building only, without
/// drawings (`IndoorMapStore.outdoorRoute`); the room level is kept, with its tests, for later. A port of the reference router (`route.py`, format version 1):
/// the graph holds the nodes of the two buildings and the outdoor paths only, and the shortest way is found
/// with Dijkstra. Ties are not specified, so only the total length is comparable between implementations.
struct IndoorRouter {
    let campus: IndoorCampus
    /// Gives the drawings of a building, or nil when it has none.
    let building: (String) -> IndoorBuilding?

    /// The first node, in floor then node order, whose space holds the room number.
    static func locate(room: String?, in building: IndoorBuilding?) -> IndoorRoomLocation? {
        guard let building, let room, !room.isEmpty else { return nil }
        for (floorPosition, floor) in building.floors.enumerated() {
            for (nodeIndex, node) in floor.nodes.enumerated() {
                guard let space = node.space, floor.spaces.indices.contains(space),
                      let match = floor.spaces[space].rooms.first(where: { $0.number == room }) else { continue }
                return IndoorRoomLocation(floor: floorPosition, node: nodeIndex, space: space, room: match)
            }
        }
        return nil
    }

    /// Nil when there is no way, or when a building is not in `campus.json`. When there is no way between the two
    /// places, an end that is a room and cannot reach the outdoor paths is replaced by its building's pin and the
    /// route is looked for once more.
    func route(from origin: IndoorRoutePlace, to destination: IndoorRoutePlace) -> IndoorRoute? {
        var graph = Graph(pathCount: campus.paths.nodes.count)
        for edge in campus.paths.edges {
            graph.link(edge.from, edge.to, metres: edge.metres, kind: .outdoor)
        }
        guard let source = graph.place(origin, router: self), let target = graph.place(destination, router: self) else { return nil }
        if let path = graph.shortestPath(from: source, to: target) { return makeRoute(graph: graph, path: path) }
        let secondSource = graph.pinUnlessReachesOutdoors(source)
        let secondTarget = graph.pinUnlessReachesOutdoors(target)
        guard secondSource != source || secondTarget != target,
              let path = graph.shortestPath(from: secondSource, to: secondTarget) else { return nil }
        return makeRoute(graph: graph, path: path)
    }

    // MARK: Legs

    private struct LegBuilder {
        var building = ""
        var floor = 0
        var isOutdoor = false
        var pixels: [IndoorPoint] = []
        var coordinates: [IndoorCoordinate] = []
        var metres = 0.0

        var leg: IndoorRouteLeg {
            isOutdoor ? .outdoor(points: coordinates, metres: metres)
                : .indoor(building: building, floor: floor, points: pixels, metres: metres)
        }
    }

    private func makeRoute(graph: Graph, path: Graph.Path) -> IndoorRoute {
        var legs: [LegBuilder] = []
        var connectors: [IndoorRouteConnector] = []
        let nodes = path.nodes.map { graph.nodes[$0] }

        func appendLeg(_ leg: LegBuilder, step: Int) {
            if !legs.isEmpty, step > 0 { connectors.append(path.kinds[step - 1].connector) }
            legs.append(leg)
        }

        for (step, node) in nodes.enumerated() {
            let previous = step > 0 ? nodes[step - 1] : nil
            /// The length of the edge that leads to this node.
            let cost = step > 0 ? path.costs[step - 1] : 0
            if case .path(let index) = node {
                if legs.last?.isOutdoor != true {
                    var leg = LegBuilder(isOutdoor: true)
                    // The outdoor leg starts where the exit or the pin lies on the map.
                    if let previous, let start = outdoorPoint(previous, near: index, graph: graph) { leg.coordinates.append(start) }
                    appendLeg(leg, step: step)
                }
                legs[legs.count - 1].coordinates.append(campus.paths.nodes[index])
                legs[legs.count - 1].metres += cost
                continue
            }
            if legs.last?.isOutdoor == true, case .path(let near) = previous {
                if let end = outdoorPoint(node, near: near, graph: graph) { legs[legs.count - 1].coordinates.append(end) }
                legs[legs.count - 1].metres += cost
            }
            guard case let .indoor(slot, floorPosition, nodeIndex) = node else { continue }
            let building = graph.buildings[slot]
            let floor = building.drawing?.floors[floorPosition]
            let floorIndex = floor?.index ?? floorPosition
            if legs.last.map({ $0.isOutdoor || $0.building != building.id || $0.floor != floorIndex }) ?? true {
                appendLeg(LegBuilder(building: building.id, floor: floorIndex), step: step)
            } else {
                legs[legs.count - 1].metres += cost
            }
            if let point = floor?.nodes[nodeIndex].point { legs[legs.count - 1].pixels.append(point) }
        }

        return IndoorRoute(
            metres: path.metres, legs: legs.map(\.leg), connectors: connectors,
            originOnDrawing: nodes.first?.isIndoor == true, destinationOnDrawing: nodes.last?.isIndoor == true
        )
    }

    /// Where an indoor exit node or a pin lies on the map. A pin lies at the path node `near` it on the route:
    /// the door of its building that was taken.
    private func outdoorPoint(_ node: Graph.Node, near: Int, graph: Graph) -> IndoorCoordinate? {
        switch node {
        case .path:
            return nil
        case .pin:
            return campus.paths.nodes.indices.contains(near) ? campus.paths.nodes[near] : nil
        case let .indoor(slot, floorPosition, nodeIndex):
            let building = graph.buildings[slot]
            let floorIndex = building.drawing?.floors[floorPosition].index ?? floorPosition
            return building.info.exits.first { $0.floor == floorIndex && $0.node == nodeIndex }?.coordinate
        }
    }
}

// MARK: - Graph

private struct Graph {
    enum Node: Equatable {
        case path(Int)
        /// `building` is a position in `Graph.buildings`; `floor` a position in the building's `floors`.
        case indoor(building: Int, floor: Int, node: Int)
        case pin(building: Int)

        var isIndoor: Bool {
            if case .indoor = self { return true }
            return false
        }
    }

    enum EdgeKind {
        case walk
        case stairs
        case elevator
        /// An exit or a pin joining an outdoor path node.
        case attach
        case outdoor

        /// How the legs on the two sides of this edge are joined.
        var connector: IndoorRouteConnector {
            switch self {
            case .stairs: .stairs
            case .elevator: .elevator
            default: .exit
            }
        }
    }

    struct Edge {
        let to: Int
        let metres: Double
        let kind: EdgeKind
    }

    struct LoadedBuilding {
        let id: String
        let info: IndoorCampusBuilding
        let drawing: IndoorBuilding?
        let pin: Int
        /// The graph id of node 0 of each floor.
        let floorOffsets: [Int]
    }

    /// `nodes[i]` is reached from `nodes[i - 1]` over an edge of `kinds[i - 1]` that is `costs[i - 1]` long.
    struct Path {
        let metres: Double
        let nodes: [Int]
        let kinds: [EdgeKind]
        let costs: [Double]
    }

    private(set) var nodes: [Node]
    private(set) var adjacency: [[Edge]]
    private(set) var buildings: [LoadedBuilding] = []

    init(pathCount: Int) {
        nodes = (0..<pathCount).map(Node.path)
        adjacency = Array(repeating: [], count: pathCount)
    }

    private mutating func add(_ node: Node) -> Int {
        nodes.append(node)
        adjacency.append([])
        return nodes.count - 1
    }

    mutating func link(_ first: Int, _ second: Int, metres: Double, kind: EdgeKind) {
        guard adjacency.indices.contains(first), adjacency.indices.contains(second) else { return }
        adjacency[first].append(Edge(to: second, metres: metres, kind: kind))
        adjacency[second].append(Edge(to: first, metres: metres, kind: kind))
    }

    /// Adds a building's floors, links, exits and pin once; nil when the building is not in `campus.json`.
    private mutating func load(_ id: String, router: IndoorRouter) -> Int? {
        if let slot = buildings.firstIndex(where: { $0.id == id }) { return slot }
        guard let info = router.campus.building(id: id) else { return nil }
        let slot = buildings.count
        let drawing = info.indoor ? router.building(id) : nil
        let pin = add(.pin(building: slot))
        let offsets = drawing.map { addDrawing($0, exits: info.exits, slot: slot) } ?? []
        if let pinInfo = info.pin {
            link(pin, pinInfo.path, metres: pinInfo.metres, kind: .attach)
            // "The building" is reached at whichever of its doors is nearest.
            for exit in info.exits where exit.path != pinInfo.path {
                link(pin, exit.path, metres: exit.metres, kind: .attach)
            }
        }
        buildings.append(LoadedBuilding(id: id, info: info, drawing: drawing, pin: pin, floorOffsets: offsets))
        return slot
    }

    /// Adds the floors, the links between them and the exits; returns the graph id of node 0 of each floor.
    private mutating func addDrawing(_ drawing: IndoorBuilding, exits: [IndoorExit], slot: Int) -> [Int] {
        let offsets = drawing.floors.enumerated().map { addFloor($1, building: slot, position: $0) }
        let positions = Dictionary(drawing.floors.enumerated().map { ($1.index, $0) }) { first, _ in first }
        /// `reference` is `[floor index, node index]`.
        func graphNode(_ reference: [Int]) -> Int? {
            guard reference.count == 2, let position = positions[reference[0]],
                  drawing.floors[position].nodes.indices.contains(reference[1]) else { return nil }
            return offsets[position] + reference[1]
        }
        for item in drawing.links {
            guard let first = graphNode(item.from), let second = graphNode(item.to) else { continue }
            link(first, second, metres: item.metres, kind: item.isStairs ? .stairs : .elevator)
        }
        for exit in exits {
            guard let node = graphNode([exit.floor, exit.node]) else { continue }
            link(node, exit.path, metres: exit.metres, kind: .attach)
        }
        return offsets
    }

    /// Adds one floor's nodes and edges; an edge is as long as its pixels times the floor's metres per pixel.
    private mutating func addFloor(_ floor: IndoorFloor, building: Int, position: Int) -> Int {
        let offset = nodes.count
        for index in floor.nodes.indices { _ = add(.indoor(building: building, floor: position, node: index)) }
        for edge in floor.edges where edge.count == 2 {
            guard floor.nodes.indices.contains(edge[0]), floor.nodes.indices.contains(edge[1]) else { continue }
            let first = floor.nodes[edge[0]]
            let second = floor.nodes[edge[1]]
            let pixels = hypot(Double(first.x - second.x), Double(first.y - second.y))
            link(offset + edge[0], offset + edge[1], metres: floor.scale * pixels, kind: .walk)
        }
        return offset
    }

    /// The graph node of a room, or of the building's pin.
    mutating func place(_ place: IndoorRoutePlace, router: IndoorRouter) -> Int? {
        guard let slot = load(place.building, router: router) else { return nil }
        let building = buildings[slot]
        if let location = IndoorRouter.locate(room: place.room, in: building.drawing) {
            return building.floorOffsets[location.floor] + location.node
        }
        return building.pin
    }

    /// The node itself when it is a pin or can reach an outdoor path node; otherwise the pin of its building.
    func pinUnlessReachesOutdoors(_ node: Int) -> Int {
        guard case .indoor(let slot, _, _) = nodes[node] else { return node }
        var seen = Set([node])
        var pending = [node]
        while let current = pending.popLast() {
            if case .path = nodes[current] { return node }
            for edge in adjacency[current] where seen.insert(edge.to).inserted { pending.append(edge.to) }
        }
        return buildings[slot].pin
    }

    func shortestPath(from source: Int, to target: Int) -> Path? {
        var distance = Array(repeating: Double.infinity, count: nodes.count)
        var previous = Array(repeating: -1, count: nodes.count)
        var previousEdge: [Edge?] = Array(repeating: nil, count: nodes.count)
        var heap = MinHeap()
        distance[source] = 0
        heap.push(0, source)
        while let (metres, node) = heap.pop() {
            if node == target { break }
            if metres > distance[node] { continue }
            // A pin is an end of a route, never a way through.
            if node != source, case .pin = nodes[node] { continue }
            for edge in adjacency[node] {
                let next = metres + edge.metres
                if next < distance[edge.to] {
                    distance[edge.to] = next
                    previous[edge.to] = node
                    previousEdge[edge.to] = edge
                    heap.push(next, edge.to)
                }
            }
        }
        guard distance[target].isFinite else { return nil }
        var order = [target]
        var kinds: [EdgeKind] = []
        var costs: [Double] = []
        var current = target
        while current != source, let edge = previousEdge[current] {
            kinds.append(edge.kind)
            costs.append(edge.metres)
            current = previous[current]
            order.append(current)
        }
        return Path(metres: distance[target], nodes: order.reversed(), kinds: kinds.reversed(), costs: costs.reversed())
    }
}

/// A binary min-heap of (metres, node).
private struct MinHeap {
    private var items: [(Double, Int)] = []

    mutating func push(_ metres: Double, _ node: Int) {
        items.append((metres, node))
        var child = items.count - 1
        while child > 0 {
            let parent = (child - 1) / 2
            guard items[child].0 < items[parent].0 else { break }
            items.swapAt(child, parent)
            child = parent
        }
    }

    mutating func pop() -> (Double, Int)? {
        guard let first = items.first else { return nil }
        let last = items.removeLast()
        guard !items.isEmpty else { return first }
        items[0] = last
        var parent = 0
        while true {
            let left = parent * 2 + 1
            let right = left + 1
            var smallest = parent
            if left < items.count, items[left].0 < items[smallest].0 { smallest = left }
            if right < items.count, items[right].0 < items[smallest].0 { smallest = right }
            guard smallest != parent else { break }
            items.swapAt(parent, smallest)
            parent = smallest
        }
        return first
    }
}
