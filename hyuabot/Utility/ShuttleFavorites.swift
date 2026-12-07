//
//  ShuttleFavorites.swift
//  hyuabot
//

import Foundation

/// One direction card of one stop: `section` indexes the stop's direction list (the realtime table's sections).
struct ShuttleStopDirection: Hashable {
    /// Stop chip order, which is also the order favourites are listed in.
    static let stopOrder: [ShuttleStopEnum] = [.dormiotryOut, .shuttlecockOut, .station, .terminal, .jungangStation, .shuttlecockIn]

    let stop: ShuttleStopEnum
    let section: Int

    init?(stop: ShuttleStopEnum, section: Int) {
        guard Self.sectionCount(of: stop) > section, section >= 0 else { return nil }
        self.stop = stop
        self.section = section
    }

    static func sectionCount(of stop: ShuttleStopEnum) -> Int {
        switch stop {
        case .dormiotryOut, .shuttlecockOut, .station: 3
        case .terminal, .jungangStation, .shuttlecockIn: 1
        }
    }

    static func all(of stop: ShuttleStopEnum) -> [ShuttleStopDirection] {
        (0 ..< sectionCount(of: stop)).compactMap { ShuttleStopDirection(stop: stop, section: $0) }
    }

    /// API destination value of this card (`STATION`, `TERMINAL`, `JUNGANG`, `CAMPUS`).
    var destination: String {
        ShuttleDisplayLogic.destinationKey(stopID: ShuttleDisplayLogic.stopKey(stop), section: section) ?? ""
    }

    /// Section header of the stop screen, e.g. "한대앞 방면".
    var titleKey: String.LocalizationValue {
        switch destination {
        case "STATION": "shuttle.desination.subway"
        case "TERMINAL": "shuttle.desination.terminal"
        case "JUNGANG": "shuttle.desination.jungang_station"
        default: "shuttle.desination.dormitory"
        }
    }

    var stopTitleKey: String.LocalizationValue {
        switch stop {
        case .dormiotryOut: "shuttle.stop.dormitory.out"
        case .shuttlecockOut: "shuttle.stop.shuttlecock.out"
        case .station: "shuttle.stop.station"
        case .terminal: "shuttle.stop.terminal"
        case .jungangStation: "shuttle.stop.jungang.station"
        case .shuttlecockIn: "shuttle.stop.shuttlecock.in"
        }
    }

    /// Short destination name for "stop → destination" favourite headers.
    var destinationShortKey: String.LocalizationValue {
        switch destination {
        case "STATION": "shuttle.destination.shorten.station"
        case "TERMINAL": "shuttle.destination.shorten.terminal"
        case "JUNGANG": "shuttle.destination.shorten.jungang_station"
        default: "shuttle.destination.shorten.campus"
        }
    }

    /// Storage key shared with Android: `stopId|DESTINATION`, e.g. `dormitory_o|STATION`.
    var favoriteKey: String {
        "\(ShuttleDisplayLogic.stopKey(stop))|\(destination)"
    }

    init?(favoriteKey: String) {
        let parts = favoriteKey.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2,
              let stop = Self.stopOrder.first(where: { ShuttleDisplayLogic.stopKey($0) == parts[0] }),
              let direction = Self.all(of: stop).first(where: { $0.destination == parts[1] })
        else { return nil }
        self = direction
    }

    /// Drops unknown keys and directions the stop doesn't have, then orders by stop chip and card order.
    static func favorites(from keys: [String]) -> [ShuttleStopDirection] {
        Set(keys.compactMap(ShuttleStopDirection.init(favoriteKey:))).sorted {
            let lhs = stopOrder.firstIndex(of: $0.stop) ?? 0
            let rhs = stopOrder.firstIndex(of: $1.stop) ?? 0
            return lhs == rhs ? $0.section < $1.section : lhs < rhs
        }
    }
}

/// Saved shuttle favourites. Posts `didChange` after every toggle.
@MainActor
final class ShuttleFavoriteStore {
    static let shared = ShuttleFavoriteStore()
    static let didChange = Notification.Name("ShuttleFavoriteStore.didChange")
    /// The key main's favourites store used, so favourites saved there carry over.
    static let storageKey = "shuttle.favorites"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var favorites: [ShuttleStopDirection] {
        ShuttleStopDirection.favorites(from: defaults.stringArray(forKey: Self.storageKey) ?? [])
    }

    func contains(_ direction: ShuttleStopDirection) -> Bool {
        favorites.contains(direction)
    }

    func toggle(_ direction: ShuttleStopDirection) {
        var current = favorites
        if let index = current.firstIndex(of: direction) {
            current.remove(at: index)
        } else {
            current.append(direction)
        }
        defaults.set(ShuttleStopDirection.favorites(from: current.map(\.favoriteKey)).map(\.favoriteKey), forKey: Self.storageKey)
        NotificationCenter.default.post(name: Self.didChange, object: self)
    }
}
