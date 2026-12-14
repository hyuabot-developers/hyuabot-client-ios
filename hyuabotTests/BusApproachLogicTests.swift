//
//  BusApproachLogicTests.swift
//  hyuabotTests
//
import UIKit
import XCTest
@testable import hyuabot

final class BusApproachLogicTests: XCTestCase {
    private func station(_ index: Int, _ name: String? = nil, buses: [Int?] = []) -> BusApproachStationInput {
        BusApproachStationInput(
            sequence: 100 - index, name: name ?? "정류장\(index)",
            vehicles: buses.map { BusApproachVehicleInput(seats: $0) }
        )
    }

    private func stations(count: Int, buses: [Int: [Int?]] = [:]) -> [BusApproachStationInput] {
        (0..<count).map { station($0, buses: buses[$0] ?? []) }
    }

    func testWindowEdges() {
        XCTAssertEqual(BusApproachLogic.windowCount(stations(count: 30, buses: [0: [nil], 1: [nil]])), 3)
        XCTAssertEqual(BusApproachLogic.windowCount(stations(count: 1, buses: [0: [nil]])), 1)
        // Without buses only the stop right before the user's.
        XCTAssertEqual(BusApproachLogic.windowCount(stations(count: 30)), 1)
        XCTAssertEqual(BusApproachLogic.windowCount([]), 0)
    }

    func testWindowCutsAtSecondNearestBus() {
        // Up to the stop just beyond the second-nearest bus.
        XCTAssertEqual(BusApproachLogic.windowCount(stations(count: 30, buses: [2: [nil], 8: [nil], 20: [nil]])), 10)
        // Two buses at one stop: the second bus is at that stop.
        XCTAssertEqual(BusApproachLogic.windowCount(stations(count: 30, buses: [6: [nil, 10], 12: [nil]])), 8)
        // One bus: up to the stop beyond it, when there is one.
        XCTAssertEqual(BusApproachLogic.windowCount(stations(count: 30, buses: [11: [nil]])), 13)
        XCTAssertEqual(BusApproachLogic.windowCount(stations(count: 12, buses: [11: [nil]])), 12)
    }

    func testLayoutWithoutBusesShowsNearestStopAndMessage() throws {
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: stations(count: 30), stopName: "기숙사"))
        XCTAssertFalse(layout.hasVehicles)
        // No "⋮" above: the stops beyond the nearest one are trimmed.
        XCTAssertEqual(layout.rows.map(\.kind), [.stop, .currentStop])
        XCTAssertEqual(layout.rows.map(\.id), [.station(sequence: 100), .currentStop])
    }

    func testFewerThanFiveStationsWithoutBuses() throws {
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: stations(count: 3), stopName: "기숙사"))
        XCTAssertFalse(layout.hasVehicles)
        XCTAssertEqual(layout.rows.map(\.kind), [.stop, .currentStop])
    }

    func testEmptyApproachShowsOnlyThisStop() throws {
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: [], stopName: "기숙사"))
        XCTAssertFalse(layout.hasVehicles)
        XCTAssertEqual(layout.rows, [BusApproachRowModel(id: .currentStop, name: "기숙사", kind: .currentStop)])
    }

    func testSingleBusAtIndexZero() throws {
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: stations(count: 30, buses: [0: [5]]), stopName: "기숙사"))
        XCTAssertTrue(layout.hasVehicles)
        // The bus, the stop on each side (the farther stop and this stop), and no "⋮" on top.
        XCTAssertEqual(layout.rows.map(\.kind), [.stop, .bus(stopsBefore: 1, seats: .available(5)), .currentStop])
        XCTAssertEqual(layout.rows.first?.id, .station(sequence: 99))
    }

    /// Production buses can be 72 stops away; the sheet must still reach them (the query asks for 100).
    func testFarBusIsStillShown() throws {
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: stations(count: 100, buses: [71: [12]]), stopName: "기숙사"))
        XCTAssertTrue(layout.hasVehicles)
        XCTAssertEqual(layout.rows.map(\.kind), [
            .stop, .bus(stopsBefore: 72, seats: .available(12)), .stop, .collapsed(count: 69), .stop, .currentStop,
        ])
    }

    func testTwoBusesAtOneStopAreOneRowWithNeighbours() {
        XCTAssertEqual(kinds(5, buses: [1: [3, 40]]), [.stop, .bus(stopsBefore: 2, seats: .unknown, vehicles: 2), .stop])
    }

    func testNilApproachIsError() {
        XCTAssertNil(BusApproachLogic.layout(stations: nil, stopName: "기숙사"))
    }

    func testLayoutOrdersFarthestFirstAndEndsAtUserStop() throws {
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: stations(count: 30, buses: [2: [22], 8: [nil]]), stopName: "기숙사"))
        XCTAssertEqual(layout.rows.first?.id, .station(sequence: 91))
        XCTAssertEqual(layout.rows.last, BusApproachRowModel(id: .currentStop, name: "기숙사", kind: .currentStop))
        XCTAssertEqual(layout.rows.map(\.kind), [
            .stop, .bus(stopsBefore: 9, seats: .unknown), .stop,
            .collapsed(count: 3),
            .stop, .bus(stopsBefore: 3, seats: .available(22)), .stop,
            .stop, .currentStop,
        ])
        XCTAssertEqual(layout.rows[3].id, .collapsed(firstSequence: 94))
    }

    private func kinds(_ count: Int, buses: [Int: [Int?]]) -> [BusApproachRowModel.Kind] {
        BusApproachLogic.displayRows(stations(count: count, buses: buses)).map(\.kind)
    }

    func testCollapseRunsOfZeroOneAndMany() {
        // Run of 0: adjacent buses next to index 0.
        XCTAssertEqual(kinds(3, buses: [1: [nil], 2: [nil]]), [
            .stop, .bus(stopsBefore: 2, seats: .unknown),
            .bus(stopsBefore: 3, seats: .unknown),
        ])
        // Neighbours of each bus stay; between them a run of 1 stays a normal stop row and a run of 2+ collapses.
        XCTAssertEqual(kinds(6, buses: [2: [nil], 5: [nil]]), [
            .stop, .stop, .bus(stopsBefore: 3, seats: .unknown), .stop, .stop, .bus(stopsBefore: 6, seats: .unknown),
        ])
        XCTAssertEqual(kinds(9, buses: [2: [nil], 6: [nil]]), [
            .stop, .stop, .bus(stopsBefore: 3, seats: .unknown), .stop, .stop, .stop,
            .bus(stopsBefore: 7, seats: .unknown), .stop,
        ])
        XCTAssertEqual(kinds(11, buses: [2: [nil], 7: [nil]]), [
            .stop, .stop, .bus(stopsBefore: 3, seats: .unknown), .stop, .collapsed(count: 2), .stop,
            .bus(stopsBefore: 8, seats: .unknown), .stop,
        ])
        // A run past the farthest kept stop is trimmed, whatever its length.
        XCTAssertEqual(kinds(5, buses: [:]), [.stop])
        XCTAssertEqual(kinds(2, buses: [:]), [.stop])
    }

    func testBusAtIndexZeroAndCountsKeepRealIndex() {
        XCTAssertEqual(kinds(9, buses: [0: [5], 8: [nil]]), [
            .bus(stopsBefore: 1, seats: .available(5)), .stop,
            .collapsed(count: 5),
            .stop, .bus(stopsBefore: 9, seats: .unknown),
        ])
    }

    func testNonStopStops() throws {
        XCTAssertTrue(BusApproachLogic.isNonStop("경기테크노파크(미정차)"))
        XCTAssertTrue(BusApproachLogic.isNonStop("협성연립삼거리(경유)"))
        XCTAssertFalse(BusApproachLogic.isNonStop("한양대역"))
        XCTAssertFalse(BusApproachLogic.isNonStop("(미정차)앞"))
        // A bus at a non-stopping stop keeps its row and marker; only the name is gray.
        let input = [station(0), station(1, "경기테크노파크(미정차)", buses: [3]), station(2), station(3), station(4)]
        let rows = BusApproachLogic.displayRows(input)
        XCTAssertEqual(rows[1].kind, .bus(stopsBefore: 2, seats: .available(3)))
        XCTAssertTrue(rows[1].isNonStop)
        XCTAssertFalse(rows[0].isNonStop)
    }

    func testDuplicateNamesKeepDistinctIdentity() throws {
        let input = [station(0, "한양대정문"), station(1, "본오동"), station(2, "한양대정문", buses: [5]), station(3), station(4)]
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: input, stopName: "기숙사"))
        let gates = layout.rows.filter { $0.name == "한양대정문" }
        XCTAssertEqual(gates.count, 2)
        XCTAssertNotEqual(gates[0].id, gates[1].id)
        XCTAssertEqual(Set(layout.rows.map(\.id)).count, layout.rows.count)
    }

    func testSeatsMapping() {
        XCTAssertEqual(BusApproachLogic.seats(nil), .unknown)
        XCTAssertEqual(BusApproachLogic.seats(-1), .unknown)
        XCTAssertEqual(BusApproachLogic.seats(0), .full)
        XCTAssertEqual(BusApproachLogic.seats(22), .available(22))
    }

    func testTrailingTextAndAccessibility() throws {
        let seated = BusApproachRowModel(
            id: .station(sequence: 1), name: "한양대역", kind: .bus(stopsBefore: 3, seats: .available(22))
        )
        let unknown = BusApproachRowModel(
            id: .station(sequence: 2), name: "상록수역", kind: .bus(stopsBefore: 9, seats: .unknown)
        )
        let full = BusApproachRowModel(
            id: .station(sequence: 3), name: "사동", kind: .bus(stopsBefore: 4, seats: .full)
        )
        let seatedParts = try XCTUnwrap(BusApproachLogic.trailingParts(seated))
        XCTAssertEqual(seatedParts.stops, "3전")
        XCTAssertEqual(seatedParts.detail, "22석")
        XCTAssertNil(BusApproachLogic.trailingParts(unknown)?.detail)
        XCTAssertEqual(BusApproachLogic.trailingParts(full)?.detail, "0석")
        XCTAssertEqual(BusApproachLogic.trailingParts(full)?.isFull, true)
        XCTAssertEqual(BusApproachLogic.accessibilityText(unknown), "상록수역, 버스, 9정류장 전")
        XCTAssertEqual(BusApproachLogic.accessibilityText(seated), "한양대역, 버스, 3정류장 전, 잔여 22석")
        XCTAssertEqual(
            BusApproachLogic.accessibilityText(BusApproachRowModel(id: .currentStop, name: "기숙사", kind: .currentStop)),
            "기숙사, 이 정류장"
        )
        let collapsed = BusApproachRowModel(id: .collapsed(firstSequence: 9), name: "", kind: .collapsed(count: 5))
        XCTAssertEqual(BusApproachLogic.accessibilityText(collapsed), "정류장 5개 생략")
    }

    func testSeveralBusesAtOneStopShowCountInsteadOfSeats() throws {
        let rows = BusApproachLogic.displayRows([station(0), station(1), station(2, "한양대역", buses: [22, 0]), station(3)])
        let row = rows[2]
        XCTAssertEqual(row.kind, .bus(stopsBefore: 3, seats: .unknown, vehicles: 2))
        let parts = try XCTUnwrap(BusApproachLogic.trailingParts(row))
        XCTAssertEqual(parts.stops, "3전")
        XCTAssertEqual(parts.detail, "2대")
        XCTAssertFalse(parts.isFull)
        XCTAssertEqual(BusApproachLogic.accessibilityText(row), "한양대역, 버스, 3정류장 전, 2대")
        // One bus keeps its seats.
        XCTAssertEqual(rows[1].kind, .stop)
        XCTAssertEqual(BusApproachLogic.displayRows([station(0, buses: [22])])[0].kind, .bus(stopsBefore: 1, seats: .available(22)))
    }

    func testStaleListTurnsIntoError() {
        let loaded = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(BusApproachLogic.showsError(loadedAt: nil, now: loaded))
        XCTAssertFalse(BusApproachLogic.showsError(loadedAt: loaded, now: loaded.addingTimeInterval(60)))
        XCTAssertFalse(BusApproachLogic.showsError(loadedAt: loaded, now: loaded.addingTimeInterval(90)))
        XCTAssertTrue(BusApproachLogic.showsError(loadedAt: loaded, now: loaded.addingTimeInterval(91)))
    }

}

// MARK: - Arrival row tapping and rendering

extension BusApproachLogicTests {
    private func arrival(realtime: Bool, stops: Int, routeID: Int32?) -> BusArrivalRowModel {
        BusArrivalRowModel(route: "3101", isRealtime: realtime, primary: realtime ? .stopsBefore(stops) : .waitingAtOrigin,
                           remaining: .minutes(7), seats: .available(5), isLowFloor: false, destinationArrival: nil,
                           routeID: routeID)
    }

    func testOpensApproachNeedsRouteIDAndABusOnTheWay() {
        XCTAssertTrue(BusApproachLogic.opensApproach(arrival(realtime: true, stops: 3, routeID: 216_000_068)))
        XCTAssertFalse(BusApproachLogic.opensApproach(arrival(realtime: true, stops: 3, routeID: nil)))
        XCTAssertFalse(BusApproachLogic.opensApproach(arrival(realtime: true, stops: 0, routeID: 216_000_068)))
        XCTAssertFalse(BusApproachLogic.opensApproach(arrival(realtime: false, stops: 0, routeID: 216_000_068)))
    }

    @MainActor
    func testOnlyRealtimeRowsWithRouteIDAreTappable() throws {
        let realtime = arrival(realtime: true, stops: 3, routeID: 216_000_068)
        let timetable = arrival(realtime: false, stops: 0, routeID: 216_000_068)
        let unknownRoute = arrival(realtime: true, stops: 3, routeID: nil)
        let arrived = arrival(realtime: true, stops: 0, routeID: 216_000_068)
        let card = BusSectionCardView()
        var tapped: [BusArrivalRowModel] = []
        card.onArrivalTap = { tapped.append($0) }
        card.configure(BusSectionContent(
            routeNames: ["3101"], stopName: "정문", rows: [realtime, timetable, unknownRoute, arrived], isLoading: false
        ))
        let rows = descendants(of: card).compactMap { $0 as? BusArrivalRowView }
        XCTAssertEqual(rows.count, 4)
        XCTAssertTrue(rows[0].accessibilityTraits.contains(.button))
        XCTAssertNotNil(rows[0].accessibilityHint)
        XCTAssertEqual(descendants(of: rows[0]).filter { $0.accessibilityIdentifier == "bus.arrival.chevron" && !$0.isHidden }.count, 1)
        for row in rows.dropFirst() {
            XCTAssertFalse(row.accessibilityTraits.contains(.button))
            XCTAssertFalse(row.accessibilityActivate())
            XCTAssertTrue(descendants(of: row).filter { $0.accessibilityIdentifier == "bus.arrival.chevron" }.allSatisfy(\.isHidden))
        }
        XCTAssertTrue(rows[0].accessibilityActivate())
        XCTAssertEqual(tapped, [realtime])
        // The tap recognizer leaves touches to the row so the pressed highlight shows.
        XCTAssertTrue(rows[0].gestureRecognizers?.allSatisfy { !$0.cancelsTouchesInView } ?? false)
    }

    func testRowModelCarriesRouteID() {
        let input = BusArrivalRowInput(route: "3101", isRealtime: true, stops: 3, seats: 5, realtimeMinutes: 7,
                                       scheduledMinutes: nil, isLowFloor: false, destinationArrival: nil, routeID: 216_000_068)
        XCTAssertEqual(BusDisplayLogic.arrivalRow(input)?.routeID, 216_000_068)
    }

    @MainActor
    func testUnchangedStateKeepsRowsAndLoadingIsOneElement() throws {
        let timeline = BusApproachTimelineView()
        XCTAssertTrue(timeline.render(.loading))
        XCTAssertTrue(timeline.isAccessibilityElement)
        XCTAssertEqual(timeline.accessibilityLabel, "버스 위치를 불러오는 중")
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: BusApproachDebugFixture.stations(.data), stopName: "기숙사"))
        XCTAssertTrue(timeline.render(.loaded(layout)))
        XCTAssertFalse(timeline.isAccessibilityElement)
        let before = descendants(of: timeline).compactMap { $0 as? BusApproachStopRowView }
        XCTAssertFalse(timeline.render(.loaded(layout)))
        let after = descendants(of: timeline).compactMap { $0 as? BusApproachStopRowView }
        XCTAssertTrue(zip(before, after).allSatisfy { $0 === $1 })
    }

    @MainActor
    func testAccessibilityTextSizesStackTheRow() throws {
        let row = BusApproachRowModel(
            id: .station(sequence: 1), name: "한양대학교 에리카캠퍼스 정문 앞 정류장", kind: .bus(stopsBefore: 3, seats: .available(22))
        )
        let view = BusApproachStopRowView(row: row, isFirst: false, isLast: false, showsDivider: true, markerColor: .systemGreen)
        let container = UIWindow(frame: CGRect(x: 0, y: 0, width: 335, height: 400))
        container.addSubview(view)
        view.frame = CGRect(x: 0, y: 0, width: 335, height: 200)
        container.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
        container.layoutIfNeeded()
        view.layoutIfNeeded()
        let labels = descendants(of: view).compactMap { $0 as? UILabel }
        XCTAssertEqual(labels.count, 2)
        XCTAssertTrue(labels.allSatisfy { $0.numberOfLines == 0 })
        XCTAssertEqual((labels.first?.superview as? UIStackView)?.axis, .vertical)
        container.traitOverrides.preferredContentSizeCategory = .large
        container.layoutIfNeeded()
        view.layoutIfNeeded()
        XCTAssertTrue(labels.allSatisfy { $0.numberOfLines == 1 })
        XCTAssertEqual((labels.first?.superview as? UIStackView)?.axis, .horizontal)
        let trailing = try XCTUnwrap(labels.first { $0.accessibilityIdentifier == "bus.approach.trailing" })
        XCTAssertEqual(trailing.contentCompressionResistancePriority(for: .horizontal), .defaultHigh)
    }

    func testStopsBeforeEnglishPlural() throws {
        let path = try XCTUnwrap(Bundle(for: BusApproachVC.self).path(forResource: "en", ofType: "lproj"))
        let bundle = try XCTUnwrap(Bundle(path: path))
        let format = bundle.localizedString(forKey: "bus.realtime.stops_before.%lld", value: nil, table: nil)
        let english = Locale(identifier: "en")
        XCTAssertEqual(String(format: format, locale: english, 1), "1 stop away")
        XCTAssertEqual(String(format: format, locale: english, 3), "3 stops away")
    }

    @MainActor
    func testTimelineRowsAreSingleElementsKeyedBySequence() throws {
        let input = BusApproachDebugFixture.stations(.data)
        let layout = try XCTUnwrap(BusApproachLogic.layout(stations: input, stopName: "기숙사"))
        let timeline = BusApproachTimelineView()
        timeline.render(.loaded(layout))
        timeline.frame = CGRect(x: 0, y: 0, width: 335, height: 600)
        timeline.layoutIfNeeded()
        let rows = descendants(of: timeline).compactMap { $0 as? BusApproachStopRowView }
        // Fixture: buses at 2 and 8 with stops 1, 3, 7 and 9 beside them, stops 4-6 collapsed.
        XCTAssertEqual(rows.count, 8)
        XCTAssertTrue(rows.allSatisfy(\.isAccessibilityElement))
        XCTAssertEqual(rows.filter { $0.accessibilityIdentifier == "bus.approach.current" }.count, 1)
        XCTAssertEqual(descendants(of: timeline).filter { $0.accessibilityIdentifier == "bus.approach.bus_marker" }.count, 2)
        XCTAssertEqual(rows.dropLast().map(\.tag), [31, 32, 33, 37, 38, 39, 40])
        XCTAssertTrue(rows[5].row.isNonStop)
        for row in rows {
            XCTAssertGreaterThanOrEqual(row.systemLayoutSizeFitting(CGSize(width: 335, height: 0)).height, 44)
        }
        let collapsed = descendants(of: timeline).compactMap { $0 as? BusApproachCollapsedRowView }
        XCTAssertEqual(collapsed.map(\.tag), [34])
        XCTAssertEqual(collapsed.first?.accessibilityLabel, "정류장 3개 생략")
        // No divider on either side of the collapsed row; every other row below the first keeps one.
        func hasDivider(_ view: UIView) -> Bool { view.subviews.contains { $0.accessibilityIdentifier == "bus.approach.divider" } }
        XCTAssertFalse(hasDivider(collapsed[0]))
        XCTAssertEqual(rows.map(hasDivider), [false, true, true, false, true, true, true, true])
        XCTAssertFalse(collapsed.first?.accessibilityTraits.contains(.button) ?? true)
        // The collapsed row is only the "⋮" dots: no caption.
        XCTAssertTrue(descendants(of: collapsed[0]).allSatisfy { !($0 is UILabel) })
        // No visible "이 정류장" label on the user's stop, and no plate number on bus rows.
        let texts = descendants(of: timeline).compactMap { ($0 as? UILabel)?.text }
        XCTAssertFalse(texts.contains("이 정류장"))
        XCTAssertFalse(texts.contains { $0.contains("1234") || $0.contains("5678") })
        XCTAssertEqual(texts.filter { $0.hasSuffix("전") || $0.contains("전 · ") }.count, 2)
        // The fixture's farther stop has two buses: a count instead of seats.
        XCTAssertTrue(texts.contains("9전 · 2대"))
        XCTAssertTrue(texts.contains("3전 · 22석"))
    }

    @MainActor
    func testSheetHasNoTitleCloseOrUpdatedTime() {
        let vc = BusApproachVC(routeID: 1, stopID: 2, routeName: "10-1", stopName: "기숙사")
        vc.loadViewIfNeeded()
        let views = descendants(of: vc.view)
        XCTAssertFalse(views.contains { $0 is HYUSheetCloseButton })
        let texts = views.compactMap { ($0 as? UILabel)?.text }.filter { !$0.isEmpty }
        XCTAssertEqual(Set(texts), ["10-1", "기숙사"])
        let stop = views.first { $0.accessibilityIdentifier == "bus.approach.stop" }
        XCTAssertTrue(stop?.accessibilityTraits.contains(.header) ?? false)
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
