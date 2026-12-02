//
//  ShuttleComponentTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class ShuttleComponentTests: XCTestCase {
    func testShuttleRealtimeHeaderIdentifiersAndPresenceState() throws {
        let header = ShuttleRealtimeListHeaderView(stopTitles: ["North", "South", "West"])
        XCTAssertEqual(header.noticeBar.accessibilityIdentifier, "shuttle.notice.bar")
        XCTAssertEqual(header.stopInfoButton.accessibilityIdentifier, "shuttle.stop_info")
        let tabs = descendants(of: header.segmentView).compactMap { $0 as? UIButton }
        XCTAssertTrue(tabs.contains { $0.accessibilityIdentifier == "viewpager.tab.0" })

        header.setPresence(text: "3 min", accessibilityLabel: "3 minutes", dotColor: .systemGreen)
        let pill = try XCTUnwrap(descendants(of: header).first { $0.accessibilityLabel == "3 minutes" })
        XCTAssertFalse(pill.isHidden)
        header.setPresence(text: nil, accessibilityLabel: nil, dotColor: nil)
        XCTAssertTrue(pill.isHidden)
    }

    func testPresencePillHugsText() throws {
        let header = ShuttleRealtimeListHeaderView(stopTitles: ["North", "South", "West"])
        header.setPresence(text: "3", accessibilityLabel: "3", dotColor: .systemGreen)
        header.frame = CGRect(x: 0, y: 0, width: 390, height: 200)
        header.setNeedsLayout()
        header.layoutIfNeeded()

        let label = try XCTUnwrap(descendants(of: header).compactMap { $0 as? UILabel }.first { $0.text == "3" })
        let pill = try XCTUnwrap(label.superview?.superview)
        XCTAssertLessThan(pill.bounds.width, 80)
        XCTAssertGreaterThan(pill.bounds.width, 0)
    }

    func testShuttleTimetableHeaderIdentifiersAndBadgeMetrics() {
        let header = ShuttleTimetableHeaderView()
        XCTAssertEqual(header.routeButton.accessibilityIdentifier, "shuttle.timetable.route")
        XCTAssertTrue(descendants(of: header.daySegment).compactMap { $0 as? UIButton }.contains {
            $0.accessibilityIdentifier == "shuttle.timetable.day.0"
        })

        let badge = BusRouteBadgeView(size: .shuttle)
        XCTAssertEqual(badge.intrinsicContentSize.height, 20, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(badge.intrinsicContentSize.width, 44)
    }

    func testDirectionHeaderStarFlipsAndHidesWithoutFavorite() throws {
        let header = ShuttleRealtimeHeaderView(reuseIdentifier: nil)
        var toggles = 0
        header.setupUI(
            title: "Station",
            stop: .dormiotryOut,
            section: 0,
            favorite: (isOn: false, spokenName: "Station"),
            onToggleFavorite: { toggles += 1 }
        )
        let star = header.favoriteButton
        XCTAssertEqual(star.accessibilityIdentifier, "shuttle.section.favorite")
        XCTAssertFalse(star.isHidden)
        XCTAssertEqual(
            star.accessibilityLabel,
            String(format: String(localized: "shuttle.realtime.favorite.add.a11y.%@"), "Station")
        )
        XCTAssertEqual(star.tintColor, SettingsStyle.Color.secondaryText)
        star.sendActions(for: .touchUpInside)
        XCTAssertEqual(toggles, 1)

        header.setFavorite(isOn: true, spokenName: "Station")
        XCTAssertEqual(
            star.accessibilityLabel,
            String(format: String(localized: "shuttle.realtime.favorite.remove.a11y.%@"), "Station")
        )
        XCTAssertEqual(star.tintColor, SettingsStyle.Color.link)
        XCTAssertTrue(star.accessibilityTraits.contains(.selected))

        // A reused header for an order-mode card has no star and no toggle.
        header.setupUI(title: "Order", stop: .dormiotryOut, section: 0, onToggleFavorite: { toggles += 1 })
        XCTAssertTrue(star.isHidden)
        star.sendActions(for: .touchUpInside)
        XCTAssertEqual(toggles, 1)
    }

    func testDirectionHeaderStarStaysVisibleWithLongTitle() throws {
        let header = ShuttleRealtimeHeaderView(reuseIdentifier: nil)
        header.setupUI(
            title: String(repeating: "Very long direction title ", count: 6),
            stop: .station,
            section: 0,
            favorite: (isOn: true, spokenName: "Campus")
        )
        header.frame = CGRect(x: 0, y: 0, width: 390, height: ShuttleRealtimeHeaderView.headerHeight)
        header.layoutIfNeeded()
        let star = header.favoriteButton
        let starFrame = star.convert(star.bounds, to: header)
        let toggleFrame = header.routeToggleButton.convert(header.routeToggleButton.bounds, to: header)
        XCTAssertGreaterThan(starFrame.width, 0)
        XCTAssertLessThanOrEqual(starFrame.maxX, toggleFrame.minX)
        XCTAssertTrue(star.point(inside: CGPoint(x: star.bounds.midX - 20, y: star.bounds.midY), with: nil))
    }

    func testRealtimeRowFlagsAreRoundedPills() {
        let flag = ShuttleRowFlagView(
            text: "Last",
            symbolName: "exclamationmark.circle",
            fill: SettingsStyle.Color.shuttleLastFill,
            textColor: SettingsStyle.Color.shuttleLastText
        )
        flag.layoutIfNeeded()
        XCTAssertEqual(flag.layer.cornerRadius, 11)
        XCTAssertGreaterThanOrEqual(flag.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height, 22)
        XCTAssertTrue(descendants(of: flag).contains { $0 is UIImageView })
    }

    func testRealtimeRowDrawsChipAsPlainTextWithExpandIndicator() throws {
        let cell = ShuttleRealtimeCellView(style: .default, reuseIdentifier: nil)
        XCTAssertEqual(ShuttleRealtimeCellView.informationRowHeight, 64)
        let chip = try XCTUnwrap(descendants(of: cell).first { $0.accessibilityIdentifier == "shuttle.row.chip" } as? UILabel)
        XCTAssertEqual(chip.backgroundColor ?? .clear, .clear)
        let boarding = try XCTUnwrap(
            descendants(of: cell).first { $0.accessibilityIdentifier == "shuttle.row.boarding_check" } as? UIButton
        )
        XCTAssertTrue(boarding.isHidden)
        XCTAssertEqual(boarding.accessibilityLabel, String(localized: "shuttle.location.alert"))
        XCTAssertFalse(descendants(of: cell).contains { $0 is BusRouteBadgeView })
    }

    func testTimetableTilesUseSurfacesByStateAndChipInk() {
        let chip = ShuttleDisplayLogic.RouteChip(.terminal, .terminal)
        let departure = ShuttleTimetableGrid.Departure(minutes: 8 * 60 + 5, chip: chip, isFirst: true, isLast: false)
        let next = ShuttleTimetableGrid.tile(departure, state: .next, nowMinutes: 8 * 60)
        XCTAssertEqual(next.minute, "05")
        XCTAssertEqual(next.caption, chip.label.text)
        XCTAssertEqual(next.surface, .filled(SettingsStyle.Color.brandDeep))
        XCTAssertEqual(next.minuteColor, .white)
        XCTAssertEqual(next.captionColor, .white)
        XCTAssertTrue(next.accessibilityLabel.hasPrefix("08:05 \(chip.label.text)"))
        XCTAssertTrue(next.accessibilityLabel.contains(String(format: String(localized: "shuttle.timetable.cell.next.%lld"), 5)))
        XCTAssertTrue(next.accessibilityLabel.hasSuffix(String(localized: "shuttle.timetable.cell.first")))
        XCTAssertEqual(next.accessibilityHint, String(localized: "shuttle.timetable.cell.hint"))
        let soon = ShuttleTimetableGrid.tile(departure, state: .next, nowMinutes: 8 * 60 + 4)
        XCTAssertTrue(soon.accessibilityLabel.contains(String(localized: "shuttle.timetable.cell.soon")))

        let past = ShuttleTimetableGrid.tile(departure, state: .past, nowMinutes: 9 * 60)
        XCTAssertEqual(past.surface, .outlined)
        XCTAssertFalse(past.minuteBold)
        XCTAssertEqual(past.captionColor, SettingsStyle.Color.secondaryText)
        XCTAssertTrue(past.accessibilityLabel.hasSuffix(String(localized: "shuttle.timetable.cell.past")))

        let upcoming = ShuttleTimetableGrid.tile(departure, state: .upcoming, nowMinutes: nil)
        XCTAssertEqual(upcoming.surface, .plain)
        XCTAssertTrue(upcoming.minuteBold)
        XCTAssertEqual(upcoming.captionColor, ShuttleDisplayLogic.RouteChipKind.terminal.inkColor)
    }

    func testTimetableBlocksFollowProjectionHoursAndMarkAfterMidnight() {
        let minutes = [8 * 60 + 5, 8 * 60 + 40, 9 * 60, 24 * 60 + 10]
        let projection = ShuttleDisplayLogic.timetableProjection(
            departureMinutes: minutes,
            nowMinutes: 8 * 60 + 20,
            scrollNowMinutes: 8 * 60 + 20,
            showsPastRows: false
        )
        let departures = minutes.enumerated().map { index, value in
            ShuttleTimetableGrid.Departure(
                minutes: value,
                chip: ShuttleDisplayLogic.RouteChip(.direct, .direct),
                isFirst: index == 0,
                isLast: index == minutes.count - 1
            )
        }
        let blocks = ShuttleTimetableGrid.blocks(projection: projection, departures: departures, nowMinutes: 8 * 60 + 20)
        XCTAssertEqual(projection.hiddenPastCount, 1)
        XCTAssertEqual(blocks.map(\.tiles.count), [1, 1, 1])
        XCTAssertEqual(blocks[0].hourText, String(format: String(localized: "bus.timetable.hour.%@"), "8"))
        XCTAssertEqual(blocks[0].hourColor, SettingsStyle.Color.link)
        XCTAssertNil(blocks[0].hourSubtitle)
        XCTAssertEqual(blocks[1].hourColor, SettingsStyle.Color.text)
        XCTAssertEqual(blocks[2].hourText, String(format: String(localized: "bus.timetable.hour.%@"), "0"))
        XCTAssertEqual(blocks[2].hourSubtitle, String(localized: "timetable.midnight"))
        XCTAssertEqual(
            blocks[2].accessibilityLabel,
            String(format: String(localized: "shuttle.timetable.hour.midnight.a11y.%lld"), 0)
        )
        XCTAssertTrue(blocks[2].tiles[0].accessibilityLabel.contains(String(localized: "shuttle.timetable.cell.last")))
    }

    func testExpandedPanelHoldsTonalActionsInsideThePanel() throws {
        let cell = ShuttleExpandedTransferCellView(style: .default, reuseIdentifier: nil)
        cell.setup(transferView: nil, isAlarmActive: false, onAlarm: {}, onStops: {})
        let alarm = try XCTUnwrap(descendants(of: cell).first { $0.accessibilityIdentifier == "shuttle.expand.alarm" } as? UIButton)
        XCTAssertEqual(alarm.configuration?.background.cornerRadius, 22)
        XCTAssertEqual(alarm.configuration?.baseBackgroundColor, SettingsStyle.Color.tonalFill)
        let panel = try XCTUnwrap(alarm.superview?.superview?.superview)
        XCTAssertEqual(panel.backgroundColor, SettingsStyle.Color.background)
        XCTAssertEqual(ShuttleExpandedTransferCellView.preferredHeight(transferView: nil), 14 + 44 + 12 + 12)
    }

    func testCompactTransferRowShowsPlusMinutesWithoutWalkSubtraction() throws {
        var entry = transferEntry(minutes: 3, stops: 2, source: .realtime, clockTime: nil)
        entry.plusMinutes = 12
        let view = ShuttleCompactTransferRowView(row: transferRow(timeline: [entry]))
        let plus = String(format: String(localized: "shuttle.route.plus.%lld"), locale: Locale.current, 12)
        XCTAssertTrue(visibleTexts(view).contains(plus))
        XCTAssertTrue(try XCTUnwrap(view.accessibilityLabel).contains(plus))
    }

    func testCompactBusTransferRowFallsBackToFirstLogArrival() throws {
        let first = transferEntry(
            minutes: nil, stops: nil, source: .arrivalLog,
            clockTime: Foundation.Date(timeIntervalSince1970: 1_794_456_000)
        )
        let second = transferEntry(
            minutes: nil, stops: nil, source: .arrivalLog,
            clockTime: Foundation.Date(timeIntervalSince1970: 1_794_456_600)
        )
        let view = ShuttleCompactTransferRowView(row: transferRow(timeline: [first, second]))
        let texts = visibleTexts(view)
        XCTAssertTrue(texts.contains(try XCTUnwrap(first.scheduledArrivalText)))
        XCTAssertFalse(texts.contains(try XCTUnwrap(second.scheduledArrivalText)))
    }

    func testCompactBusTransferRowHandlesEmptyTimeline() throws {
        let view = ShuttleCompactTransferRowView(row: transferRow(timeline: []))
        XCTAssertTrue(try XCTUnwrap(view.accessibilityLabel).hasPrefix("50"))
        XCTAssertEqual(ShuttleCompactTransferRowView.rowHeight, 44)
    }

    func testCompactSubwayTransferRowUsesShortBadgeAndDestinationTitle() throws {
        let entry = transferEntry(minutes: 4, stops: 2, source: .realtime, clockTime: nil)
        let row = TransferRow(
            name: "Line 4", targetName: "Station", color: .systemBlue, vehicleType: .subway, timeline: [entry], shortName: "4"
        )
        let view = ShuttleCompactTransferRowView(row: row)
        let texts = visibleTexts(view)
        XCTAssertTrue(texts.contains("4"))
        let title = String(format: String(localized: "shuttle.transfer.subway.title.%@"), locale: Locale.current, "Terminal")
        XCTAssertTrue(texts.contains(title))
        let badge = try XCTUnwrap(descendants(of: view).first { $0.accessibilityIdentifier == "shuttle.transfer.badge" }?.superview)
        view.frame = CGRect(x: 0, y: 0, width: 320, height: ShuttleCompactTransferRowView.rowHeight)
        view.layoutIfNeeded()
        XCTAssertEqual(badge.bounds.size, ShuttleCompactTransferRowView.badgeSize)
    }

    func testTransferBadgeTextColorFollowsLuminance() {
        let traits = UITraitCollection(userInterfaceStyle: .light)
        let seohae = UIColor(red: 0x8F / 255, green: 0xC2 / 255, blue: 0x1F / 255, alpha: 1)
        let line4 = UIColor(red: 0, green: 0xA4 / 255, blue: 0xE3 / 255, alpha: 1)
        XCTAssertNotEqual(ShuttleCompactTransferRowView.badgeTextColor(on: seohae).resolvedColor(with: traits), .white)
        XCTAssertEqual(ShuttleCompactTransferRowView.badgeTextColor(on: line4).resolvedColor(with: traits), .white)
    }

    func testTransferConnectorShowsOnlyForSecondLegs() throws {
        let entry = transferEntry(minutes: 4, stops: nil, source: .realtime, clockTime: nil)
        let plain = TransferRow(name: "4", targetName: "Station", color: .systemBlue, vehicleType: .subway, timeline: [entry])
        XCTAssertNil(ShuttleTransferConnectorView(row: plain))
        let choji = TransferRow(
            name: "Seohae", targetName: "Station", color: .systemGreen, vehicleType: .subway, timeline: [entry],
            connectorTitle: "Choji", connectorTravelMinutes: 8
        )
        let connector = try XCTUnwrap(ShuttleTransferConnectorView(row: choji))
        XCTAssertTrue(visibleTexts(connector).contains(
            String(format: String(localized: "shuttle.transfer.middle.%@.%lld"), locale: Locale.current, "Choji", 8)
        ))
        XCTAssertEqual(
            ShuttleCompactTransferRowView.inlineHeight(rows: [plain, choji]),
            ShuttleCompactTransferRowView.rowHeight * 2 + ShuttleTransferConnectorView.height + ShuttleCompactTransferRowView.rowSpacing * 2
        )
    }

    private func transferEntry(
        minutes: Int?,
        stops: Int?,
        source: TransferTimelineSource,
        clockTime: Foundation.Date?
    ) -> TransferTimelineEntry {
        TransferTimelineEntry(
            destination: "Terminal",
            minutes: minutes,
            stops: stops,
            locationLabel: nil,
            direction: -1,
            source: source,
            clockTime: clockTime,
            waitingMinutes: nil
        )
    }

    private func transferRow(timeline: [TransferTimelineEntry]) -> TransferRow {
        TransferRow(name: "50", targetName: "Terminal", color: .systemGreen, vehicleType: .bus, timeline: timeline)
    }

    private func minuteText(_ minutes: Int) -> String {
        String(format: String(localized: "home.minutes"), locale: Locale.current, minutes)
    }

    private func visibleTexts(_ view: UIView) -> [String] {
        descendants(of: view)
            .compactMap { $0 as? UILabel }
            .filter { !$0.isHidden }
            .compactMap(\.text)
            .filter { !$0.isEmpty }
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
