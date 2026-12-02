//
//  ShuttleRealtimeSectionRefTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

final class ShuttleRealtimeSectionRefTests: XCTestCase {
    func testStopTabsListEveryDirectionCardInOrder() {
        XCTAssertEqual(
            ShuttleRealtimeSectionRef.sections(of: .dormiotryOut).map(\.destinationKey),
            ["STATION", "TERMINAL", "JUNGANG"]
        )
        XCTAssertEqual(ShuttleRealtimeSectionRef.sections(of: .station).map(\.destinationKey), ["CAMPUS", "TERMINAL", "JUNGANG"])
        for stop in [ShuttleStopEnum.terminal, .jungangStation, .shuttlecockIn] {
            XCTAssertEqual(ShuttleRealtimeSectionRef.sections(of: stop).map(\.destinationKey), ["CAMPUS"])
        }
    }

    func testCardRulesFollowTheStopAndDirection() {
        let stationCampus = ShuttleRealtimeSectionRef(stop: .station, section: 0)
        XCTAssertEqual(stationCampus.rowLimit, 3)
        XCTAssertNil(stationCampus.transferDestination)
        XCTAssertEqual(stationCampus.busAlternativeKey, "station_dormitory")
        XCTAssertEqual(String(localized: stationCampus.titleKey), String(localized: "shuttle.desination.dormitory"))

        let terminalCampus = ShuttleRealtimeSectionRef(stop: .terminal, section: 0)
        XCTAssertEqual(terminalCampus.rowLimit, 7)
        XCTAssertEqual(terminalCampus.skeletonRowCount, 4)

        let shuttlecockJungang = ShuttleRealtimeSectionRef(stop: .shuttlecockOut, section: 2)
        XCTAssertEqual(shuttlecockJungang.rowLimit, 3)
        XCTAssertEqual(shuttlecockJungang.transferDestination, .jungangStation)
        XCTAssertEqual(shuttlecockJungang.busAlternativeKey, "shuttlecock_jungang")
        XCTAssertEqual(shuttlecockJungang.skeletonRowCount, 2)
        XCTAssertEqual(String(localized: shuttlecockJungang.titleKey), String(localized: "shuttle.desination.jungang_station"))
    }

    func testDeepLinkDestinationAliases() {
        XCTAssertEqual(ShuttleRealtimeSectionRef.destinationKey(deepLink: "Subway"), "STATION")
        XCTAssertEqual(ShuttleRealtimeSectionRef.destinationKey(deepLink: "jungang-station"), "JUNGANG")
        XCTAssertEqual(ShuttleRealtimeSectionRef.destinationKey(deepLink: "dormitory_i"), "CAMPUS")
        XCTAssertNil(ShuttleRealtimeSectionRef.destinationKey(deepLink: "nowhere"))
    }
}
