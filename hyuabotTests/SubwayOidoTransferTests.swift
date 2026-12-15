//
//  SubwayOidoTransferTests.swift
//  hyuabotTests
//
//  Android `SubwayLogicTest`의 환승 케이스와 같은 입력 · 기대값을 쓴다.
//

@testable import hyuabot
import XCTest

final class SubwayOidoTransferTests: XCTestCase {
    private struct FakeEntry {
        let minutes: Int
        let terminal: String
        var realtime = true
        var origin: String?
        var train: String?
    }

    private let fields = SubwayOidoTransfer.Fields<FakeEntry>(
        minutes: { $0.minutes },
        terminalID: { $0.terminal },
        originID: { $0.origin },
        isRealtime: { $0.realtime },
        trainNumber: { $0.train }
    )

    // MARK: - 인천 → 한대앞

    func testHanyangUsesLiveDirectTrainsAndFirstLine4DepartureAtOido() {
        let oido = [
            FakeEntry(minutes: 10, terminal: "K251"),
            FakeEntry(minutes: 6, terminal: "K258"),
            FakeEntry(minutes: 7, terminal: "K255"),
            FakeEntry(minutes: 5, terminal: "K258", realtime: false)
        ]
        let line4 = [4, 7, 8].map { FakeEntry(minutes: $0, terminal: "K409") }

        let routes = toHanyang(oido, line4)

        XCTAssertEqual(routes.map { $0.take.minutes }, [6, 10])
        XCTAssertEqual(routes[0].transfer?.minutes, 7)
        XCTAssertEqual(routes[0].waitMinutes, 1)
        XCTAssertNil(routes[1].transfer)
    }

    func testHanyangAllowsSameMinuteTransfer() {
        let routes = toHanyang([FakeEntry(minutes: 6, terminal: "K258")], [FakeEntry(minutes: 6, terminal: "K409")])
        XCTAssertEqual(routes.map(\.waitMinutes), [0])
    }

    func testHanyangDropsOidoTrainWithoutLine4Departure() {
        XCTAssertTrue(toHanyang([FakeEntry(minutes: 6, terminal: "K258")], [FakeEntry(minutes: 5, terminal: "K409")]).isEmpty)
    }

    func testHanyangDropsTransferThatScheduledDirectBeats() {
        let oido = [FakeEntry(minutes: 3, terminal: "K258"), FakeEntry(minutes: 10, terminal: "K209", realtime: false)]
        XCTAssertTrue(toHanyang(oido, [FakeEntry(minutes: 12, terminal: "K409")]).isEmpty)
    }

    func testHanyangDoesNotCountTrainsStartingAtOidoAsDirect() {
        let oido = [
            FakeEntry(minutes: 3, terminal: "K258"),
            FakeEntry(minutes: 5, terminal: "K209", realtime: false, origin: "K258")
        ]
        let routes = toHanyang(oido, [FakeEntry(minutes: 8, terminal: "K409")])
        XCTAssertEqual(routes.map { $0.take.minutes }, [3])
        XCTAssertEqual(routes.first?.transfer?.minutes, 8)
    }

    func testHanyangKeepsOnlyLatestTakeForOneLine4Departure() {
        let oido = [FakeEntry(minutes: 2, terminal: "K258"), FakeEntry(minutes: 5, terminal: "K258")]
        let routes = toHanyang(oido, [FakeEntry(minutes: 9, terminal: "K409")])
        XCTAssertEqual(routes.map { $0.take.minutes }, [5])
        XCTAssertEqual(routes.first?.waitMinutes, 4)
    }

    func testHanyangDropsTransferWhenDirectIsAtOidoInSameMinute() {
        let oido = [FakeEntry(minutes: 6, terminal: "K258"), FakeEntry(minutes: 6, terminal: "K209")]
        let routes = toHanyang(oido, [FakeEntry(minutes: 9, terminal: "K409")])
        XCTAssertEqual(routes.map { $0.take.minutes }, [6])
        XCTAssertNil(routes.first?.transfer)
    }

    func testHanyangKeepsFirstOfSameMinuteTakesForOneDeparture() {
        let oido = [FakeEntry(minutes: 5, terminal: "K258", train: "A"), FakeEntry(minutes: 5, terminal: "K258", train: "B")]
        let routes = toHanyang(oido, [FakeEntry(minutes: 9, terminal: "K409")])
        XCTAssertEqual(routes.map { $0.take.train }, ["A"])
    }

    // MARK: - 한대앞 → 인천

    func testIncheonPairsOidoDepartureAfterRideAndWaitsFromOidoArrival() {
        let routes = toIncheon(
            line4: [FakeEntry(minutes: 1, terminal: "K456"), FakeEntry(minutes: 13, terminal: "K456")],
            suin: [FakeEntry(minutes: 9, terminal: "K272")],
            oido: [
                FakeEntry(minutes: 25, terminal: "K272", origin: "K258"),
                FakeEntry(minutes: 40, terminal: "K272", origin: "K258")
            ]
        )
        XCTAssertEqual(routes.map { $0.take.minutes }, [1, 9, 13])
        XCTAssertEqual(routes[0].waitMinutes, 5)
        XCTAssertNil(routes[1].transfer)
        XCTAssertEqual(routes[2].waitMinutes, 8)
    }

    func testIncheonDropsTransferThatLeavesOidoAfterNextDirect() {
        let routes = toIncheon(
            line4: [FakeEntry(minutes: 1, terminal: "K456")],
            suin: [FakeEntry(minutes: 9, terminal: "K272")],
            oido: [FakeEntry(minutes: 28, terminal: "K272", origin: "K258")]
        )
        XCTAssertEqual(routes.map { $0.take.minutes }, [9])
    }

    func testIncheonComparesWithScheduledDirectsButListsOnlyLiveOnes() {
        let routes = toIncheon(
            line4: [FakeEntry(minutes: 1, terminal: "K456")],
            suin: [FakeEntry(minutes: 9, terminal: "K272", realtime: false)],
            oido: [FakeEntry(minutes: 30, terminal: "K272", origin: "K258")]
        )
        XCTAssertTrue(routes.isEmpty)
    }

    func testIncheonUsesLiveOidoTrainWithoutOrigin() {
        let routes = toIncheon(
            line4: [FakeEntry(minutes: 1, terminal: "K456")],
            suin: [],
            oido: [FakeEntry(minutes: 21, terminal: "K258"), FakeEntry(minutes: 22, terminal: "K272")]
        )
        XCTAssertEqual(routes.map { $0.transfer?.minutes }, [22])
        XCTAssertEqual(routes.first?.waitMinutes, 2)
    }

    func testIncheonSkipsDirectTrainItselfAsSecondLeg() {
        let routes = toIncheon(
            line4: [FakeEntry(minutes: 1, terminal: "K456")],
            suin: [FakeEntry(minutes: 3, terminal: "K272", train: "6001")],
            oido: [
                FakeEntry(minutes: 21, terminal: "K272", train: "6001"),
                FakeEntry(minutes: 24, terminal: "K272", origin: "K258")
            ]
        )
        XCTAssertEqual(routes.map { $0.take.minutes }, [3])
    }

    func testIncheonNeverPairsScheduledThroughTrainAsSecondLeg() {
        let routes = toIncheon(
            line4: [FakeEntry(minutes: 1, terminal: "K456")],
            suin: [FakeEntry(minutes: 3, terminal: "K272")],
            oido: [FakeEntry(minutes: 20, terminal: "K272", realtime: false, origin: "K210")]
        )
        XCTAssertEqual(routes.map { $0.take.minutes }, [3])
    }

    func testIncheonKeepsOnlyLatestLine4TrainForOneOidoDeparture() {
        let routes = toIncheon(
            line4: [FakeEntry(minutes: 1, terminal: "K456"), FakeEntry(minutes: 5, terminal: "K456")],
            suin: [],
            oido: [FakeEntry(minutes: 30, terminal: "K272", origin: "K258")]
        )
        XCTAssertEqual(routes.map { $0.take.minutes }, [5])
        XCTAssertEqual(routes.first?.waitMinutes, 6)
    }

    func testRoutesAreCappedAtFour() {
        let oido = (1...6).map { FakeEntry(minutes: $0, terminal: "K251") }
        XCTAssertEqual(toHanyang(oido, []).count, 4)
        let suin = (1...6).map { FakeEntry(minutes: $0, terminal: "K272") }
        XCTAssertEqual(toIncheon(line4: [], suin: suin, oido: []).count, 4)
    }

    func testEmptyInputsProduceNoRoutes() {
        XCTAssertTrue(toHanyang([], []).isEmpty)
        XCTAssertTrue(toIncheon(line4: [], suin: [], oido: []).isEmpty)
    }

    private func toHanyang(_ oido: [FakeEntry], _ line4: [FakeEntry]) -> [SubwayOidoTransfer.Route<FakeEntry>] {
        SubwayOidoTransfer.toHanyang(oidoSuinUp: oido, oidoLine4Up: line4, fields: fields)
    }

    private func toIncheon(
        line4: [FakeEntry],
        suin: [FakeEntry],
        oido: [FakeEntry]
    ) -> [SubwayOidoTransfer.Route<FakeEntry>] {
        SubwayOidoTransfer.toIncheon(campusLine4Down: line4, campusSuinDown: suin, oidoSuinDown: oido, fields: fields)
    }
}
