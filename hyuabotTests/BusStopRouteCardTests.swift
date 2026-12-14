//
//  BusStopRouteCardTests.swift
//  hyuabotTests
//
import UIKit
import XCTest
@testable import hyuabot

final class BusStopRouteCardTests: XCTestCase {
    /// Stop sheet route card: the route type sits after the badge and the operator row shows a callable number.
    @MainActor
    func testStopRouteCardShowsRouteTypeAndOperatorPhone() throws {
        let card = BusStopRouteCardView()
        card.configure(
            route: "3102", routeType: String(localized: "bus.c.route_type_express_seat"),
            routeOperator: BusStopRouteOperator(name: "경원여객", telephone: "031-492-2260"),
            directions: [BusStopRouteDirection(terminal: "강남역", first: "05:00", last: "23:00")]
        )
        card.frame = CGRect(x: 0, y: 0, width: 320, height: 200)
        card.layoutIfNeeded()
        let labels = allLabels(in: card)
        let type = try XCTUnwrap(labels.first { $0.accessibilityIdentifier == "bus.stop.route_type" })
        XCTAssertEqual(type.text, String(localized: "bus.c.route_type_express_seat"))
        XCTAssertFalse(type.isHidden)
        let badge = try XCTUnwrap(descendants(of: card).compactMap { $0 as? BusRouteBadgeView }.first)
        XCTAssertGreaterThan(type.convert(type.bounds, to: card).minX, badge.convert(badge.bounds, to: card).maxX)
        let name = try XCTUnwrap(labels.first { $0.accessibilityIdentifier == "bus.stop.route_operator" })
        XCTAssertEqual(name.text, "경원여객")
        let phone = try XCTUnwrap(descendants(of: card).compactMap { $0 as? UIButton }.first {
            $0.accessibilityIdentifier == "bus.stop.route_operator_call"
        })
        XCTAssertEqual(phone.configuration?.attributedTitle.map { String($0.characters) }, "031-492-2260")
        XCTAssertEqual(
            phone.accessibilityLabel, String(format: String(localized: "bus.c.operator_call_a11y"), "경원여객")
        )
        XCTAssertEqual(phone.accessibilityValue, "031-492-2260")
        XCTAssertTrue(phone.accessibilityTraits.contains(.button))
        XCTAssertEqual(card.accessibilityElements?.count, 3)
        XCTAssertEqual(phone.convert(phone.bounds, to: card).maxX, 304, accuracy: 0.5)
    }

    @MainActor
    func testStopRouteCardHidesPhoneWhenTelephoneIsBlank() throws {
        let card = BusStopRouteCardView()
        card.configure(
            route: "62", routeType: nil,
            routeOperator: BusDisplayLogic.routeOperator(name: "성우운수", telephone: "  "),
            directions: []
        )
        card.frame = CGRect(x: 0, y: 0, width: 320, height: 200)
        card.layoutIfNeeded()
        XCTAssertTrue(allLabels(in: card).contains { $0.text == "성우운수" })
        XCTAssertFalse(descendants(of: card).contains { $0.accessibilityIdentifier == "bus.stop.route_operator_call" })
        let type = try XCTUnwrap(allLabels(in: card).first { $0.accessibilityIdentifier == "bus.stop.route_type" })
        XCTAssertTrue(type.isHidden)
    }

    /// Reconfiguring a card drops the previous operator row and its phone button.
    @MainActor
    func testStopRouteCardReconfigureClearsPreviousOperator() {
        let card = BusStopRouteCardView()
        card.configure(
            route: "3102", routeType: nil,
            routeOperator: BusStopRouteOperator(name: "경원여객", telephone: "031-492-2260"), directions: []
        )
        card.configure(route: "62", routeType: nil, routeOperator: nil, directions: [])
        card.frame = CGRect(x: 0, y: 0, width: 320, height: 200)
        card.layoutIfNeeded()
        XCTAssertFalse(allLabels(in: card).contains { $0.text == "경원여객" })
        XCTAssertFalse(descendants(of: card).contains { $0.accessibilityIdentifier == "bus.stop.route_operator_call" })
        XCTAssertEqual(card.accessibilityElements?.count, 1)
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }

    private func allLabels(in view: UIView) -> [UILabel] {
        (view as? UILabel).map { [$0] } ?? view.subviews.flatMap { allLabels(in: $0) }
    }
}
