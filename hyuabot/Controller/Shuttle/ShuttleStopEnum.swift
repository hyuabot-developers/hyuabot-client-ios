//
//  ShuttleStopEnum.swift
//  hyuabot
//

/// Declaration order is the stop tab order.
enum ShuttleStopEnum: CaseIterable {
    case dormiotryOut
    case shuttlecockOut
    case station
    case terminal
    case jungangStation
    case shuttlecockIn

    /// The stop for an API stop ID such as `dormitory_o`.
    init?(stopKey: String) {
        guard let stop = Self.allCases.first(where: { ShuttleDisplayLogic.stopKey($0) == stopKey }) else { return nil }
        self = stop
    }
}
