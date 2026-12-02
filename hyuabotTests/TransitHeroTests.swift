//
//  TransitHeroTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class TransitHeroTests: XCTestCase {
    // MARK: Bus

    func testBusHeroTakesTheNextTwoOfASingleCard() {
        let rows = [row("3102", .minutes(9)), row("3102", .soon), row("3102", .minutes(4))]
        let entries = BusHeroLogic.entries([(stopID: 216_000_379, rows: rows)])
        XCTAssertEqual(entries.map(\.row.remaining), [.soon, .minutes(4)])
        XCTAssertEqual(entries.map(\.stopID), [216_000_379, 216_000_379])
    }

    func testBusHeroTakesEachCardsSoonestSoonestFirst() {
        let entries = BusHeroLogic.entries([
            (stopID: 1, rows: [row("10-1", .minutes(12)), row("10-1", .minutes(20))]),
            (stopID: 2, rows: []),
            (stopID: 3, rows: [row("3100", .minutes(6))]),
            (stopID: 4, rows: [row("707", .minutes(8))])
        ])
        XCTAssertEqual(entries.map(\.stopID), [3, 4])
        XCTAssertTrue(BusHeroLogic.entries([(stopID: 1, rows: []), (stopID: 2, rows: [])]).isEmpty)
        XCTAssertNil(BusHeroLogic.model([]))
    }

    func testBusHeroCellShowsMinutesBadgeAndStopsAndSeats() {
        let entry = BusHeroEntry(stopID: 216_000_379, row: row("3102", .minutes(7), stops: 3, seats: .available(38)))
        let cell = BusHeroLogic.cell(entry)
        XCTAssertEqual(cell.label, String(localized: "home.bus.stop.convention.short"))
        XCTAssertEqual(cell.value, .minutes("7", unit: String(localized: "bus.realtime.minutes.unit")))
        XCTAssertEqual(cell.badge?.text, "3102")
        XCTAssertEqual(cell.badge?.horizontalPadding, 6)
        XCTAssertEqual(
            cell.detail,
            String(format: String(localized: "bus.realtime.stops_before.short.%lld"), 3) + " · "
                + String(format: String(localized: "bus.realtime.seats.%lld"), 38)
        )
        XCTAssertEqual(cell.valueColor, BusThemeColors.red.onHero)

        let soon = BusHeroLogic.cell(BusHeroEntry(stopID: 216_000_381, row: row("707", .soon, stops: 1, seats: .full)))
        XCTAssertEqual(soon.value, .word(String(localized: "bus.realtime.arriving_soon"), size: 36))
        XCTAssertEqual(soon.detail, String(format: String(localized: "bus.realtime.stops_before.short.%lld"), 1))
        XCTAssertEqual(soon.badge?.horizontalPadding, 7)

        let scheduled = BusHeroLogic.cell(BusHeroEntry(stopID: 216_000_381, row: row("10-1", .minutes(15), realtime: false)))
        XCTAssertEqual(scheduled.valueColor, BusThemeColors.green.heroFaint)
        XCTAssertEqual(scheduled.detail, "")
    }

    func testBusHeroBackgroundFollowsTheFirstRouteAndReadsWhatIsShown() throws {
        let entries = [
            BusHeroEntry(stopID: 216_000_379, row: row("3102", .minutes(7), stops: 3, seats: .full)),
            BusHeroEntry(stopID: 216_000_381, row: row("10-1", .minutes(9), stops: 4, seats: .unknown))
        ]
        let model = try XCTUnwrap(BusHeroLogic.model(entries))
        XCTAssertEqual(model.background, BusThemeColors.red.hero)
        XCTAssertEqual(model.cells.count, 2)
        XCTAssertNil(model.header)
        XCTAssertTrue(model.accessibilityLabel.hasPrefix(BusStopName.title(for: 216_000_379) + " "))
        XCTAssertTrue(model.accessibilityLabel.contains(". " + BusStopName.title(for: 216_000_381) + " "))
        // A full bus shows no seat count on the card, so it is not read either.
        XCTAssertFalse(model.accessibilityLabel.contains(String(format: String(localized: "bus.realtime.seats_left.%lld"), 0)))
    }

    // MARK: Subway

    func testSubwayHeroShowsTheFirstTrainEachWayOrServiceEnded() {
        let up = [arrival(minutes: 4, last: true, status: 1), arrival(minutes: 11)]
        let model = SubwayHeroLogic.model(line: .suin, up: up, down: [])
        XCTAssertEqual(model.header?.title, String(localized: "subway.hero.station"))
        XCTAssertEqual(model.header?.pill.text, SubwayRouteLine.suin.badgeText)
        XCTAssertEqual(model.background, SettingsStyle.Color.subwaySuinSurface)
        XCTAssertEqual(model.cells.map(\.label), [
            SubwayDisplayLogic.title(line: .suin, heading: .up),
            SubwayDisplayLogic.title(line: .suin, heading: .down)
        ])
        let first = model.cells[0]
        XCTAssertEqual(first.value, .minutes("4", unit: String(localized: "subway.realtime.minutes.unit")))
        XCTAssertEqual(first.valueColor, SettingsStyle.Color.subwaySuinBadge)
        XCTAssertEqual(first.detail, String(format: String(localized: "subway.transfer.destination.%@"), "Terminal"))
        XCTAssertEqual(first.trailingPill?.text, String(localized: "subway.chip.last"))
        XCTAssertEqual(first.subtitle, SubwayDisplayLogic.positionText(location: "Station", status: 1))
        XCTAssertEqual(model.cells[1].value, .word(String(localized: "subway.service.ended"), size: 28))
        XCTAssertNil(model.cells[1].detail)

        let ended = String(localized: "subway.service.ended")
        let sentence = SubwayDisplayLogic.title(line: .suin, heading: .up) + " "
            + SubwayDisplayLogic.arrivalRow(up[0]).accessibilityLabel + ". "
            + SubwayDisplayLogic.title(line: .suin, heading: .down) + " " + ended
        XCTAssertEqual(model.accessibilityLabel, String(format: String(localized: "subway.hero.a11y.%@"), sentence))
    }

    func testSubwayHeroSoonAndScheduledColours() {
        let model = SubwayHeroLogic.model(
            line: .line4, up: [arrival(minutes: 1)], down: [arrival(minutes: 9, realtime: false)]
        )
        XCTAssertEqual(model.header?.pill.background, .white)
        XCTAssertEqual(model.cells[0].value, .word(String(localized: "subway.realtime.soon"), size: 28))
        XCTAssertEqual(model.cells[1].valueColor, SubwayHeroLogic.palette(.line4).faint)
        XCTAssertEqual(model.cells[1].subtitle, String(localized: "subway.realtime.a11y.timetable"))
    }

    // MARK: View

    func testHeroViewStacksAtLargeTextAndIsOneAccessibilityElement() throws {
        let model = SubwayHeroLogic.model(line: .line4, up: [arrival(minutes: 4)], down: [arrival(minutes: 6)])
        let view = TransitHeroView(identifier: "subway.hero")
        view.configure(.content(model))
        XCTAssertFalse(view.isHidden)
        let card = try XCTUnwrap(view.subviews.first)
        XCTAssertEqual(card.accessibilityIdentifier, "subway.hero.card")
        XCTAssertTrue(card.isAccessibilityElement)
        XCTAssertEqual(card.accessibilityLabel, model.accessibilityLabel)
        XCTAssertEqual(card.layer.cornerRadius, 20)
        let content = try XCTUnwrap(card.subviews.first as? UIStackView)
        XCTAssertEqual(content.arrangedSubviews.count, 2)
        XCTAssertEqual((content.arrangedSubviews[1] as? UIStackView)?.axis, .horizontal)

        view.traitOverrides.preferredContentSizeCategory = .accessibilityLarge
        view.updateTraitsIfNeeded()
        XCTAssertEqual((content.arrangedSubviews[1] as? UIStackView)?.axis, .vertical)

        view.configure(.loading(height: SubwayHeroLogic.skeletonHeight))
        XCTAssertFalse(view.isHidden)
        XCTAssertFalse(card.isAccessibilityElement)
        view.configure(.hidden)
        XCTAssertTrue(view.isHidden)
    }

    private func row(
        _ route: String,
        _ remaining: BusArrivalRowModel.Remaining,
        realtime: Bool = true,
        stops: Int? = 5,
        seats: BusArrivalRowModel.Seats = .unknown
    ) -> BusArrivalRowModel {
        BusArrivalRowModel(
            route: route, isRealtime: realtime, stopsBefore: realtime ? stops : nil, remaining: remaining,
            seats: seats, isLowFloor: false, destinationArrival: "14:30", destinationName: nil
        )
    }

    private func arrival(minutes: Int, realtime: Bool = true, last: Bool = false, status: Int? = nil) -> SubwayArrivalInfo {
        SubwayArrivalInfo(
            terminalName: "Terminal", minutes: minutes, isRealtime: realtime, isLast: last, status: status,
            location: status == nil ? nil : "Station"
        )
    }
}
