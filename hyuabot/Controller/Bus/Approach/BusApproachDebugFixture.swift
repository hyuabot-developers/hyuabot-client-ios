//
//  BusApproachDebugFixture.swift
//  hyuabot
//
//  Fake approach lists for screenshots: hyuabot://debug/bus-approach-sheet?fixture=data|empty|error|loading
//

#if DEBUG
    import Foundation

    enum BusApproachDebugFixture {
        enum Mode: String {
            /// Buses 3 stops away (22 seats) and two buses 9 stops away, each with the stop on either side shown,
            /// a gray "(미정차)" stop, and the three stops between them collapsed into one "⋮" row.
            case data
            /// No bus on the route nearby.
            case empty
            /// The server returned no approach list.
            case error
            /// Keeps the skeleton.
            case loading
        }

        private static let names = [
            "한양대게스트하우스", "경기테크노파크(미정차)", "한양대역", "본오동", "상록수역",
            "협성연립삼거리(경유)", "성안길", "사동", "신안산대학교", "안산역", "원곡동", "중앙역",
        ]

        static func stations(_ mode: Mode) -> [BusApproachStationInput]? {
            switch mode {
            case .error, .loading:
                return nil
            case .empty:
                return names.enumerated().map { BusApproachStationInput(sequence: 40 - $0, name: $1, vehicles: []) }
            case .data:
                return names.enumerated().map { index, name in
                    let vehicles: [BusApproachVehicleInput]
                    switch index {
                    case 2: vehicles = [BusApproachVehicleInput(seats: 22)]
                    case 8: vehicles = [BusApproachVehicleInput(seats: 30), BusApproachVehicleInput(seats: nil)]
                    default: vehicles = []
                    }
                    return BusApproachStationInput(sequence: 40 - index, name: name, vehicles: vehicles)
                }
            }
        }
    }
#endif
