//
//  MapRecentStore.swift
//  hyuabot
//

import Foundation

/// The latest map searches the user picked, newest first, kept in UserDefaults.
struct MapRecentStore {
    static let key = "mapRecentSearchesV1"
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var recents: [MapRecent] {
        guard let data = defaults.data(forKey: Self.key) else { return [] }
        return (try? JSONDecoder().decode([MapRecent].self, from: data)) ?? []
    }

    func add(_ recent: MapRecent) {
        save(MapCatalogLogic.recents(recents, adding: recent))
    }

    func clear() {
        defaults.removeObject(forKey: Self.key)
    }

    private func save(_ recents: [MapRecent]) {
        guard let data = try? JSONEncoder().encode(recents) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
