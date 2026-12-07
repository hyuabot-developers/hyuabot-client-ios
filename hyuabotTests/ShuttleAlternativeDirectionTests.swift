//
//  ShuttleAlternativeDirectionTests.swift
//  hyuabotTests
//

import XCTest
@testable import hyuabot

@MainActor
final class ShuttleAlternativeDirectionTests: XCTestCase {
    func testWrapsBareDestinationOnce() {
        let format = String(localized: "shuttle.bus.alternative.direction.%@")
        let wrapped = ShuttleRealtimeFooterView.directionText(for: "상록수역")
        XCTAssertEqual(wrapped, String(format: format, "상록수역"))
    }

    func testAlreadyWrappedDirectionIsNotWrappedAgain() {
        let once = ShuttleRealtimeFooterView.directionText(for: "상록수역")
        XCTAssertEqual(ShuttleRealtimeFooterView.directionText(for: once), once)
        XCTAssertEqual(ShuttleRealtimeFooterView.directionText(for: "상록수역 방면"), "상록수역 방면")
    }

    func testDestinationStartingWithPrefixLettersIsStillWrapped() {
        let format = String(localized: "shuttle.bus.alternative.direction.%@")
        XCTAssertEqual(ShuttleRealtimeFooterView.directionText(for: "Town Hall"), String(format: format, "Town Hall"))
        XCTAssertEqual(ShuttleRealtimeFooterView.directionText(for: "Tokyo"), String(format: format, "Tokyo"))
    }
}
