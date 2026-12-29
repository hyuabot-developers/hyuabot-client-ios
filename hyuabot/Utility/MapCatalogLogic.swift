//
//  MapCatalogLogic.swift
//  hyuabot
//

import Foundation

/// One room of a catalog building. `number` is what the server stores (`301`, `B01-1`, `101~105`).
struct MapCatalogRoom: Equatable {
    let name: String
    let number: String
}

/// One building of the catalog (MapBuildingCatalogQuery): every building with all of its rooms.
struct MapCatalogBuilding: Equatable {
    let seq: String?
    let name: String
    let latitude: Double
    let longitude: Double
    let url: String?
    let rooms: [MapCatalogRoom]

    /// `seq` when it is not empty, otherwise the name.
    var key: String {
        let trimmed = seq?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? name : trimmed
    }
}

/// The floor a room number points at (Android `MapLogic.floor`).
enum MapFloor: Hashable {
    case basement
    case level(Int)
    case mezzanine
    case other

    var sortOrder: Int {
        switch self {
        case .basement: -1
        case .level(let level): level
        case .mezzanine: 100
        case .other: 1000
        }
    }
}

struct MapFloorSection: Equatable {
    let floor: MapFloor
    let rooms: [MapCatalogRoom]
}

struct MapCatalogRoomMatch: Equatable {
    let building: MapCatalogBuilding
    let room: MapCatalogRoom
}

/// A local search result. `rooms` holds at most `MapCatalogLogic.roomLimit` rows; `roomTotal` is the real count.
struct MapCatalogSearchResult: Equatable {
    let buildings: [MapCatalogBuilding]
    let rooms: [MapCatalogRoomMatch]
    let roomTotal: Int
}

/// A stored recent search: a building, or a room of a building. Rooms are kept by number because
/// the server gives a room a new `seq` on every reload.
enum MapRecent: Codable, Equatable {
    case building(key: String)
    case room(key: String, number: String)
}

/// A recent resolved against the catalog.
enum MapRecentItem: Equatable {
    case building(MapCatalogBuilding)
    case room(MapCatalogRoomMatch)
}

/// What the selection panel shows under its header.
struct MapPanelActions: Equatable {
    var showsRooms: Bool
    var roomsEnabled: Bool
    var showsGuide: Bool
    var guideEnabled: Bool
    /// The "no indoor information" caption that replaces both buttons.
    var showsNoInfo: Bool
}

/// Catalog helpers shared with Android's MapLogic.kt: floors, local search and recents.
enum MapCatalogLogic {
    static let refreshInterval: TimeInterval = 24 * 60 * 60
    static let roomLimit = 200
    static let recentLimit = 10

    /// The in-memory catalog is refetched once it is older than 24 hours.
    static func needsRefresh(loadedAt: Date?, now: Date) -> Bool {
        guard let loadedAt else { return true }
        return now.timeIntervalSince(loadedAt) >= refreshInterval
    }

    static func building(named name: String, in catalog: [MapCatalogBuilding]) -> MapCatalogBuilding? {
        catalog.first { $0.name == name }
    }

    static func building(key: String, in catalog: [MapCatalogBuilding]) -> MapCatalogBuilding? {
        catalog.first { $0.key == key }
    }

    // MARK: Floors

    static func floor(_ number: String) -> MapFloor {
        let characters = Array(number.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let first = characters.first else { return .other }
        if first == "B" || first == "b" { return .basement }
        if first == "M" || first == "m" {
            return characters.count > 1 && isDigit(characters[1]) ? .mezzanine : .other
        }
        // `^(\d)\d\d(\D.*)?$`, where the first digit is 1-9.
        guard characters.count >= 3, characters[0..<3].allSatisfy(isDigit),
              characters.count == 3 || !isDigit(characters[3]),
              let level = first.wholeNumberValue, level >= 1 else { return .other }
        return .level(level)
    }

    /// The non-empty floors in sort order, each with its rooms in natural number order.
    static func floors(_ building: MapCatalogBuilding) -> [MapFloorSection] {
        var grouped: [MapFloor: [MapCatalogRoom]] = [:]
        for room in sortedByNumber(building.rooms) { grouped[floor(room.number), default: []].append(room) }
        return grouped.keys.sorted { $0.sortOrder < $1.sortOrder }.map { MapFloorSection(floor: $0, rooms: grouped[$0] ?? []) }
    }

    static func floorLabel(_ floor: MapFloor) -> String {
        switch floor {
        case .basement: String(localized: "map.floor.basement")
        case .level(let level): String(format: String(localized: "map.floor.level"), level)
        case .mezzanine: String(localized: "map.floor.mezzanine")
        case .other: String(localized: "map.floor.other")
        }
    }

    /// The floor the detail screen opens on: the given room's floor, else floor 1, else the first floor.
    static func initialFloor(_ sections: [MapFloorSection], roomNumber: String?) -> MapFloor? {
        if let roomNumber {
            let target = floor(roomNumber)
            if sections.contains(where: { $0.floor == target }) { return target }
        }
        if sections.contains(where: { $0.floor == .level(1) }) { return .level(1) }
        return sections.first?.floor
    }

    /// `101`, `101-1`, `102`: the leading digits as a number, then the rest as text. Numbers without
    /// leading digits (`B01`, `M01`) come first.
    static func numberPrecedes(_ lhs: String, _ rhs: String) -> Bool {
        let left = numberSortKey(lhs)
        let right = numberSortKey(rhs)
        if left.value != right.value { return left.value < right.value }
        return left.rest < right.rest
    }

    private static func numberSortKey(_ number: String) -> (value: Int, rest: String) {
        let trimmed = number.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.prefix(while: isDigit)
        return (Int(digits) ?? -1, String(trimmed.dropFirst(digits.count)))
    }

    /// The catalog as the app keeps it: every building's rooms in number order. Done once when a catalog is
    /// loaded, so a search does not sort for every keystroke.
    static func prepared(_ catalog: [MapCatalogBuilding]) -> [MapCatalogBuilding] {
        catalog.map {
            MapCatalogBuilding(
                seq: $0.seq, name: $0.name, latitude: $0.latitude, longitude: $0.longitude, url: $0.url, rooms: sortedByNumber($0.rooms)
            )
        }
    }

    private static func sortedByNumber(_ rooms: [MapCatalogRoom]) -> [MapCatalogRoom] {
        rooms.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.number == rhs.element.number { return lhs.offset < rhs.offset }
                return numberPrecedes(lhs.element.number, rhs.element.number)
            }
            .map(\.element)
    }

    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    // MARK: Search

    /// Trim, lowercase and collapse inner whitespace.
    static func normalized(_ keyword: String) -> String {
        keyword.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func stripped(_ text: String) -> String {
        String(text.lowercased().filter { !$0.isWhitespace })
    }

    /// The keyword as a room-number query: one trailing `호` removed, then only digits, `B`/`M`, `-` and `~`.
    static func numberQuery(_ part: String) -> String? {
        let query = part.hasSuffix("호") ? String(part.dropLast()) : part
        guard !query.isEmpty, query.allSatisfy({ isDigit($0) || "bm-~".contains($0) }) else { return nil }
        return query
    }

    /// 0 exact number, 1 number prefix, 2 name; nil when the room does not match `part` (already normalised).
    private static func rank(_ room: MapCatalogRoom, part: String, number: String?) -> Int? {
        guard !part.isEmpty else { return nil }
        if let number {
            let roomNumber = room.number.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if roomNumber == number { return 0 }
            if roomNumber.hasPrefix(number) { return 1 }
        }
        return room.name.lowercased().contains(part) ? 2 : nil
    }

    /// The room parts to try inside one building (rule 3): the text after the last space when the text before it
    /// is part of the building name, and what follows the building name when the keyword starts with it.
    private static func roomParts(key: String, strippedKey: String, strippedName: String) -> [String] {
        var parts: [String] = []
        if let space = key.lastIndex(of: " ") {
            let buildingPart = stripped(String(key[..<space]))
            if !buildingPart.isEmpty, strippedName.contains(buildingPart) { parts.append(String(key[key.index(after: space)...])) }
        }
        if !strippedName.isEmpty, strippedKey.hasPrefix(strippedName) {
            parts.append(String(strippedKey.dropFirst(strippedName.count)))
        }
        return parts.filter { !$0.isEmpty }
    }

    /// `catalog` is a prepared catalog (`prepared`): rooms come out in the order they are stored in.
    static func search(_ keyword: String, in catalog: [MapCatalogBuilding]) -> MapCatalogSearchResult {
        let key = normalized(keyword)
        guard !key.isEmpty else { return MapCatalogSearchResult(buildings: [], rooms: [], roomTotal: 0) }
        let strippedKey = stripped(key)
        let keyNumber = numberQuery(key)
        var buildings: [MapCatalogBuilding] = []
        var groups: [[MapCatalogRoomMatch]] = [[], [], []]
        for building in catalog {
            let strippedName = stripped(building.name)
            if building.name.lowercased().contains(key) || strippedName.contains(strippedKey) { buildings.append(building) }
            let parts = roomParts(key: key, strippedKey: strippedKey, strippedName: strippedName).map { ($0, numberQuery($0)) }
            for room in building.rooms {
                let ranks = [rank(room, part: key, number: keyNumber)] + parts.map { rank(room, part: $0.0, number: $0.1) }
                guard let best = ranks.compactMap({ $0 }).min() else { continue }
                groups[best].append(MapCatalogRoomMatch(building: building, room: room))
            }
        }
        let rooms = groups.flatMap { $0 }
        return MapCatalogSearchResult(buildings: buildings, rooms: Array(rooms.prefix(roomLimit)), roomTotal: rooms.count)
    }

    // MARK: Recents

    /// Newest first, without duplicates, at most `recentLimit`.
    static func recents(_ recents: [MapRecent], adding recent: MapRecent) -> [MapRecent] {
        Array(([recent] + recents.filter { $0 != recent }).prefix(recentLimit))
    }

    /// Entries whose building or room is no longer in the catalog are dropped.
    static func resolve(_ recents: [MapRecent], in catalog: [MapCatalogBuilding]) -> [MapRecentItem] {
        recents.compactMap { recent in
            switch recent {
            case .building(let key):
                return building(key: key, in: catalog).map(MapRecentItem.building)
            case let .room(key, number):
                guard let building = building(key: key, in: catalog),
                      let room = building.rooms.first(where: { $0.number == number }) else { return nil }
                return .room(MapCatalogRoomMatch(building: building, room: room))
            }
        }
    }

    // MARK: Selection panel

    /// `building` is the selected building's catalog entry; `fallbackGuide` is whether the region lookup has a guide link.
    static func panelActions(catalogLoaded: Bool, building: MapCatalogBuilding?, fallbackGuide: Bool) -> MapPanelActions {
        var actions = MapPanelActions(
            showsRooms: true, roomsEnabled: false, showsGuide: true, guideEnabled: fallbackGuide, showsNoInfo: false
        )
        // No catalog: today's guide button plus the rooms button, disabled.
        guard catalogLoaded else { return actions }
        guard let building else {
            // A pin that is not a catalog building looks as it always did.
            actions.showsRooms = false
            return actions
        }
        actions.roomsEnabled = !building.rooms.isEmpty
        actions.guideEnabled = MapSheetLogic.guideURL(building.url) != nil || fallbackGuide
        if !actions.roomsEnabled, !actions.guideEnabled {
            actions.showsRooms = false
            actions.showsGuide = false
            actions.showsNoInfo = true
        }
        return actions
    }
}
