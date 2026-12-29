//
//  IndoorMapLogic.swift
//  hyuabot
//

import CoreGraphics
import Foundation

/// A room found on a floor: the position of its space in `IndoorFloor.spaces`, and the room.
struct IndoorRoomHit: Equatable {
    let space: Int
    let room: IndoorRoom
}

/// What is written on a room of the floor plan: the lines, from the top, and the share of the normal font size.
struct IndoorRoomLabel: Equatable {
    let lines: [String]
    let fontScale: CGFloat
}

/// Display helpers for the indoor viewer and the route screen. No UIKit.
enum IndoorMapLogic {
    /// About 4 km/h.
    static let walkingMetresPerMinute = 67.0

    /// A rough walking time, at least one minute.
    static func walkingMinutes(metres: Double) -> Int {
        max(1, Int((metres / walkingMetresPerMinute).rounded(.up)))
    }

    static func roundedMetres(_ metres: Double) -> Int {
        Int(metres.rounded())
    }

    // MARK: Floors

    /// The position of the floor a building opens on: the first floor, else the lowest floor above ground,
    /// else the lowest floor.
    static func initialFloor(_ building: IndoorBuilding) -> Int {
        if let first = building.floors.firstIndex(where: { $0.level == 1 }) { return first }
        let above = building.floors.enumerated().filter { ($0.element.level ?? -1) >= 1 }
        return above.min { ($0.element.level ?? 0) < ($1.element.level ?? 0) }?.offset ?? 0
    }

    // MARK: Geometry

    /// Even-odd rule.
    static func contains(_ polygon: [IndoorPoint], _ point: CGPoint) -> Bool {
        guard polygon.count >= 3 else { return false }
        var inside = false
        var previous = polygon[polygon.count - 1]
        for current in polygon {
            let currentY = CGFloat(current.y)
            let previousY = CGFloat(previous.y)
            if (currentY > point.y) != (previousY > point.y) {
                let crossing = CGFloat(previous.x - current.x) * (point.y - currentY) / (previousY - currentY) + CGFloat(current.x)
                if point.x < crossing { inside.toggle() }
            }
            previous = current
        }
        return inside
    }

    static func bounds(_ polygon: [IndoorPoint]) -> CGRect? {
        guard let first = polygon.first else { return nil }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in polygon.dropFirst() {
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// The part of a floor that holds its corridors, spaces and room numbers. The drawing is often much larger.
    static func contentBounds(_ floor: IndoorFloor) -> CGRect? {
        let points = floor.corridors.flatMap { $0 } + floor.spaces.flatMap { $0.polygon + $0.rooms.map(\.point) }
        return bounds(points)
    }

    // MARK: Room labels

    /// The clear space kept between a label and each side of its room.
    static let labelMargin: CGFloat = 2
    static let labelMaximumLines = 3
    /// The smaller font tried when a name does not fit at the normal size.
    static let labelSmallScale: CGFloat = 0.8

    /// The room there is around a label point, in pixels: twice the distance to the nearest outline of the shape
    /// to the left or the right of the point, by twice the distance to the nearest above or below it. A side
    /// where the outline is not met counts to the edge of the shape's bounding box. `others` are the label
    /// points of the other rooms in the same space: each halves the room towards it, sideways when it lies
    /// more to the side and upright when it lies more above or below.
    static func labelBox(polygon: [IndoorPoint], point: IndoorPoint, others: [IndoorPoint]) -> CGSize {
        guard let bounds = bounds(polygon) else { return .zero }
        let centre = CGPoint(x: point.x, y: point.y)
        let sideways = crossings(polygon, along: centre.y) { CGPoint(x: $0.x, y: $0.y) }
        let upright = crossings(polygon, along: centre.x) { CGPoint(x: $0.y, y: $0.x) }
        var halfWidth = min(
            sideways.filter { $0 <= centre.x }.map { centre.x - $0 }.min() ?? max(0, centre.x - bounds.minX),
            sideways.filter { $0 >= centre.x }.map { $0 - centre.x }.min() ?? max(0, bounds.maxX - centre.x)
        )
        var halfHeight = min(
            upright.filter { $0 <= centre.y }.map { centre.y - $0 }.min() ?? max(0, centre.y - bounds.minY),
            upright.filter { $0 >= centre.y }.map { $0 - centre.y }.min() ?? max(0, bounds.maxY - centre.y)
        )
        for other in others {
            let distanceX = CGFloat(abs(other.x - point.x))
            let distanceY = CGFloat(abs(other.y - point.y))
            if distanceX >= distanceY {
                halfWidth = min(halfWidth, distanceX / 2)
            } else {
                halfHeight = min(halfHeight, distanceY / 2)
            }
        }
        return CGSize(width: halfWidth * 2, height: halfHeight * 2)
    }

    /// Where the outline of a polygon meets a line of constant `level`. `axes` gives a corner as (position
    /// along the line, position across it), so one function serves the level and the upright line.
    private static func crossings(_ polygon: [IndoorPoint], along level: CGFloat, axes: (IndoorPoint) -> CGPoint) -> [CGFloat] {
        guard polygon.count >= 3 else { return [] }
        var found: [CGFloat] = []
        var previous = axes(polygon[polygon.count - 1])
        for corner in polygon {
            let current = axes(corner)
            if (current.y > level) != (previous.y > level) {
                found.append(previous.x + (level - previous.y) / (current.y - previous.y) * (current.x - previous.x))
            }
            previous = current
        }
        return found
    }

    /// The label of a room that has `box` around its label point on the screen, the first of these that fits:
    /// the name at the normal font on up to three lines, then the same at the smaller font, both inside the box
    /// less the margin on every side; the number on one line at the normal and then the smaller font, which
    /// only has to be no wider than the box. Nil when none fits. `measure` gives the size of one line of text
    /// at a share of the normal font size.
    static func roomLabel(name: String, number: String, box: CGSize, measure: (String, CGFloat) -> CGSize) -> IndoorRoomLabel? {
        let width = box.width - labelMargin * 2
        let height = box.height - labelMargin * 2
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            for scale in [1, labelSmallScale] {
                guard let lines = wrap(trimmed, width: width, measure: { measure($0, scale) }),
                      lines.count <= labelMaximumLines else { continue }
                let total = lines.reduce(0) { $0 + measure($1, scale).height }
                if total <= height { return IndoorRoomLabel(lines: lines, fontScale: scale) }
            }
        }
        // The number only has to be no wider than the box, margin and height aside, so few rooms stay blank.
        guard !number.isEmpty else { return nil }
        return [1, labelSmallScale].first { measure(number, $0).width <= box.width }
            .map { IndoorRoomLabel(lines: [number], fontScale: $0) }
    }

    /// Lines no wider than `width`: words are kept whole and joined by one space while they fit; a word wider
    /// than `width` is cut between characters, and the words after it go on after its last piece. No line is a
    /// single character unless the whole text is: a last piece of one character takes one from the piece before
    /// it. Nil when that cannot be kept, or when a piece is still too wide.
    static func wrap(_ text: String, width: CGFloat, measure: (String) -> CGSize) -> [String]? {
        var lines: [String] = []
        var line = ""
        for word in text.split(whereSeparator: \.isWhitespace).map(String.init) {
            let joined = line.isEmpty ? word : line + " " + word
            if measure(joined).width <= width {
                line = joined
                continue
            }
            if !line.isEmpty { lines.append(line) }
            guard let pieces = cut(word, width: width, measure: measure), let last = pieces.last else { return nil }
            lines += pieces.dropLast()
            line = last
        }
        if !line.isEmpty { lines.append(line) }
        guard text.count == 1 || !lines.contains(where: { $0.count == 1 }) else { return nil }
        return lines
    }

    /// One word as pieces no wider than `width`, each as long as fits; the word itself when it fits.
    private static func cut(_ word: String, width: CGFloat, measure: (String) -> CGSize) -> [String]? {
        var pieces: [String] = []
        var piece = ""
        for character in word {
            if piece.isEmpty || measure(piece + String(character)).width <= width {
                piece.append(character)
            } else {
                pieces.append(piece)
                piece = String(character)
            }
        }
        if piece.count == 1, let before = pieces.popLast(), let moved = before.last {
            pieces.append(String(before.dropLast()))
            piece = String(moved) + piece
        }
        pieces.append(piece)
        return pieces.allSatisfy { measure($0).width <= width } ? pieces : nil
    }

    /// The room under a point of the floor, in pixels. Inside a space that holds several numbers the nearest
    /// number wins; otherwise the nearest number within `tolerance` pixels, which also finds rooms without a shape.
    static func room(at point: CGPoint, on floor: IndoorFloor, tolerance: CGFloat) -> IndoorRoomHit? {
        func distance(_ room: IndoorRoom) -> CGFloat {
            hypot(CGFloat(room.x) - point.x, CGFloat(room.y) - point.y)
        }
        for (index, space) in floor.spaces.enumerated() where !space.rooms.isEmpty && contains(space.polygon, point) {
            guard let room = space.rooms.min(by: { distance($0) < distance($1) }) else { continue }
            return IndoorRoomHit(space: index, room: room)
        }
        var best: (hit: IndoorRoomHit, distance: CGFloat)?
        for (index, space) in floor.spaces.enumerated() {
            for room in space.rooms {
                let length = distance(room)
                if length <= tolerance, length < (best?.distance ?? .infinity) {
                    best = (IndoorRoomHit(space: index, room: room), length)
                }
            }
        }
        return best?.hit
    }
}

/// One end of a route as the user picked it: a building, or a room of a building.
struct IndoorPlace: Equatable {
    /// `Building.seq`, which is the building id of the indoor data.
    let buildingID: String
    let buildingName: String
    let roomNumber: String?

    init(buildingID: String, buildingName: String, roomNumber: String? = nil) {
        self.buildingID = buildingID
        self.buildingName = buildingName
        self.roomNumber = roomNumber
    }

    init(_ building: MapCatalogBuilding, room: MapCatalogRoom? = nil) {
        self.init(buildingID: building.key, buildingName: building.name, roomNumber: room?.number)
    }

    var routePlace: IndoorRoutePlace { IndoorRoutePlace(building: buildingID, room: roomNumber) }

    /// "제3공학관 301호", or the building name alone.
    var title: String { title(building: buildingName) }

    /// The title with the building named as given: its translated name where the screen shows one.
    func title(building name: String) -> String {
        guard let roomNumber else { return name }
        return MapSheetLogic.resultLabel(building: name, numberText: MapSearchLogic.roomNumberText(roomNumber))
    }
}
