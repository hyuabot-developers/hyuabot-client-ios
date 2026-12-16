//
//  BusAlternativeRoute.swift
//  hyuabot
//
//  Multi-leg alternatives (shuttle, bus, subway, walk) between campus and Sangnoksu, Seoul (Seocho/Gyodae/Gangnam)
//  or Suwon Station. Pure logic: every time is in whole minutes from now.
//

import Foundation

/// A place a route starts, changes or ends at.
enum BusAlternativePlace: Equatable {
    case shuttlecock
    case dormitory
    case kitech
    case convention
    case handae
    case sangnoksu
    case sadang
    case hanyangEntrance
    case suwonStation
    case seoul(BusSeoulTargetStop)
}

enum CampusOrigin: Equatable {
    case shuttlecock
    case dormitory
    /// KITECH, between the dormitory and Shuttlecock: buses board at its own stop, the shuttle at the dormitory.
    case kitech

    /// Where the shuttle is boarded.
    var place: BusAlternativePlace {
        self == .shuttlecock ? .shuttlecock : .dormitory
    }

    var shuttleStop: String {
        self == .shuttlecock ? "shuttlecock_o" : "dormitory_o"
    }

    /// The 10-1 / 3102 stop the bus page already shows for this origin.
    var busStop: Int32 {
        switch self {
        case .shuttlecock: 216_000_379
        case .dormitory: 216_000_383
        case .kitech: 216_000_381
        }
    }

    /// Where the 10-1 / 3102 is boarded: the Convention Center stop for Shuttlecock.
    var busPlace: BusAlternativePlace {
        switch self {
        case .shuttlecock: .convention
        case .dormitory: .dormitory
        case .kitech: .kitech
        }
    }

    /// Walk to the 7070/9090 stop at Hanyang Univ. Entrance (216000070).
    var walkToEntranceMinutes: Int {
        switch self {
        case .shuttlecock: 12
        case .dormitory: 15
        case .kitech: 13
        }
    }

    /// 10-1 ride to Hanyang Univ. Entrance; the backend has no travel time to that stop, so this is an estimate.
    var busToEntranceMinutes: Int {
        switch self {
        case .shuttlecock: 4
        case .dormitory: 7
        case .kitech: 6
        }
    }

    /// The walk to Hanyang Univ. Entrance starts where the user is.
    var walkPlace: BusAlternativePlace {
        self == .kitech ? .kitech : place
    }

    init(group: BusLocationGroup?) {
        switch group {
        case .dormitory?: self = .dormitory
        case .kitech?: self = .kitech
        default: self = .shuttlecock
        }
    }
}

enum BusAlternativeScenario: Equatable {
    /// 2-1: Sangnoksu / Handae-ap → Shuttlecock / Convention Center.
    case sangnoksuToCampus
    /// 2-2: campus → Seocho / Gyodae / Gangnam.
    case campusToSeoul(CampusOrigin, BusSeoulTargetStop)
    /// 2-3: campus → Suwon Station.
    case campusToSuwon(CampusOrigin)
    /// 2-4: Seocho / Gyodae / Gangnam → campus.
    case seoulToCampus(BusSeoulTargetStop)
    /// 2-5: Suwon Station → campus.
    case suwonToCampus

    /// Seoul stops that lie on line 2, where the Sadang transfer applies.
    static let line2Stops: Set<BusSeoulTargetStop> = [.seocho, .gyodae, .gangnam]

    /// The card for the GPS group and tab the bus page shows; nil when no alternative applies.
    static func resolve(
        group: BusLocationGroup?, tab: BusRealtimeType, seoulTarget: BusSeoulTargetStop
    ) -> BusAlternativeScenario? {
        switch (group, tab) {
        case (.sangnoksuHandae?, .city):
            return .sangnoksuToCampus
        case (nil, .seoul), (.campus?, .seoul), (.dormitory?, .seoul), (.kitech?, .seoul):
            guard line2Stops.contains(seoulTarget) else { return nil }
            return .campusToSeoul(CampusOrigin(group: group), seoulTarget)
        case (nil, .suwon), (.campus?, .suwon), (.dormitory?, .suwon), (.kitech?, .suwon):
            return .campusToSuwon(CampusOrigin(group: group))
        case (.seocho?, .seoul):
            return .seoulToCampus(.seocho)
        case (.gyodae?, .seoul):
            return .seoulToCampus(.gyodae)
        case (.gangnam?, .seoul):
            return .seoulToCampus(.gangnam)
        case (.suwonStation?, .suwon):
            return .suwonToCampus
        default:
            return nil
        }
    }

    var destination: BusAlternativePlace {
        switch self {
        case .sangnoksuToCampus, .seoulToCampus, .suwonToCampus: .shuttlecock
        case let .campusToSeoul(_, target): .seoul(target)
        case .campusToSuwon: .suwonStation
        }
    }
}

// MARK: - Request

struct BusAlternativeRequest: Equatable {
    struct SubwayKey: Hashable {
        let station: String
        let direction: String
    }

    struct BusKey: Hashable {
        let route: Int32
        let stop: Int32
        let destinations: [Int32]
    }

    let shuttleStops: [String]
    let subwayKeys: [SubwayKey]
    let bus: [BusKey]
}

// MARK: - Snapshot (adapted from the API response)

struct BusAlternativeSnapshot: Equatable {
    struct ShuttleTrip: Equatable {
        /// Stop name → minutes from now at that stop.
        let stops: [String: Int]
    }

    struct SubwayDeparture: Equatable {
        let minutes: Int
        let terminalID: String?
        let isRealtime: Bool
    }

    struct BusDeparture: Equatable {
        let minutes: Int
        let isRealtime: Bool
        /// Destination stop → ride minutes.
        let travel: [Int32: Int]
    }

    /// Trips listed under each queried shuttle stop.
    var shuttle: [String: [ShuttleTrip]] = [:]
    /// "K449_up" → departures.
    var subway: [String: [SubwayDeparture]] = [:]
    /// Station ID → cumulative minutes along its line (the API's `minutes`).
    var stationMinutes: [String: Int] = [:]
    /// "route_stop" → departures.
    var bus: [String: [BusDeparture]] = [:]

    static func subwayKey(_ station: String, _ direction: String) -> String {
        "\(station)_\(direction)"
    }

    static func busKey(route: Int32, stop: Int32) -> String {
        "\(route)_\(stop)"
    }
}

// MARK: - Result

enum BusAlternativeMode: Hashable {
    case shuttle
    case bus(String)
    case line4
    case suinBundang
    case line2
    case walk
}

struct BusAlternativeLeg: Equatable {
    let mode: BusAlternativeMode
    let from: BusAlternativePlace
    let depart: Int
    let arrive: Int
    let isRealtime: Bool
    /// The leg's times are estimates (fixed ride or wait), not a timetable or live arrival.
    let isEstimated: Bool
}

struct BusAlternativeOption: Equatable {
    let legs: [BusAlternativeLeg]
    let destination: BusAlternativePlace

    var depart: Int {
        legs.first?.depart ?? 0
    }

    var arrive: Int {
        legs.last?.arrive ?? 0
    }

    var isEstimated: Bool {
        legs.contains(where: \.isEstimated)
    }
}

// MARK: - Planner

enum BusAlternativeRoute {
    static let route10dash1: Int32 = 216_000_068
    static let route3102: Int32 = 216_000_061
    static let route7070: Int32 = 216_000_104
    static let route9090: Int32 = 200_000_015

    static let sangnoksuStop: Int32 = 216_000_138
    static let conventionInbound: Int32 = 216_000_378
    static let entranceOutbound: Int32 = 216_000_070
    static let entranceInbound: Int32 = 216_000_141
    static let suwonStationOutbound: Int32 = 202_000_208
    static let suwonStationInbound: Int32 = 202_000_106

    static let handaeLine4 = "K449"
    static let sangnoksuLine4 = "K448"
    static let sadangLine4 = "K433"
    static let handaeSuin = "K251"
    static let suwonSuin = "K245"

    /// station.csv cumulative minutes, used when the response does not carry them.
    static let fallbackStationMinutes: [String: Int] = [
        handaeLine4: 18, sangnoksuLine4: 20, sadangLine4: 61, handaeSuin: 48, suwonSuin: 71
    ]

    /// Transfer walks, in minutes.
    static let shuttleSubwayTransfer = 3
    static let busSubwayTransfer = 4
    static let line4Line2Transfer = 4
    /// Walk from Hanyang Univ. Entrance (inbound) to Shuttlecock.
    static let entranceToCampusWalk = 12
    /// Crossing from the 7070/9090 drop-off to the 10-1 stop at Hanyang Univ. Entrance.
    static let entranceBusTransfer = 2
    /// 10-1 ride from Hanyang Univ. Entrance (216000070) to the Convention Center; the backend has no travel time for
    /// that stop yet, so this is an estimate from live positions.
    static let entranceToConventionBusMinutes = 5
    /// Average line 2 wait (it runs every few minutes); no data is available for it.
    static let line2Wait = 3

    static func line2RideMinutes(to stop: BusSeoulTargetStop) -> Int {
        switch stop {
        case .seocho: 4
        case .gyodae: 6
        default: 8
        }
    }

    static func request(for scenario: BusAlternativeScenario) -> BusAlternativeRequest {
        typealias SubwayKey = BusAlternativeRequest.SubwayKey
        typealias BusKey = BusAlternativeRequest.BusKey
        switch scenario {
        case .sangnoksuToCampus:
            return BusAlternativeRequest(
                shuttleStops: ["station"],
                subwayKeys: [],
                bus: [BusKey(route: route10dash1, stop: sangnoksuStop, destinations: [conventionInbound])]
            )
        case let .campusToSeoul(origin, target):
            return BusAlternativeRequest(
                shuttleStops: [origin.shuttleStop],
                subwayKeys: [SubwayKey(station: handaeLine4, direction: "up"), SubwayKey(station: sangnoksuLine4, direction: "up")],
                bus: [
                    BusKey(route: route10dash1, stop: origin.busStop, destinations: [sangnoksuStop]),
                    BusKey(route: route3102, stop: origin.busStop, destinations: [target.stopID])
                ]
            )
        case let .campusToSuwon(origin):
            return BusAlternativeRequest(
                shuttleStops: [origin.shuttleStop],
                subwayKeys: [SubwayKey(station: handaeSuin, direction: "up")],
                bus: [
                    BusKey(route: route10dash1, stop: origin.busStop, destinations: []),
                    BusKey(route: route7070, stop: entranceOutbound, destinations: [suwonStationOutbound]),
                    BusKey(route: route9090, stop: entranceOutbound, destinations: [suwonStationOutbound])
                ]
            )
        case let .seoulToCampus(stop):
            return BusAlternativeRequest(
                shuttleStops: ["station"],
                subwayKeys: [SubwayKey(station: sadangLine4, direction: "down")],
                bus: [
                    BusKey(route: route3102, stop: stop.stopID, destinations: [conventionInbound]),
                    BusKey(route: route10dash1, stop: sangnoksuStop, destinations: [conventionInbound])
                ]
            )
        case .suwonToCampus:
            return BusAlternativeRequest(
                shuttleStops: ["station"],
                subwayKeys: [SubwayKey(station: suwonSuin, direction: "down")],
                bus: [
                    BusKey(route: route7070, stop: suwonStationInbound, destinations: [entranceInbound]),
                    BusKey(route: route9090, stop: suwonStationInbound, destinations: [entranceInbound]),
                    BusKey(route: route10dash1, stop: entranceOutbound, destinations: [])
                ]
            )
        }
    }

    /// The options that can be made now, soonest arrival first.
    static func options(for scenario: BusAlternativeScenario, snapshot: BusAlternativeSnapshot) -> [BusAlternativeOption] {
        let planner = BusAlternativePlanner(snapshot: snapshot)
        let candidates: [BusAlternativeOption?] = switch scenario {
        case .sangnoksuToCampus: sangnoksuToCampus(planner)
        case let .campusToSeoul(origin, target): campusToSeoul(planner, origin: origin, target: target)
        case let .campusToSuwon(origin): campusToSuwon(planner, origin: origin)
        case let .seoulToCampus(stop): seoulToCampus(planner, stop: stop)
        case .suwonToCampus: suwonToCampus(planner)
        }
        return candidates.compactMap { $0 }.sorted { ($0.arrive, $0.depart) < ($1.arrive, $1.depart) }
    }

    private static let express: [(Int32, String)] = [(route7070, "7070"), (route9090, "9090")]

    private static func sangnoksuToCampus(_ planner: BusAlternativePlanner) -> [BusAlternativeOption?] {
        [
            planner.chain(to: .convention, [
                { _ in planner.bus([(route10dash1, "10-1")], at: sangnoksuStop, from: .sangnoksu, to: conventionInbound, earliest: 0) }
            ]),
            planner.chain(to: .shuttlecock, [
                { _ in planner.shuttle(query: "station", board: "station", alight: "shuttlecock_i", from: .handae, earliest: 0) }
            ])
        ]
    }

    private static func campusToSeoul(
        _ planner: BusAlternativePlanner,
        origin: CampusOrigin,
        target: BusSeoulTargetStop
    ) -> [BusAlternativeOption?] {
        [
            planner.chain(to: .seoul(target), [
                { _ in
                    planner.shuttle(
                        query: origin.shuttleStop, board: origin.shuttleStop, alight: "station", from: origin.place, earliest: 0
                    )
                },
                { planner.subway(.line4, handaeLine4, "up", to: sadangLine4, from: .handae, earliest: $0 + shuttleSubwayTransfer) },
                { planner.line2(from: .sadang, to: target, earliest: $0 + line4Line2Transfer) }
            ]),
            planner.chain(to: .seoul(target), [
                { _ in
                    planner.bus([(route10dash1, "10-1")], at: origin.busStop, from: origin.busPlace, to: sangnoksuStop, earliest: 0)
                },
                { planner.subway(.line4, sangnoksuLine4, "up", to: sadangLine4, from: .sangnoksu, earliest: $0 + busSubwayTransfer) },
                { planner.line2(from: .sadang, to: target, earliest: $0 + line4Line2Transfer) }
            ]),
            planner.chain(to: .seoul(target), [
                { _ in planner.bus([(route3102, "3102")], at: origin.busStop, from: origin.busPlace, to: target.stopID, earliest: 0) }
            ])
        ]
    }

    private static func campusToSuwon(_ planner: BusAlternativePlanner, origin: CampusOrigin) -> [BusAlternativeOption?] {
        [
            planner.chain(to: .suwonStation, [
                { _ in
                    planner.shuttle(
                        query: origin.shuttleStop, board: origin.shuttleStop, alight: "station", from: origin.place, earliest: 0
                    )
                },
                { planner.subway(.suinBundang, handaeSuin, "up", to: suwonSuin, from: .handae, earliest: $0 + shuttleSubwayTransfer) }
            ]),
            planner.chain(to: .suwonStation, [
                { _ in planner.walk(from: origin.walkPlace, minutes: origin.walkToEntranceMinutes, earliest: 0) },
                { planner.bus(express, at: entranceOutbound, from: .hanyangEntrance, to: suwonStationOutbound, earliest: $0) }
            ]),
            planner.chain(to: .suwonStation, [
                { _ in
                    planner.bus(
                        [(route10dash1, "10-1")], at: origin.busStop, from: origin.busPlace, to: nil,
                        estimatedRide: origin.busToEntranceMinutes, earliest: 0
                    )
                },
                { planner.bus(express, at: entranceOutbound, from: .hanyangEntrance, to: suwonStationOutbound, earliest: $0) }
            ])
        ]
    }

    private static func seoulToCampus(_ planner: BusAlternativePlanner, stop: BusSeoulTargetStop) -> [BusAlternativeOption?] {
        [
            planner.chain(to: .shuttlecock, [
                { _ in planner.line2(from: .seoul(stop), to: stop, earliest: 0) },
                { planner.subway(.line4, sadangLine4, "down", to: handaeLine4, from: .sadang, earliest: $0 + line4Line2Transfer) },
                {
                    planner.shuttle(
                        query: "station", board: "station", alight: "shuttlecock_i", from: .handae,
                        earliest: $0 + shuttleSubwayTransfer
                    )
                }
            ]),
            planner.chain(to: .convention, [
                { _ in planner.line2(from: .seoul(stop), to: stop, earliest: 0) },
                { planner.subway(.line4, sadangLine4, "down", to: sangnoksuLine4, from: .sadang, earliest: $0 + line4Line2Transfer) },
                {
                    planner.bus(
                        [(route10dash1, "10-1")], at: sangnoksuStop, from: .sangnoksu, to: conventionInbound,
                        earliest: $0 + busSubwayTransfer
                    )
                }
            ]),
            planner.chain(to: .convention, [
                { _ in planner.bus([(route3102, "3102")], at: stop.stopID, from: .seoul(stop), to: conventionInbound, earliest: 0) }
            ])
        ]
    }

    private static func suwonToCampus(_ planner: BusAlternativePlanner) -> [BusAlternativeOption?] {
        [
            planner.chain(to: .shuttlecock, [
                { _ in planner.subway(.suinBundang, suwonSuin, "down", to: handaeSuin, from: .suwonStation, earliest: 0) },
                {
                    planner.shuttle(
                        query: "station", board: "station", alight: "shuttlecock_i", from: .handae,
                        earliest: $0 + shuttleSubwayTransfer
                    )
                }
            ]),
            planner.chain(to: .shuttlecock, [
                { _ in planner.bus(express, at: suwonStationInbound, from: .suwonStation, to: entranceInbound, earliest: 0) },
                { planner.walk(from: .hanyangEntrance, minutes: entranceToCampusWalk, earliest: $0) }
            ]),
            planner.chain(to: .convention, [
                { _ in planner.bus(express, at: suwonStationInbound, from: .suwonStation, to: entranceInbound, earliest: 0) },
                {
                    planner.bus(
                        [(route10dash1, "10-1")], at: entranceOutbound, from: .hanyangEntrance, to: nil,
                        estimatedRide: entranceToConventionBusMinutes, earliest: $0 + entranceBusTransfer
                    )
                }
            ])
        ]
    }

    /// Whether a train ending at `terminalID` passes `target` (station numbers grow towards Oido / Incheon).
    static func reaches(terminalID: String?, target: String, direction: String) -> Bool {
        guard let terminal = terminalID.flatMap(stationNumber), let goal = stationNumber(target) else { return true }
        return direction == "up" ? terminal <= goal : terminal >= goal
    }

    private static func stationNumber(_ id: String) -> Int? {
        guard id.count == 4, id.hasPrefix("K") else { return nil }
        return Int(id.dropFirst())
    }
}
