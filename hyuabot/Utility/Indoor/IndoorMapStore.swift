//
//  IndoorMapStore.swift
//  hyuabot
//

import Foundation

/// Reads the indoor data shipped inside the app and keeps what it has read. Nothing is fetched from a server.
/// The files sit flat in the bundle: `IndoorCampus.json` and `IndoorBuilding_<id>.json`.
final class IndoorMapStore: @unchecked Sendable {
    static let shared = IndoorMapStore()

    static let campusResource = "IndoorCampus"
    static func buildingResource(id: String) -> String { "IndoorBuilding_\(id)" }

    private let bundle: Bundle
    private let lock = NSLock()
    private var loadedCampus = false
    private var cachedCampus: IndoorCampus?
    /// A nil value records a building whose file is missing or unreadable.
    private var buildings: [String: IndoorBuilding?] = [:]
    private var cachedCatalog: [MapCatalogBuilding]?

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    /// Nil when the file is missing, unreadable or of another format version.
    var campus: IndoorCampus? {
        lock.lock()
        defer { lock.unlock() }
        if !loadedCampus {
            loadedCampus = true
            let campus: IndoorCampus? = decode(Self.campusResource)
            cachedCampus = campus?.version == IndoorMapFormat.version ? campus : nil
        }
        return cachedCampus
    }

    /// The drawings of a building; nil when `campus.json` lists it without drawings or does not list it.
    func building(id: String) -> IndoorBuilding? {
        guard campus?.building(id: id)?.indoor == true else { return nil }
        lock.lock()
        defer { lock.unlock() }
        if let cached = buildings[id] { return cached }
        let decoded: IndoorBuilding? = decode(Self.buildingResource(id: id))
        let building = decoded?.version == IndoorMapFormat.version && decoded?.floors.isEmpty == false ? decoded : nil
        buildings[id] = .some(building)
        return building
    }

    /// Whether `campus.json` lists drawings for the building. Reads no building file.
    func hasDrawings(buildingID: String?) -> Bool {
        guard let buildingID else { return false }
        return campus?.building(id: buildingID)?.indoor == true
    }

    /// Where the room is on the drawings; nil when the building has none or the room is not on them.
    func locate(buildingID: String?, room: String?) -> IndoorRoomLocation? {
        guard let buildingID else { return nil }
        return IndoorRouter.locate(room: room, in: building(id: buildingID))
    }

    func route(from origin: IndoorRoutePlace, to destination: IndoorRoutePlace) -> IndoorRoute? {
        guard let campus else { return nil }
        return IndoorRouter(campus: campus) { [self] in building(id: $0) }.route(from: origin, to: destination)
    }

    /// The way between two buildings over the outdoor paths only, from door to door. The router gets no
    /// drawings, so no building file is read and the way never leads through a building.
    func outdoorRoute(from origin: IndoorRoutePlace, to destination: IndoorRoutePlace) -> IndoorRoute? {
        guard let campus else { return nil }
        return IndoorRouter(campus: campus) { _ in nil }
            .route(from: IndoorOutdoorRouteLogic.routed(origin), to: IndoorOutdoorRouteLogic.routed(destination))
    }

    /// The building as a route end when the server catalog is not there to name it: by its name in
    /// `campus.json`. Buildings without a pin cannot be routed to and are left out.
    func place(buildingNamed name: String, room: String? = nil) -> IndoorPlace? {
        guard let info = campus?.buildings.first(where: { $0.name == name && $0.pin != nil }) else { return nil }
        return IndoorPlace(buildingID: info.id, buildingName: info.name, roomNumber: room)
    }

    /// The buildings and rooms of the bundled data in the shape of the server catalog, for choosing route ends
    /// while the catalog has not been loaded (offline). Buildings without a pin are left out. Reads every
    /// building file the first time, so the main thread asks through `loadBundledCatalog`.
    var bundledCatalog: [MapCatalogBuilding] {
        lock.lock()
        let cached = cachedCatalog
        lock.unlock()
        if let cached { return cached }
        let catalog = MapCatalogLogic.prepared((campus?.buildings ?? []).compactMap { info -> MapCatalogBuilding? in
            guard let pin = info.pin else { return nil }
            let rooms = (building(id: info.id)?.floors ?? []).flatMap { floor in
                floor.spaces.flatMap { $0.rooms.map { MapCatalogRoom(name: $0.name, number: $0.number) } }
            }
            return MapCatalogBuilding(seq: info.id, name: info.name, latitude: pin.lat, longitude: pin.lon, url: nil, rooms: rooms)
        })
        lock.lock()
        cachedCatalog = catalog
        lock.unlock()
        return catalog
    }

    /// Gives the bundled catalog on the main thread: at once when it has been made, otherwise after it has been
    /// read in the background.
    func loadBundledCatalog(_ completion: @escaping @MainActor ([MapCatalogBuilding]) -> Void) {
        lock.lock()
        let cached = cachedCatalog
        lock.unlock()
        if let cached { return MainActor.assumeIsolated { completion(cached) } }
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let catalog = bundledCatalog
            DispatchQueue.main.async { completion(catalog) }
        }
    }

    private func decode<Value: Decodable>(_ resource: String) -> Value? {
        guard let url = bundle.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }
}
