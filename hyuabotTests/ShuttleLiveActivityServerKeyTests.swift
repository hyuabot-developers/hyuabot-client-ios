//
//  ShuttleLiveActivityServerKeyTests.swift
//  hyuabot
//

@testable import hyuabot
import XCTest

@available(iOS 16.1, *)
final class ShuttleLiveActivityServerKeyTests: XCTestCase {
    private let localKey = "shuttle_dormitory_o_DH_0910"

    func testServerKeyIsStableForTheSameInstall() {
        let first = ShuttleLiveActivityRemotePushService.serverKey(for: localKey, secret: "install-a")
        let second = ShuttleLiveActivityRemotePushService.serverKey(for: localKey, secret: "install-a")
        XCTAssertEqual(first, second)
    }

    func testServerKeyDiffersBetweenInstallsTrackingTheSameDeparture() {
        let deviceA = ShuttleLiveActivityRemotePushService.serverKey(for: localKey, secret: "install-a")
        let deviceB = ShuttleLiveActivityRemotePushService.serverKey(for: localKey, secret: "install-b")
        XCTAssertNotEqual(deviceA, deviceB)
    }

    func testServerKeyDiffersBetweenDepartures() {
        let first = ShuttleLiveActivityRemotePushService.serverKey(for: localKey, secret: "install-a")
        let second = ShuttleLiveActivityRemotePushService.serverKey(for: "shuttle_dormitory_o_DH_0920", secret: "install-a")
        XCTAssertNotEqual(first, second)
    }

    func testServerKeyIsUrlPathSafeAndWithinServerLimit() {
        let key = ShuttleLiveActivityRemotePushService.serverKey(for: localKey, secret: "install-a")
        XCTAssertEqual(key.count, 64)
        XCTAssertTrue(key.allSatisfy(\.isHexDigit))
    }
}
