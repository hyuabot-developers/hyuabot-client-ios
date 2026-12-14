//
//  BusComponentTests.swift
//  hyuabotTests
//
import MapKit
import UIKit
import XCTest
@testable import hyuabot

final class BusComponentTests: XCTestCase {
    /// Android BusStopSheet: "정류장 정보" with an X close button, a static 184 map, and no stop-name label or
    /// "노선별 첫차·막차" section header (the old iOS layout asserted the opposite).
    @MainActor
    func testStopSheetKeepsMapStaticAndHeaderAligned() throws {
        let controller = BusStopInfoVC(input: [])
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 320, height: 640)
        controller.view.layoutIfNeeded()
        let views = descendants(of: controller.view)
        let map = try XCTUnwrap(views.compactMap { $0 as? MKMapView }.first)
        XCTAssertFalse(map.isScrollEnabled)
        XCTAssertFalse(map.isZoomEnabled)
        XCTAssertFalse(map.isRotateEnabled)
        XCTAssertFalse(map.isPitchEnabled)
        XCTAssertFalse(map.isUserInteractionEnabled)
        XCTAssertEqual(map.bounds.height, 184, accuracy: 0.5)
        let close = try XCTUnwrap(views.first { $0.accessibilityIdentifier == "bus.stop.close" })
        XCTAssertEqual(close.bounds.size, CGSize(width: 48, height: 48))
        XCTAssertFalse(controller.isModalInPresentation)
        XCTAssertFalse(views.contains { $0.accessibilityIdentifier == "bus.stop.name" })
        XCTAssertFalse(allLabels(in: controller.view).contains {
            $0.text == String(localized: "bus.stop.route_first_last")
        })
        let title = try XCTUnwrap(allLabels(in: controller.view).first { $0.accessibilityIdentifier == "bus.stop.title" })
        XCTAssertEqual(title.text, String(localized: "bus.c.stop_info_title"))
        for element in [map, title] {
            XCTAssertEqual(element.convert(element.bounds, to: controller.view).minX, 20, accuracy: 0.5)
        }
    }

    /// Android RouteRunningCard: a badge header, then divided "%s 방면" rows with "HH:mm – HH:mm" at the trailing edge.
    @MainActor
    func testStopRouteTimesStayAtTrailingEdgeWithLongDestinations() throws {
        let card = BusStopRouteCardView()
        card.configure(route: "3100N", directions: [
            BusStopRouteDirection(terminal: "아주 긴 이름의 종점 정류장 아주 긴 이름", first: "05:00", last: "23:59"),
            BusStopRouteDirection(terminal: "새솔고", first: "06:40", last: "00:40")
        ])
        card.frame = CGRect(x: 0, y: 0, width: 280, height: 200)
        card.layoutIfNeeded()
        let badge = try XCTUnwrap(descendants(of: card).compactMap { $0 as? BusRouteBadgeView }.first)
        let badgeFrame = badge.convert(badge.bounds, to: card)
        XCTAssertEqual(badgeFrame.minX, 16, accuracy: 0.5)
        XCTAssertEqual(badge.bounds.height, 22, accuracy: 0.5)
        let times = allLabels(in: card).filter { $0.text?.contains(" – ") == true }
        let destinations = allLabels(in: card).filter { $0.text?.hasSuffix(" 방면") == true }
        XCTAssertEqual(times.count, 2)
        XCTAssertEqual(destinations.count, 2)
        XCTAssertEqual(times.first?.text, "05:00 – 23:59")
        for time in times {
            XCTAssertEqual(time.convert(time.bounds, to: card).maxX, 264, accuracy: 0.5)
            XCTAssertGreaterThanOrEqual(time.bounds.width, time.intrinsicContentSize.width)
        }
        for destination in destinations {
            let frame = destination.convert(destination.bounds, to: card)
            XCTAssertEqual(frame.minX, 16, accuracy: 0.5)
            XCTAssertGreaterThan(frame.minY, badgeFrame.maxY)
            XCTAssertEqual(destination.numberOfLines, 1)
        }
    }

    @MainActor
    func testSettingsPillFitsNarrowHeaderAndForwardsTap() throws {
        let view = BusRealtimeContentView()
        view.frame = CGRect(x: 0, y: 0, width: 320, height: 640)
        view.layoutIfNeeded()
        let button = view.settingsButton
        // The pill lives in the navigation bar, so host it the way a bar item would.
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        host.addSubview(button)
        let size = button.intrinsicContentSize
        button.frame = CGRect(x: 320 - size.width - 16, y: 0, width: size.width, height: size.height)
        host.layoutIfNeeded()
        let label = try XCTUnwrap(allLabels(in: button).first)
        let capsule = try XCTUnwrap(button.subviews.first { $0.layer.cornerRadius == 18 })
        XCTAssertEqual(button.accessibilityIdentifier, "bus.settings")
        XCTAssertEqual(button.bounds.height, 44, accuracy: 0.5)
        XCTAssertEqual(capsule.bounds.height, 36, accuracy: 0.5)
        XCTAssertGreaterThan(button.bounds.width, 44)
        XCTAssertEqual(label.bounds.width, label.intrinsicContentSize.width, accuracy: 0.5)
        var didTap = false
        view.onSettingsTap = { didTap = true }
        button.sendActions(for: .touchUpInside)
        XCTAssertTrue(didTap)
    }

    @MainActor
    func testTimetableHeaderBadgesKeepIntrinsicSize() {
        for routes in [["10-1"], ["3100", "3101", "3100N"]] {
            let header = BusTimetableHeaderView()
            header.configure(BusTimetableHeaderContent(
                routeNames: routes, stopName: "한양대 정문", days: [.weekdays], selectedDay: .weekdays,
                dayCounts: [3], filter: nil, state: .list(hiddenPastCount: 0)
            ))
            header.frame = CGRect(x: 0, y: 0, width: 320, height: header.fittingHeight(width: 320))
            header.layoutIfNeeded()
            let badges = descendants(of: header).compactMap { $0 as? BusRouteBadgeView }
            XCTAssertEqual(badges.count, routes.count)
            for badge in badges {
                XCTAssertEqual(badge.bounds.width, badge.intrinsicContentSize.width, accuracy: 1)
                XCTAssertEqual(badge.bounds.height, badge.intrinsicContentSize.height, accuracy: 1)
            }
        }
    }

    /// Android BusTimetableScreen HourBlock: "6시" in a 44 column, minute cells "%02d" over the route in a 4-column
    /// grid, the next bus filled with the route hero colour. (Replaces the old one-row-per-departure list and the
    /// "기점 출발 기준" footnote, which Android does not show.)
    @MainActor
    func testTimetableHourBlockShowsMinuteGrid() throws {
        let cell = BusTimetableHourBlockCell(style: .default, reuseIdentifier: BusTimetableHourBlockCell.reuseIdentifier)
        let rows: [BusTimetableRowModel] = [0, 10, 20, 30, 40].enumerated().map { index, minute in
            BusTimetableRowModel(
                entry: BusTimetableEntry(route: "3102", minutes: 6 * 60 + minute, isFirst: index == 0, isLast: false),
                state: index == 0 ? .past : (index == 1 ? .next(minutesUntil: 5) : .upcoming)
            )
        }
        cell.configure(
            BusTimetableHourGroup(hour: 6, rows: rows), theme: SettingsStyle.Android.busRed, stopID: 216_000_379,
            showsDivider: false, topGap: 16
        )
        cell.frame = CGRect(x: 0, y: 0, width: 390, height: 400)
        cell.layoutIfNeeded()
        let labels = allLabels(in: cell).compactMap { $0.attributedText?.string }
        XCTAssertTrue(labels.contains("6시"))
        XCTAssertTrue(labels.contains("00"))
        XCTAssertTrue(labels.contains("40"))
        let cells = descendants(of: cell).compactMap { $0 as? BusTimetableMinuteCell }
        XCTAssertEqual(cells.count, 5)
        // 4 columns, then a second line.
        XCTAssertEqual(cells[0].convert(cells[0].bounds, to: cell).minY, cells[3].convert(cells[3].bounds, to: cell).minY, accuracy: 0.5)
        XCTAssertGreaterThan(cells[4].convert(cells[4].bounds, to: cell).minY, cells[0].convert(cells[0].bounds, to: cell).maxY)
        XCTAssertGreaterThanOrEqual(cells[0].bounds.height, 52)
        XCTAssertEqual(cells[1].accessibilityIdentifier, "bus.timetable.next")
        XCTAssertEqual(cells[1].accessibilityLabel, "06:10 3102번, 다음 버스 5분 후")
        XCTAssertEqual(cells[0].accessibilityLabel, "06:00 3102번, 지난 버스, 첫차")
    }

    @MainActor
    func testDepartureLogCellResetsHighlightWhenReused() {
        let cell = BusLogCell(style: .default, reuseIdentifier: BusLogCell.reuseIdentifier)
        cell.configure(BusDepartureLogRowModel(time: "15:00", isPast: false, isNext: true))
        XCTAssertEqual(cell.accessibilityIdentifier, "bus.log.next")
        XCTAssertTrue(cell.accessibilityLabel?.contains("15:00") == true)
        cell.configure(BusDepartureLogRowModel(time: "14:30", isPast: true, isNext: false))
        XCTAssertEqual(cell.accessibilityLabel, "14:30")
        XCTAssertEqual(cell.accessibilityIdentifier, "bus.log.time")
        XCTAssertEqual(allLabels(in: cell).first?.backgroundColor, .clear)
    }

    @MainActor
    func testDepartureLogSheetKeepsBadgesCompactAtNarrowWidth() throws {
        let controller = BusLogVC(stopID: 1, routes: [], routeNames: ["10-1", "3102"], stopName: "한양대")
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 320, height: 640)
        controller.view.layoutIfNeeded()
        let badges = descendants(of: controller.view).compactMap { $0 as? BusRouteBadgeView }
        XCTAssertEqual(badges.count, 2)
        XCTAssertTrue(badges.allSatisfy { $0.bounds.width < 70 && $0.bounds.width > 0 })
        let tables = descendants(of: controller.view).compactMap { $0 as? UITableView }
        XCTAssertEqual(tables.count, 3)
        XCTAssertTrue(tables.allSatisfy { !$0.isScrollEnabled })
        XCTAssertTrue(descendants(of: controller.view).contains { $0.accessibilityIdentifier == "bus.log.expand" })
        // Android BusSheet: "출발 기록" with an X close button.
        let title = try XCTUnwrap(allLabels(in: controller.view).first { $0.accessibilityIdentifier == "bus.log.title" })
        XCTAssertEqual(title.text, String(localized: "bus.c.log_sheet_title"))
        XCTAssertTrue(descendants(of: controller.view).contains { $0.accessibilityIdentifier == "bus.log.close" })
    }

    func testArrivalRowLayout() {
        let row = BusArrivalRowView()
        row.configure(realtimeModel(isLowFloor: true), showsSeparator: false)
        row.setNeedsLayout()
        row.layoutIfNeeded()
        let size = row.systemLayoutSizeFitting(CGSize(width: 343, height: UIView.layoutFittingCompressedSize.height))
        // User feedback: 10 + 22 + 1 + 16 + 10 (was a 64 minimum).
        XCTAssertEqual(size.height, 59, accuracy: 1)
        XCTAssertFalse(allLabels(in: row).contains { $0.text == String(localized: "bus.realtime.low.floor") })
    }

    func testSectionCardLoadingLayout() {
        let card = BusSectionCardView()
        card.configure(BusSectionContent(routeNames: [], stopName: "", rows: [], isLoading: true))
        card.setNeedsLayout()
        card.layoutIfNeeded()
        let size = card.systemLayoutSizeFitting(CGSize(width: 343, height: UIView.layoutFittingCompressedSize.height))
        // Android BusCardHeader is min 56 (was 48 on iOS).
        // Skeleton rows follow the arrival-row height (59, was 64).
        XCTAssertEqual(size.height, 56 + 3 * 59 + 44, accuracy: 1)
    }

    /// Android BusArrivalRowItem shows the route number as plain text in the theme colour, not a badge.
    func testRowsShowRouteNumberTextOnEveryTab() throws {
        for routes in [["10-1"], ["3102"], ["3100", "3101", "3100N"], ["7070", "9090"], ["50"]] {
            let card = BusSectionCardView()
            card.configure(BusSectionContent(
                routeNames: routes, stopName: String(localized: "bus.stop.main_gate"),
                rows: [BusArrivalRowModel(route: routes[0], isRealtime: true, primary: .stopsBefore(123),
                                          remaining: .minutes(69), seats: .unknown, isLowFloor: false,
                                          destinationArrival: nil)], isLoading: false
            ))
            card.frame = CGRect(x: 0, y: 0, width: 320, height: 180)
            card.layoutIfNeeded()
            XCTAssertTrue(descendants(of: card).compactMap { $0 as? BusRouteBadgeView }.isEmpty)
            let row = try XCTUnwrap(descendants(of: card).compactMap { $0 as? BusArrivalRowView }.first)
            let route = try XCTUnwrap(allLabels(in: row).first { $0.text == routes[0] })
            let theme = SettingsStyle.Android.busTheme(routeName: routes[0])
            XCTAssertEqual(route.attributedText?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor, theme.text)
            XCTAssertEqual(route.convert(route.bounds, to: row).minX, 16, accuracy: 0.5)
            XCTAssertEqual(card.stopInfoButton.bounds.size, CGSize(width: 48, height: 48))
        }
    }

    func testArrivalRowRendersMinutesOverAnHour() {
        let row = BusArrivalRowView()
        let model = BusArrivalRowModel(route: "10-1", isRealtime: false, primary: .waitingAtOrigin,
                                       remaining: .minutes(69), seats: .unknown, isLowFloor: false,
                                       destinationArrival: nil)
        row.configure(model, showsSeparator: false)
        XCTAssertTrue(row.accessibilityLabel?.contains("69분") == true)
        // Not "1시간 9분". (Timetable rows now end with Android's "시간표 기준", so match the hour form only.)
        XCTAssertFalse(row.accessibilityLabel?.contains("1시간") == true)
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }

    func testTimetableLayoutMetrics() {
        XCTAssertEqual(BusTimetableHourBlockCell.cellMinHeight, 52)
        XCTAssertEqual(BusTimetableHourBlockCell.gridSpacing, 6)
        XCTAssertEqual(BusTimetableHourBlockCell.hourColumnWidth, 44)
    }

    func testArrivalRowRendersKoreanETA() {
        let row = BusArrivalRowView()
        row.configure(realtimeModel(isLowFloor: false), showsSeparator: false)
        XCTAssertTrue(row.accessibilityLabel?.contains("상록수역 14:30 도착") == true)
        XCTAssertTrue(row.accessibilityLabel?.contains("잔여 3석") == true)
        XCTAssertTrue(row.accessibilityLabel?.contains("7분") == true)
        XCTAssertTrue(row.accessibilityLabel?.contains("3정류장 전") == true)
        XCTAssertFalse(row.accessibilityLabel?.contains("bus.realtime") == true)
        XCTAssertFalse(row.accessibilityLabel?.contains("bus.c.") == true)
    }

    func testTimetableEmptyStateRendersKoreanText() {
        XCTAssertEqual(
            BusTimetableHeaderState.noService(dayName: "토요일"),
            .empty(title: "토요일에는 운행하지 않아요", detail: "다른 요일 탭에서 확인하세요")
        )
        if case let .empty(title, _) = BusTimetableHeaderState.noData(route: "3100N") {
            XCTAssertEqual(title, "3100N번은 시간표가 제공되지 않아요")
        } else {
            XCTFail("Expected no data empty state")
        }

        let header = BusTimetableHeaderView()
        header.configure(BusTimetableHeaderContent(
            routeNames: [], stopName: "", days: [.weekdays], selectedDay: .weekdays,
            dayCounts: [0], filter: nil, state: .noService(dayName: "토요일")
        ))
        XCTAssertTrue(allLabels(in: header).contains { ($0.text ?? $0.attributedText?.string) == "토요일에는 운행하지 않아요" })
    }

    @MainActor
    func testTimetablePublishEndsLoading() {
        let data = BusTimetableData.shared
        data.isLoading.accept(true)
        data.publish([])
        XCTAssertEqual(data.isLoading.value, false)
        XCTAssertTrue(data.timetable.value.isEmpty)

        data.isLoading.accept(true)
        let item = BusTimetableItem(route: "3100N", weekdays: "weekdays", time: Date())
        data.publish([item])
        XCTAssertEqual(data.isLoading.value, false)
        XCTAssertEqual(data.timetable.value.count, 1)
        data.publish([])
    }

    private func realtimeModel(isLowFloor: Bool) -> BusArrivalRowModel {
        BusArrivalRowModel(
            route: "3102", isRealtime: true, primary: .stopsBefore(3), remaining: .minutes(7),
            seats: .available(3), isLowFloor: isLowFloor, destinationArrival: "14:30", destinationName: "상록수역"
        )
    }

    private func allLabels(in view: UIView) -> [UILabel] {
        (view as? UILabel).map { [$0] } ?? view.subviews.flatMap { allLabels(in: $0) }
    }
}

extension BusComponentTests {
    @MainActor
    func testTimetableNavigationShowsTitleOnlyAfterScrolling() {
        let controller = BusTimetableVC(stopID: 1, routes: [1, 2], routeNames: ["10-1", "50"], stopName: "Stop")
        let parent = UIViewController()
        parent.navigationItem.backButtonTitle = String(localized: "tabbar.bus")
        parent.navigationItem.backButtonDisplayMode = .minimal
        let navigation = UINavigationController(rootViewController: parent)
        navigation.pushViewController(controller, animated: false)
        controller.loadViewIfNeeded()
        controller.viewWillAppear(false)
        XCTAssertFalse(navigation.isNavigationBarHidden)
        XCTAssertEqual(navigation.viewControllers.count, 2)
        XCTAssertEqual(parent.navigationItem.backButtonDisplayMode, .minimal)
        XCTAssertFalse(descendants(of: controller.view).contains { $0 is SubwayCompactBarView })
        XCTAssertEqual(controller.navigationItem.title, "Stop")
        XCTAssertNil(controller.navigationItem.titleView)
        XCTAssertNil(controller.navigationItem.leftBarButtonItem)
        for appearance in [controller.navigationItem.standardAppearance, controller.navigationItem.compactAppearance] {
            let color = appearance?.titleTextAttributes[.foregroundColor] as? UIColor
            XCTAssertEqual(color, SettingsStyle.Color.text)
        }
        let edges = [
            controller.navigationItem.scrollEdgeAppearance,
            controller.navigationItem.compactScrollEdgeAppearance
        ]
        for appearance in edges {
            XCTAssertEqual(appearance?.titleTextAttributes[.foregroundColor] as? UIColor, .clear)
            XCTAssertNil(appearance?.backgroundEffect)
        }
    }

    @MainActor
    func testStopRouteCardWithoutTimesShowsNoTimetableLine() throws {
        let card = BusStopRouteCardView()
        card.configure(route: "10-1", directions: [])
        card.frame = CGRect(x: 0, y: 0, width: 320, height: 120)
        card.layoutIfNeeded()
        XCTAssertTrue(allLabels(in: card).contains { $0.text == String(localized: "bus.c.stop_no_timetable") })
        let badge = try XCTUnwrap(descendants(of: card).compactMap { $0 as? BusRouteBadgeView }.first)
        XCTAssertEqual(badge.bounds.width, badge.intrinsicContentSize.width, accuracy: 0.5)
        XCTAssertEqual(badge.backgroundColor, SettingsStyle.Android.busBadgeGreen)
    }
}

extension BusComponentTests {
    /// Android BusCardHeader: stop name 17 over "%s 방면", a primary info icon, and no divider under the header.
    func testSectionHeaderShowsDirectionSubtitle() throws {
        let card = BusSectionCardView()
        card.configure(BusSectionContent(
            routeNames: ["10-1"], stopName: String(localized: "bus.stop.main_gate"),
            rows: [
                BusArrivalRowModel(route: "10-1", isRealtime: true, primary: .stopsBefore(3),
                                   remaining: .minutes(5), seats: .unknown, isLowFloor: false,
                                   destinationArrival: nil)
            ], isLoading: false, direction: "상록수역"
        ))
        card.frame = CGRect(x: 0, y: 0, width: 375, height: 200)
        card.layoutIfNeeded()
        let subtitle = try XCTUnwrap(allLabels(in: card).first { $0.text == "상록수역 방면" })
        XCTAssertFalse(subtitle.isHidden)
        XCTAssertEqual(card.stopInfoButton.tintColor, SettingsStyle.Color.accent)
        XCTAssertTrue(allLabels(in: card).contains { $0.text == String(localized: "bus.c.card_timetable") })
        XCTAssertTrue(allLabels(in: card).contains { $0.text == String(localized: "bus.c.card_log") })
        // The only bare image is the trailing chevron of a tappable realtime row.
        XCTAssertFalse(descendants(of: card).contains {
            $0 is UIImageView && !($0.superview is UIButton) && $0.accessibilityIdentifier != "bus.arrival.chevron"
        })
    }

    /// Android rowSubtitle: realtime rows read "2전 · 22석 · 15:05 도착"; timetable-based rows only the arrival time.
    @MainActor
    func testArrivalRowSubtitleFollowsAndroid() throws {
        let realtime = BusArrivalRowModel(route: "3102", isRealtime: true, primary: .stopsBefore(2),
                                          remaining: .minutes(4), seats: .available(22), isLowFloor: false,
                                          destinationArrival: "15:05")
        XCTAssertEqual(BusArrivalRowView.subtitle(realtime).string, "2전 · 22석 · 15:05 도착")
        let timetable = BusArrivalRowModel(route: "10-1", isRealtime: false, primary: .waitingAtOrigin,
                                           remaining: .minutes(28), seats: .unknown, isLowFloor: false,
                                           destinationArrival: "22:33")
        XCTAssertEqual(BusArrivalRowView.subtitle(timetable).string, "22:33 도착")
        var named = realtime
        named.destinationName = "상록수역"
        XCTAssertEqual(BusArrivalRowView.subtitle(named).string, "2전 · 22석 · 상록수역 15:05 도착")
        let full = BusArrivalRowModel(route: "3102", isRealtime: true, primary: .stopsBefore(5),
                                      remaining: .minutes(9), seats: .full, isLowFloor: false,
                                      destinationArrival: nil)
        let fullText = BusArrivalRowView.subtitle(full)
        XCTAssertEqual(fullText.string, "5전 · 0석")
        let zero = (fullText.string as NSString).range(of: "0석")
        XCTAssertEqual(fullText.attribute(.foregroundColor, at: zero.location, effectiveRange: nil) as? UIColor,
                       SettingsStyle.Android.error)

        let row = BusArrivalRowView()
        row.configure(timetable, showsSeparator: false)
        row.frame = CGRect(x: 0, y: 0, width: 375, height: 64)
        row.layoutIfNeeded()
        let subtitle = try XCTUnwrap(allLabels(in: row).first { $0.text == "22:33 도착" })
        let minutes = try XCTUnwrap(allLabels(in: row).first { $0.text == BusDisplayLogic.remainingText(.minutes(28)) })
        XCTAssertGreaterThan(subtitle.convert(subtitle.bounds, to: row).minY, minutes.convert(minutes.bounds, to: row).maxY)
        XCTAssertEqual(subtitle.convert(subtitle.bounds, to: row).maxX, minutes.convert(minutes.bounds, to: row).maxX, accuracy: 1)
        XCTAssertEqual(minutes.attributedText?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor,
                       SettingsStyle.Color.secondaryText)
    }

    @MainActor
    func testSoonRowUsesAccentText() throws {
        let row = BusArrivalRowView()
        row.configure(BusArrivalRowModel(route: "62", isRealtime: true, primary: .stopsBefore(1), remaining: .soon,
                                         seats: .unknown, isLowFloor: false, destinationArrival: nil), showsSeparator: true)
        let soon = try XCTUnwrap(allLabels(in: row).first { $0.text == String(localized: "bus.c.soon_arrival") })
        XCTAssertEqual(soon.attributedText?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor,
                       SettingsStyle.Android.accentText)
    }

    /// A failed refetch shows the error block only while nothing loaded covers the current cards; it never turns
    /// empty cards into "no service".
    func testTopStateShowsErrorOnlyWithoutDataForCurrentCards() {
        let entry = BusHeroEntry(stopID: 1, row: BusArrivalRowModel(
            route: "62", isRealtime: true, primary: .stopsBefore(1), remaining: .minutes(3),
            seats: .unknown, isLowFloor: false, destinationArrival: nil, minutes: 3))
        XCTAssertEqual(BusRealtimeTopState.resolve(lastRequestFailed: true, hasData: false, isLoading: false, hero: []), .failed)
        XCTAssertEqual(BusRealtimeTopState.resolve(lastRequestFailed: true, hasData: false, isLoading: true, hero: []), .failed)
        XCTAssertEqual(BusRealtimeTopState.resolve(lastRequestFailed: true, hasData: true, isLoading: false, hero: [entry]), .hero([entry]))
        XCTAssertEqual(BusRealtimeTopState.resolve(lastRequestFailed: false, hasData: false, isLoading: true, hero: []), .loading)
        XCTAssertEqual(BusRealtimeTopState.resolve(lastRequestFailed: false, hasData: true, isLoading: false, hero: []), .noService)
    }

    func testTopStateDataCoverageFollowsTheCurrentCards() {
        let city = BusRealtimeSectionSpec(stopID: 10, routes: [1, 2], routeNames: ["1", "2"], stopName: "A")
        let seoul = BusRealtimeSectionSpec(stopID: 20, routes: [3], routeNames: ["3"], stopName: "B")
        let loaded: Set<BusRouteStop> = [.init(route: 1, stop: 10), .init(route: 2, stop: 10)]
        XCTAssertTrue(BusRealtimeTopState.hasData(for: [city], loaded: loaded))
        // The stops changed (new location group): the old response does not cover the new cards.
        XCTAssertFalse(BusRealtimeTopState.hasData(for: [city, seoul], loaded: loaded))
        XCTAssertFalse(BusRealtimeTopState.hasData(for: [city], loaded: []))
    }

    @MainActor
    func testHeroShowsShortNameMinutesAndBadgeLine() throws {
        let hero = BusHeroView()
        hero.configure([
            BusHeroEntry(stopID: 216_000_379, row: BusArrivalRowModel(
                route: "3102", isRealtime: true, primary: .stopsBefore(2), remaining: .minutes(4),
                seats: .available(22), isLowFloor: false, destinationArrival: "15:05", minutes: 4)),
            BusHeroEntry(stopID: 216_000_719, row: BusArrivalRowModel(
                route: "3101", isRealtime: true, primary: .stopsBefore(7), remaining: .minutes(10),
                seats: .full, isLowFloor: false, destinationArrival: nil, minutes: 10))
        ])
        hero.frame = CGRect(x: 0, y: 0, width: 350, height: 160)
        hero.layoutIfNeeded()
        let texts = allLabels(in: hero).compactMap { $0.attributedText?.string ?? $0.text }
        XCTAssertTrue(texts.contains(String(localized: "home.bus.stop.convention.short")))
        XCTAssertTrue(texts.contains("4" + String(localized: "bus.c.minutes_unit")))
        XCTAssertTrue(texts.contains("2전 · 22석"))
        // A full bus and the arrival time never show in the hero.
        XCTAssertTrue(texts.contains("7전"))
        XCTAssertFalse(texts.contains { $0.contains("15:05") || $0.contains("0석") })
        XCTAssertEqual(hero.backgroundColor, SettingsStyle.Android.busRed.hero)
        XCTAssertTrue(hero.isAccessibilityElement)
    }

    @MainActor
    func testCapsuleSegmentKeepsIdentifiersAndFollowsTone() throws {
        let segment = HYUCapsuleSegmentView(buttonIdentifierPrefix: "viewpager.tab", tone: SettingsStyle.Android.busGreenTone)
        segment.configure(items: ["A", "B", "C"].map { .init(title: $0) }, selected: 0)
        segment.frame = CGRect(x: 0, y: 0, width: 350, height: 42)
        segment.layoutIfNeeded()
        XCTAssertEqual(segment.button(at: 2)?.accessibilityIdentifier, "viewpager.tab.2")
        XCTAssertEqual(segment.layer.cornerRadius, 21, accuracy: 0.5)
        XCTAssertEqual(segment.backgroundColor, SettingsStyle.Android.busGreenTone.track)
        XCTAssertEqual(segment.button(at: 0)?.backgroundColor, SettingsStyle.Android.busGreenTone.selected)
        segment.tone = SettingsStyle.Android.busRedTone
        XCTAssertEqual(segment.button(at: 0)?.backgroundColor, SettingsStyle.Android.busRedTone.selected)
        var selected: Int?
        segment.onSelect = { selected = $0 }
        (segment.button(at: 1) as? UIButton)?.sendActions(for: .touchUpInside)
        XCTAssertEqual(selected, 1)
        XCTAssertTrue(segment.button(at: 1)?.accessibilityTraits.contains(.selected) == true)
    }
}

final class BusRealtimeNavigationTests: XCTestCase {
    @MainActor
    func testRealtimeScreenShowsChevronOnlyBackOnPushedScreens() {
        let controller = BusRealtimeVC()
        controller.loadViewIfNeeded()
        XCTAssertEqual(controller.navigationItem.backButtonTitle, String(localized: "tabbar.bus"))
        XCTAssertEqual(controller.navigationItem.backButtonDisplayMode, .minimal)
    }
}
