//
//  ShuttleHeroTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class ShuttleHeroTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let direct = ShuttleDisplayLogic.RouteChip(.direct, .direct)

    func testDirectionCellsSkipEndedDirectionsAndStopAtThree() {
        let cells = (0 ..< 5).map { index in
            ShuttleHeroCell(direction: "D\(index)", chip: direct, departure: now.addingTimeInterval(Double(index) * 60))
        }
        let picked = ShuttleHeroLogic.directionCells([nil, cells[0], nil, cells[1], cells[2], cells[3]])
        XCTAssertEqual(picked.map(\.direction), ["D0", "D1", "D2"])
        XCTAssertTrue(ShuttleHeroLogic.directionCells([nil, nil]).isEmpty)
    }

    func testLabelsFollowTheCellCount() {
        let one = ShuttleHeroLogic.items([cell("한대앞", minutes: 5)], now: now, showsRemainingTime: true)
        XCTAssertEqual(one.map(\.label), [String(format: String(localized: "shuttle.hero.direction.%@"), "한대앞")])
        let two = ShuttleHeroLogic.items([cell("한대앞", minutes: 5), cell("예술인", minutes: 9)], now: now, showsRemainingTime: true)
        XCTAssertEqual(two.map(\.label), ["한대앞", "예술인"])
        let order = ShuttleHeroLogic.items([cell(nil, minutes: 5)], now: now, showsRemainingTime: true)
        XCTAssertEqual(order.map(\.label), [String(localized: "shuttle.hero.next")])
    }

    func testValueIsMinutesSoonOrClock() throws {
        let minutes = try XCTUnwrap(ShuttleHeroLogic.items([cell("A", minutes: 7)], now: now, showsRemainingTime: true).first)
        XCTAssertEqual(minutes.value, "7")
        XCTAssertEqual(minutes.unit, String(localized: "shuttle.hero.minutes.unit"))
        XCTAssertEqual(minutes.chip, direct.label.text)

        let soon = try XCTUnwrap(ShuttleHeroLogic.items([cell("A", minutes: 1)], now: now, showsRemainingTime: true).first)
        XCTAssertEqual(soon.value, String(localized: "shuttle.row.soon"))
        XCTAssertNil(soon.unit)

        let departure = now.addingTimeInterval(7 * 60)
        let clock = try XCTUnwrap(ShuttleHeroLogic.items([cell("A", minutes: 7)], now: now, showsRemainingTime: false).first)
        XCTAssertEqual(clock.value, ShuttleDisplayLogic.rowTimes(departure: departure, now: now, showsRemainingTime: false).clock)
        XCTAssertNil(clock.unit)
    }

    func testAccessibilityReadsEveryCellAsOneSummary() {
        let items = ShuttleHeroLogic.items([cell("A", minutes: 7), cell(nil, minutes: 1)], now: now, showsRemainingTime: false)
        let times = ShuttleDisplayLogic.rowTimes(departure: now.addingTimeInterval(7 * 60), now: now, showsRemainingTime: true)
        let first = String(
            format: String(localized: "shuttle.hero.item.a11y.%@.%@.%@.%@"), "A", direct.label.text, times.clock, times.afterText
        )
        XCTAssertEqual(items[0].accessibilityText, first)
        XCTAssertFalse(items[1].accessibilityText.hasPrefix(" "))
        XCTAssertEqual(
            ShuttleHeroLogic.accessibilityLabel(items),
            String(format: String(localized: "shuttle.hero.a11y.%@"), items[0].accessibilityText + ". " + items[1].accessibilityText)
        )
    }

    func testHeroIsHiddenOnFavoritesAndHaltAndWithoutRunningDirections() {
        let items = ShuttleHeroLogic.items([cell("A", minutes: 7)], now: now, showsRemainingTime: true)
        XCTAssertEqual(ShuttleHeroLogic.state(isFavorites: true, isHalted: false, isLoading: false, items: items), .hidden)
        XCTAssertEqual(ShuttleHeroLogic.state(isFavorites: false, isHalted: true, isLoading: false, items: items), .hidden)
        XCTAssertEqual(ShuttleHeroLogic.state(isFavorites: true, isHalted: false, isLoading: true, items: items), .hidden)
        XCTAssertEqual(ShuttleHeroLogic.state(isFavorites: false, isHalted: false, isLoading: true, items: items), .loading)
        XCTAssertEqual(ShuttleHeroLogic.state(isFavorites: false, isHalted: false, isLoading: false, items: []), .hidden)
        XCTAssertEqual(ShuttleHeroLogic.state(isFavorites: false, isHalted: false, isLoading: false, items: items), .items(items))
    }

    func testViewStacksCellsAtLargeTextAndIsOneAccessibilityElement() throws {
        let items = ShuttleHeroLogic.items([cell("A", minutes: 7), cell("B", minutes: 12)], now: now, showsRemainingTime: true)
        let view = ShuttleRealtimeHeroView()
        view.configure(.items(items))
        XCTAssertFalse(view.isHidden)
        let card = try XCTUnwrap(view.subviews.first)
        XCTAssertTrue(card.isAccessibilityElement)
        XCTAssertEqual(card.accessibilityLabel, ShuttleHeroLogic.accessibilityLabel(items))
        XCTAssertEqual(card.layer.cornerRadius, 20)
        let stack = try XCTUnwrap(card.subviews.first as? UIStackView)
        XCTAssertEqual(stack.axis, .horizontal)
        XCTAssertEqual(stack.arrangedSubviews.count, 3)

        // The view re-renders itself when the text size changes.
        view.traitOverrides.preferredContentSizeCategory = .accessibilityLarge
        view.updateTraitsIfNeeded()
        XCTAssertEqual(stack.axis, .vertical)

        view.configure(.hidden)
        XCTAssertTrue(view.isHidden)
    }

    private func cell(_ direction: String?, minutes: Int) -> ShuttleHeroCell {
        ShuttleHeroCell(direction: direction, chip: direct, departure: now.addingTimeInterval(Double(minutes) * 60))
    }
}
