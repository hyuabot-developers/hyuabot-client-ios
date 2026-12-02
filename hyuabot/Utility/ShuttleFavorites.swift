//
//  ShuttleFavorites.swift
//  hyuabot
//

import Foundation
import RxRelay

/// One favorite: a direction card at one boarding stop (not a whole stop).
/// The storage key matches Android: `"<stop id>|<destination key>"`, for example `dormitory_o|STATION`.
struct ShuttleFavorite: Hashable {
    let stop: ShuttleStopEnum
    /// The API destination value: STATION, TERMINAL, JUNGANG or CAMPUS.
    let destination: String

    /// Only directions the stop actually has are valid.
    init?(stop: ShuttleStopEnum, destination: String) {
        guard ShuttleDisplayLogic.destinations(stopID: ShuttleDisplayLogic.stopKey(stop)).contains(destination) else {
            return nil
        }
        self.stop = stop
        self.destination = destination
    }

    var key: String {
        "\(ShuttleDisplayLogic.stopKey(stop))|\(destination)"
    }

    /// The card index of this direction within its stop.
    var section: Int {
        ShuttleDisplayLogic.destinations(stopID: ShuttleDisplayLogic.stopKey(stop)).firstIndex(of: destination) ?? 0
    }

    /// Parses a stored key; unknown stops, directions the stop does not have and malformed keys give nil.
    static func from(_ key: String) -> ShuttleFavorite? {
        let parts = key.split(separator: "|", omittingEmptySubsequences: false)
        guard parts.count == 2, let stop = ShuttleStopEnum(stopKey: String(parts[0])) else { return nil }
        return ShuttleFavorite(stop: stop, destination: String(parts[1]))
    }

    /// Valid favorites from stored keys, without duplicates, ordered by stop tab and then by card order.
    static func list(_ keys: some Sequence<String>) -> [ShuttleFavorite] {
        var seen = Set<ShuttleFavorite>()
        return keys.compactMap(from).filter { seen.insert($0).inserted }.sorted {
            let lhsStop = ShuttleStopEnum.allCases.firstIndex(of: $0.stop) ?? 0
            let rhsStop = ShuttleStopEnum.allCases.firstIndex(of: $1.stop) ?? 0
            return lhsStop == rhsStop ? $0.section < $1.section : lhsStop < rhsStop
        }
    }

    /// The bare stop name, for example "기숙사".
    var stopName: String {
        switch stop {
        case .dormiotryOut: String(localized: "shuttle.stop.dormitory.out")
        case .shuttlecockOut: String(localized: "shuttle.stop.shuttlecock.out")
        case .station: String(localized: "shuttle.stop.station")
        case .terminal: String(localized: "shuttle.stop.terminal")
        case .jungangStation: String(localized: "shuttle.stop.jungang.station")
        case .shuttlecockIn: String(localized: "shuttle.stop.shuttlecock.in")
        }
    }

    /// The bare direction name without "방면", for example "한대앞".
    var directionName: String {
        Self.directionName(destination)
    }

    static func directionName(_ destination: String) -> String {
        switch destination {
        case "STATION": String(localized: "shuttle.stop.station")
        case "TERMINAL": String(localized: "shuttle.stop.terminal")
        case "JUNGANG": String(localized: "shuttle.stop.jungang.station")
        default: String(localized: "shuttle.realtime.favorite.direction.campus")
        }
    }
}

/// Saved shuttle favorites in `UserDefaults` (a `[String]` of Android-format keys).
@MainActor
final class ShuttleFavoritesStore {
    static let storageKey = "shuttle.favorites"
    static let shared = ShuttleFavoritesStore()

    private let defaults: UserDefaults
    /// The current favorites in display order; emits on every change.
    let changes: BehaviorRelay<[ShuttleFavorite]>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        changes = BehaviorRelay(value: ShuttleFavorite.list(defaults.stringArray(forKey: Self.storageKey) ?? []))
    }

    var favorites: [ShuttleFavorite] {
        changes.value
    }

    func contains(_ favorite: ShuttleFavorite) -> Bool {
        favorites.contains(favorite)
    }

    /// Adds the favorite, or removes it when it is already saved.
    func toggle(_ favorite: ShuttleFavorite) {
        var keys = defaults.stringArray(forKey: Self.storageKey) ?? []
        if keys.contains(favorite.key) {
            keys.removeAll { $0 == favorite.key }
        } else {
            keys.append(favorite.key)
        }
        defaults.set(keys, forKey: Self.storageKey)
        changes.accept(ShuttleFavorite.list(keys))
    }
}

/// Whether the realtime screen shows the favorites tab (Android ShuttleViewModel favoritesMode).
/// The choice is remembered for the process only, so a new screen keeps the last mode.
@MainActor
struct ShuttleFavoritesModePolicy {
    /// nil until the first screen in this process has read the favorites.
    private static var lastFavoritesMode: Bool?

    private(set) var isFavoritesMode: Bool

    /// A new screen. A deep link to a stop always opens that stop; otherwise the first screen in the process opens
    /// favorites when there are any, and later screens keep the last mode.
    init(hasFavorites: Bool, deepLinkStop: Bool) {
        isFavoritesMode = Self.lastFavoritesMode == true
        if deepLinkStop {
            setMode(false)
        } else {
            onFavoritesChanged(hasFavorites: hasFavorites)
        }
    }

    /// Returns true when the mode was turned off because the last favorite was removed.
    @discardableResult
    mutating func onFavoritesChanged(hasFavorites: Bool) -> Bool {
        if Self.lastFavoritesMode == nil {
            setMode(hasFavorites)
        }
        guard !hasFavorites, isFavoritesMode else { return false }
        setMode(false)
        return true
    }

    mutating func selectFavorites(hasFavorites: Bool) {
        if hasFavorites {
            setMode(true)
        }
    }

    mutating func selectStop() {
        setMode(false)
    }

    mutating func returnToNearest() {
        setMode(false)
    }

    private mutating func setMode(_ isOn: Bool) {
        isFavoritesMode = isOn
        Self.lastFavoritesMode = isOn
    }

    /// Tests: forget the process memory, as on a fresh launch.
    static func resetProcessMemory() {
        lastFavoritesMode = nil
    }
}
