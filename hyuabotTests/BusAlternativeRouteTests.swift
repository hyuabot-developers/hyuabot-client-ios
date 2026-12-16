//
//  BusAlternativeRouteTests.swift
//  hyuabot
//

@testable import hyuabot
import XCTest

final class BusAlternativeRouteTests: XCTestCase {
    private typealias Snapshot = BusAlternativeSnapshot

    // MARK: Scenario

    func testScenarioFollowsGroupAndTab() {
        XCTAssertEqual(resolve(.sangnoksuHandae, .city), .sangnoksuToCampus)
        XCTAssertEqual(resolve(.campus, .seoul), .campusToSeoul(.shuttlecock, .gangnam))
        XCTAssertEqual(resolve(nil, .seoul), .campusToSeoul(.shuttlecock, .gangnam))
        XCTAssertEqual(resolve(.dormitory, .seoul), .campusToSeoul(.dormitory, .gangnam))
        XCTAssertEqual(resolve(.dormitory, .suwon), .campusToSuwon(.dormitory))
        XCTAssertEqual(resolve(.kitech, .seoul), .campusToSeoul(.kitech, .gangnam))
        XCTAssertEqual(resolve(.kitech, .suwon), .campusToSuwon(.kitech))
        XCTAssertEqual(resolve(.gyodae, .seoul), .seoulToCampus(.gyodae))
        XCTAssertEqual(resolve(.suwonStation, .suwon), .suwonToCampus)
    }

    func testNoScenarioOffRoute() {
        XCTAssertNil(resolve(.sangnoksuHandae, .seoul))
        XCTAssertNil(resolve(.campus, .city))
        XCTAssertNil(resolve(.yangjae, .seoul))
        XCTAssertNil(resolve(.suwonStation, .city))
        // Yangjae is not on line 2, so the Sadang transfer does not apply.
        XCTAssertNil(BusAlternativeScenario.resolve(group: .campus, tab: .seoul, seoulTarget: .yangjae))
    }

    // MARK: Terminals

    func testTerminalReach() {
        XCTAssertTrue(BusAlternativeRoute.reaches(terminalID: "K409", target: "K433", direction: "up"))
        XCTAssertFalse(BusAlternativeRoute.reaches(terminalID: "K443", target: "K433", direction: "up"))
        XCTAssertTrue(BusAlternativeRoute.reaches(terminalID: "K456", target: "K449", direction: "down"))
        XCTAssertFalse(BusAlternativeRoute.reaches(terminalID: "K443", target: "K449", direction: "down"))
        XCTAssertFalse(BusAlternativeRoute.reaches(terminalID: "K246", target: "K251", direction: "down"))
        XCTAssertTrue(BusAlternativeRoute.reaches(terminalID: nil, target: "K251", direction: "down"))
    }

    // MARK: Chaining

    func testCampusToSeoulChainsShuttleLine4AndLine2() {
        var snapshot = Snapshot()
        snapshot.shuttle["shuttlecock_o"] = [
            Snapshot.ShuttleTrip(stops: ["shuttlecock_o": 2, "terminal": 12]),
            Snapshot.ShuttleTrip(stops: ["shuttlecock_o": 5, "station": 15, "shuttlecock_i": 25])
        ]
        // 16 is too soon after the shuttle (15 + 3), 20 ends at Geumjeong, 22 is the first that works.
        snapshot.subway["K449_up"] = [
            Snapshot.SubwayDeparture(minutes: 16, terminalID: "K409", isRealtime: true),
            Snapshot.SubwayDeparture(minutes: 20, terminalID: "K443", isRealtime: true),
            Snapshot.SubwayDeparture(minutes: 22, terminalID: "K409", isRealtime: true)
        ]
        snapshot.stationMinutes = ["K449": 18, "K433": 61]
        let options = BusAlternativeRoute.options(for: .campusToSeoul(.shuttlecock, .gangnam), snapshot: snapshot)
        XCTAssertEqual(options.count, 1)
        let legs = options[0].legs
        XCTAssertEqual(legs.map(\.mode), [.shuttle, .line4, .line2])
        XCTAssertEqual(legs[0].depart, 5)
        XCTAssertEqual(legs[1].depart, 22)
        XCTAssertEqual(legs[1].arrive, 22 + 43)
        // Transfer 4 + wait 3, then 8 minutes to Gangnam.
        XCTAssertEqual(legs[2].depart, 65 + 4 + 3)
        XCTAssertEqual(options[0].arrive, 80)
        XCTAssertTrue(options[0].isEstimated)
        XCTAssertEqual(options[0].destination, .seoul(.gangnam))
    }

    func testOptionsSortedByArrivalAndDirectBusIncluded() {
        var snapshot = Snapshot()
        snapshot.bus["216000061_216000379"] = [
            Snapshot.BusDeparture(minutes: 10, isRealtime: true, travel: [121_000_974: 70])
        ]
        snapshot.bus["216000068_216000379"] = [
            Snapshot.BusDeparture(minutes: 3, isRealtime: true, travel: [216_000_138: 12])
        ]
        snapshot.subway["K448_up"] = [Snapshot.SubwayDeparture(minutes: 20, terminalID: "K409", isRealtime: false)]
        let options = BusAlternativeRoute.options(for: .campusToSeoul(.shuttlecock, .gangnam), snapshot: snapshot)
        XCTAssertEqual(options.map { $0.legs.map(\.mode) }, [[.bus("10-1"), .line4, .line2], [.bus("3102")]])
        // 10-1 at 3 → Sangnoksu 15; line 4 at 20 → Sadang 61; line 2 61+4+3 → 76.
        XCTAssertEqual(options[0].arrive, 76)
        XCTAssertEqual(options[1].arrive, 80)
    }

    func testOptionsSortedPutsDirectBusFirstWhenFaster() {
        var snapshot = Snapshot()
        snapshot.bus["216000061_216000379"] = [Snapshot.BusDeparture(minutes: 2, isRealtime: true, travel: [121_000_974: 55])]
        snapshot.bus["216000068_216000379"] = [Snapshot.BusDeparture(minutes: 3, isRealtime: true, travel: [216_000_138: 12])]
        snapshot.subway["K448_up"] = [Snapshot.SubwayDeparture(minutes: 20, terminalID: "K409", isRealtime: false)]
        let options = BusAlternativeRoute.options(for: .campusToSeoul(.shuttlecock, .gangnam), snapshot: snapshot)
        XCTAssertEqual(options.first?.legs.map(\.mode), [.bus("3102")])
        XCTAssertEqual(options.first?.arrive, 57)
    }

    func testExpressBusPicksSoonestArrivalAcrossRoutes() {
        var snapshot = Snapshot()
        snapshot.bus["216000104_202000106"] = [Snapshot.BusDeparture(minutes: 8, isRealtime: true, travel: [216_000_141: 26])]
        snapshot.bus["200000015_202000106"] = [Snapshot.BusDeparture(minutes: 5, isRealtime: true, travel: [216_000_141: 30])]
        let options = BusAlternativeRoute.options(for: .suwonToCampus, snapshot: snapshot)
        XCTAssertEqual(options.count, 1)
        XCTAssertEqual(options[0].legs.map(\.mode), [.bus("7070"), .walk])
        XCTAssertEqual(options[0].arrive, 8 + 26 + 12)
    }

    func testSuwonToCampusTransfersTo10dash1AtEntrance() {
        var snapshot = Snapshot()
        snapshot.bus["216000104_202000106"] = [Snapshot.BusDeparture(minutes: 8, isRealtime: true, travel: [216_000_141: 26])]
        // 34 + 2 to cross: the bus at 30 is missed, the one at 40 is taken.
        snapshot.bus["216000068_216000070"] = [
            Snapshot.BusDeparture(minutes: 30, isRealtime: true, travel: [:]),
            Snapshot.BusDeparture(minutes: 40, isRealtime: false, travel: [:])
        ]
        let options = BusAlternativeRoute.options(for: .suwonToCampus, snapshot: snapshot)
        // 10-1 arrives at 45, a minute before walking (8 + 26 + 12).
        XCTAssertEqual(options.map { $0.legs.map(\.mode) }, [[.bus("7070"), .bus("10-1")], [.bus("7070"), .walk]])
        XCTAssertEqual(options[0].destination, .convention)
        XCTAssertEqual(options[0].legs[1].from, .hanyangEntrance)
        XCTAssertEqual(options[0].arrive, 40 + 5)
    }

    func testCampusToSuwonEstimates10dash1RideToEntrance() {
        var snapshot = Snapshot()
        snapshot.bus["216000068_216000383"] = [Snapshot.BusDeparture(minutes: 4, isRealtime: true, travel: [:])]
        snapshot.bus["216000104_216000070"] = [
            Snapshot.BusDeparture(minutes: 10, isRealtime: true, travel: [202_000_208: 32]),
            Snapshot.BusDeparture(minutes: 30, isRealtime: true, travel: [202_000_208: 32])
        ]
        let options = BusAlternativeRoute.options(for: .campusToSuwon(.dormitory), snapshot: snapshot)
        // Walking (15) misses the bus at 10; 10-1 (4 + 7 = 11) misses it too, so both take the one at 30.
        XCTAssertEqual(options.count, 2)
        XCTAssertTrue(options.allSatisfy { $0.arrive == 62 })
        XCTAssertEqual(Set(options.map { $0.legs[0].mode }), [.walk, .bus("10-1")])
    }

    func testKitechBoardsBusAtItsOwnStopAndShuttleAtDormitory() {
        let request = BusAlternativeRoute.request(for: .campusToSuwon(.kitech))
        XCTAssertEqual(request.shuttleStops, ["dormitory_o"])
        XCTAssertTrue(request.bus.contains { $0.stop == 216_000_381 })
        XCTAssertFalse(request.bus.contains { $0.stop == 216_000_383 })
    }

    func testShuttlePicksEarliestArrivalNotEarliestDeparture() {
        var snapshot = Snapshot()
        snapshot.shuttle["station"] = [
            Snapshot.ShuttleTrip(stops: ["station": 3, "shuttlecock_i": 25]),
            Snapshot.ShuttleTrip(stops: ["station": 5, "shuttlecock_i": 15])
        ]
        let shuttle = BusAlternativeRoute.options(for: .sangnoksuToCampus, snapshot: snapshot).first { $0.destination == .shuttlecock }
        XCTAssertEqual(shuttle?.depart, 5)
        XCTAssertEqual(shuttle?.arrive, 15)
    }

    func testMissingLegDropsOption() {
        var snapshot = Snapshot()
        snapshot.subway["K245_down"] = [Snapshot.SubwayDeparture(minutes: 5, terminalID: "K272", isRealtime: false)]
        // No shuttle after the train reaches Handae-ap (5 + 23 + 3 = 31).
        snapshot.shuttle["station"] = [Snapshot.ShuttleTrip(stops: ["station": 20, "shuttlecock_i": 30])]
        XCTAssertTrue(BusAlternativeRoute.options(for: .suwonToCampus, snapshot: snapshot).isEmpty)
        snapshot.shuttle["station"]?.append(Snapshot.ShuttleTrip(stops: ["station": 35, "shuttlecock_i": 45]))
        XCTAssertEqual(BusAlternativeRoute.options(for: .suwonToCampus, snapshot: snapshot).first?.arrive, 45)
    }

    // MARK: Clock

    func testMinutesFromNow() {
        XCTAssertEqual(BusAlternativeRouteLoader.minutesFromNow(clock: "10:15:00", nowMinute: 600), 15)
        XCTAssertNil(BusAlternativeRouteLoader.minutesFromNow(clock: "09:59:00", nowMinute: 600))
        // Past midnight rolls to the next day.
        XCTAssertEqual(BusAlternativeRouteLoader.minutesFromNow(clock: "00:10:00", nowMinute: 23 * 60 + 50), 20)
        // Just after midnight: service hours past 24 are tonight, a clock from before midnight has passed.
        XCTAssertEqual(BusAlternativeRouteLoader.minutesFromNow(clock: "24:10:00", nowMinute: 5), 5)
        XCTAssertNil(BusAlternativeRouteLoader.minutesFromNow(clock: "23:58:00", nowMinute: 5))
        // A departure from the start of the route still counts while it has yet to reach this stop.
        XCTAssertEqual(BusAlternativeRouteLoader.minutesFromNow(clock: "09:55:00", nowMinute: 600, offset: 15), 10)
    }

    private func resolve(_ group: BusLocationGroup?, _ tab: BusRealtimeType) -> BusAlternativeScenario? {
        BusAlternativeScenario.resolve(group: group, tab: tab, seoulTarget: .gangnam)
    }
}
