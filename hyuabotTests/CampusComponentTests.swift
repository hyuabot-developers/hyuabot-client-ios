//
//  CampusComponentTests.swift
//  hyuabot
//

@testable import hyuabot
import XCTest

@MainActor
final class CampusComponentTests: XCTestCase {
    private func makeCampus(_ state: CampusScreenState) -> CampusVC {
        let vc = CampusVC(autoLoad: false)
        vc.loadViewIfNeeded()
        vc.apply(state)
        vc.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        vc.view.layoutIfNeeded()
        return vc
    }

    private func views(withIdentifier id: String, in root: UIView) -> [UIView] {
        (root.accessibilityIdentifier == id ? [root] : []) + root.subviews.flatMap { views(withIdentifier: id, in: $0) }
    }

    /// Android CampusScreen.kt: map, reading room, contacts and a 4th tile in one row of four.
    /// The 4th tile is the commuter bus when a commuter campus has events, else the calendar.
    func testCampusToolsKeepIdentifiersAndOrder() {
        let vc = makeCampus(CampusDebugFixture.commuter)
        let ids = ["map", "reading_room", "contact", "commuter_bus"]
        let frames = ids.map { id -> CGRect in
            let view = findView(withIdentifier: "campus.tool." + id, in: vc.view)
            XCTAssertTrue(view is CampusToolTileControl, id)
            return view.map { $0.convert($0.bounds, to: vc.view) } ?? .zero
        }
        for index in 1 ..< frames.count {
            XCTAssertEqual(frames[index].minY, frames[0].minY, accuracy: 0.5)
            XCTAssertLessThan(frames[index - 1].maxX, frames[index].minX)
            XCTAssertEqual(frames[index].height, frames[0].height, accuracy: 0.5)
        }
        XCTAssertGreaterThanOrEqual(frames[0].height, 80)
        let seoul = makeCampus(CampusDebugFixture.seoul)
        XCTAssertTrue(findView(withIdentifier: "campus.tool.calendar", in: seoul.view) is CampusToolTileControl)
    }

    /// UI tests tap every `campus.tool.*`: each board keeps exactly one button per id (commuter only on ERICA).
    func testEveryBoardKeepsOneButtonPerIdentifier() {
        let boards = ["commuter", "departed", "seoul", "loading", "failed", "commuterOff"]
        for name in boards {
            guard let state = CampusDebugFixture.state(named: name) else { return XCTFail(name) }
            let vc = makeCampus(state)
            for id in ["map", "reading_room", "calendar", "contact", "setting", "inquiry", "donate", "commuter_bus"] {
                let found = views(withIdentifier: "campus.tool." + id, in: vc.view)
                if id == "commuter_bus", name == "seoul" || name == "loading" || name == "failed" {
                    XCTAssertLessThanOrEqual(found.count, 1, "\(name) \(id)")
                    continue
                }
                XCTAssertEqual(found.count, 1, "\(name) \(id)")
                XCTAssertTrue(found.first is UIControl, "\(name) \(id)")
                XCTAssertTrue(found.first?.accessibilityTraits.contains(.button) == true, "\(name) \(id)")
            }
        }
    }

    func testHeroFollowsBoardState() {
        XCTAssertNotNil(findView(withIdentifier: "campus.hero.commuter", in: makeCampus(CampusDebugFixture.commuter).view))
        XCTAssertNotNil(findView(withIdentifier: "campus.hero.events", in: makeCampus(CampusDebugFixture.seoul).view))
        XCTAssertNotNil(findView(withIdentifier: "campus.hero.loading", in: makeCampus(CampusDebugFixture.loading).view))
        XCTAssertNotNil(findView(withIdentifier: "campus.hero.error", in: makeCampus(CampusDebugFixture.failed).view))
    }

    func testDonateRowHasKakaoPayAccessibilityLabel() {
        let vc = makeCampus(CampusDebugFixture.commuter)
        XCTAssertEqual(findView(withIdentifier: "campus.tool.donate", in: vc.view)?.accessibilityLabel,
                       String(localized: "campus.c.donate_desc"))
    }

    func testCampusLogicPicksHeroAndEventCard() {
        let events = CampusLogic.upcomingEvents([
            CampusEventSource(id: 3, title: "c", categoryName: "", start: "2026-12-10", end: "2026-12-10"),
            CampusEventSource(id: 1, title: "a", categoryName: "", start: "2026-12-01", end: "2026-12-29"),
            CampusEventSource(id: 2, title: "b", categoryName: "", start: "2026-11-01", end: "2026-11-02"),
            CampusEventSource(id: 4, title: "d", categoryName: "", start: "2026-12-20", end: "2026-12-20"),
            CampusEventSource(id: 5, title: "e", categoryName: "", start: "2026-12-30", end: "2026-12-30")
        ], today: "2026-12-07")
        XCTAssertEqual(events.map(\.id), [1, 3, 4])
        XCTAssertEqual(events.map(\.badge), [.ongoing, .days(3), .days(13)])
        let hero = CampusLogic.hero(hasCommuter: true, commuterLoad: .ready, commuter: nil, events: events)
        XCTAssertEqual(hero, .events(first: events[0], rest: Array(events.dropFirst())))
        XCTAssertFalse(CampusLogic.showsEventCard(hero: hero, hasCommuter: true, events: events))
        XCTAssertTrue(CampusLogic.showsEventCard(hero: .loading, hasCommuter: true, events: events))
        XCTAssertEqual(CampusLogic.hero(hasCommuter: false, commuterLoad: .failed, commuter: nil, events: []), .none)
        XCTAssertEqual(CampusLogic.tools(hasEvents: true, hasCommuter: false).last, .calendar)
        XCTAssertEqual(CampusLogic.toolColumns(fontScale: 1.3), 2)
    }

    func testCommuterDestinationPushesEmptyScreen() {
        XCTAssertEqual(CampusDestination(rawValue: "commuter_bus"), .commuterBus)
        let nc = CampusNC()
        nc.loadViewIfNeeded()
        nc.open(.commuterBus, animated: false)
        let commuter = nc.topViewController
        XCTAssertTrue(commuter is CommuterBusVC)
        commuter?.loadViewIfNeeded()
        XCTAssertEqual(commuter?.title, String(localized: "campus.commuter.title"))
        XCTAssertEqual(commuter?.view.accessibilityIdentifier, "commuter.root")
    }

    func testFloatingTabBarMatchesDesignGeometry() throws {
        let bar = makeBar(selectedIndex: 4)
        XCTAssertEqual(FloatingTabBar.barHeight, 64)
        XCTAssertEqual(FloatingTabBar.sideInset, 16)
        XCTAssertEqual(FloatingTabBar.bottomInset, 16)
        XCTAssertEqual(FloatingTabBar.maxWidth, 480)
        XCTAssertEqual(bar.layer.cornerRadius, 32)
        XCTAssertEqual(bar.layer.borderWidth, 1)
        XCTAssertEqual(bar.accessibilityIdentifier, "tab.bar")
        let button = try XCTUnwrap(bar.button(at: 0))
        let frame = button.convert(button.bounds, to: bar)
        XCTAssertEqual(frame.minX, 5, accuracy: 0.5)
        XCTAssertEqual(frame.minY, 5, accuracy: 0.5)
        XCTAssertEqual(frame.height, 54, accuracy: 0.5)
        XCTAssertEqual(frame.width, (358 - 10) / 5, accuracy: 0.5)
        for index in 0..<5 { XCTAssertEqual(bar.button(at: index)?.layer.cornerRadius, 27) }
        XCTAssertEqual(bar.button(at: 3)?.accessibilityIdentifier, "tab.3")
    }

    func testFloatingTabBarSelectionStyle() {
        let bar = makeBar(selectedIndex: 4)
        XCTAssertEqual(bar.button(at: 4)?.backgroundColor, SettingsStyle.Color.tabSelectionFill)
        XCTAssertTrue(bar.button(at: 4)?.accessibilityTraits.contains(.selected) == true)
        XCTAssertTrue(bar.button(at: 0)?.backgroundColor == .clear || bar.button(at: 0)?.backgroundColor == nil)
        XCTAssertFalse(bar.button(at: 0)?.accessibilityTraits.contains(.selected) ?? true)
        bar.selectedIndex = 1
        XCTAssertTrue(bar.button(at: 1)?.accessibilityTraits.contains(.selected) == true)
        XCTAssertFalse(bar.button(at: 4)?.accessibilityTraits.contains(.selected) ?? true)
        var tapped: Int?
        bar.onSelect = { tapped = $0 }
        bar.button(at: 2)?.sendActions(for: .touchUpInside)
        XCTAssertEqual(tapped, 2)
    }

    func testRootVCHidesSystemTabBarAndSyncsSelection() {
        let root = RootVC()
        root.loadViewIfNeeded()
        XCTAssertTrue(root.floatingTabBar.superview === root.view)
        root.view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        root.view.layoutIfNeeded()
        XCTAssertEqual(root.floatingTabBar.frame.height, 64, accuracy: 0.5)
        XCTAssertEqual(root.floatingTabBar.frame.maxY, 874 - 16, accuracy: 0.5)
        if #available(iOS 18.0, *) { XCTAssertTrue(root.isTabBarHidden) } else { XCTAssertTrue(root.tabBar.isHidden) }
        let identifiers = (0..<5).compactMap { root.floatingTabBar.button(at: $0)?.accessibilityIdentifier }
        XCTAssertEqual(identifiers, ["tab.shuttle", "tab.bus", "tab.subway", "tab.cafeteria", "tab.campus"])
        root.selectedIndex = 3
        XCTAssertEqual(root.floatingTabBar.selectedIndex, 3)
        root.selectedViewController = root.campusNC
        XCTAssertEqual(root.floatingTabBar.selectedIndex, 4)
    }

    func testFloatingTabBarUpdateItemRefreshesMetadata() throws {
        let bar = makeBar(selectedIndex: 2)
        var tapped: Int?
        bar.onSelect = { tapped = $0 }
        let custom = UITabBarItem(title: "Custom", image: UIImage(systemName: "star"), tag: 0)
        custom.accessibilityIdentifier = "tab.custom"
        bar.updateItem(custom, at: 0)
        let button = try XCTUnwrap(bar.button(at: 0))
        XCTAssertEqual(button.accessibilityIdentifier, "tab.custom")
        XCTAssertEqual(button.accessibilityLabel, "Custom")
        XCTAssertEqual(button.largeContentTitle, "Custom")
        XCTAssertNotNil(button.largeContentImage)
        XCTAssertTrue(labels(in: button).contains { $0.attributedText?.string == "Custom" })
        XCTAssertNotNil(bar.button(at: 4))
        XCTAssertNil(bar.button(at: 5))
        XCTAssertEqual(bar.selectedIndex, 2)
        XCTAssertTrue(bar.button(at: 2)?.accessibilityTraits.contains(.selected) == true)
        XCTAssertNil(tapped)
        let shuttle = UITabBarItem(title: "Shuttle", image: UIImage(systemName: "bus"), tag: 0)
        shuttle.accessibilityIdentifier = "tab.shuttle"
        bar.updateItem(shuttle, at: 0)
        XCTAssertEqual(button.accessibilityIdentifier, "tab.shuttle")
        XCTAssertEqual(button.accessibilityLabel, "Shuttle")
        XCTAssertEqual(button.largeContentTitle, "Shuttle")
        XCTAssertNotNil(button.largeContentImage)
        XCTAssertTrue(labels(in: button).contains { $0.attributedText?.string == "Shuttle" })
        bar.updateItem(custom, at: 9)
        XCTAssertEqual(button.accessibilityLabel, "Shuttle")
    }

    func testRootVCRefreshesShuttleTabItem() {
        let root = RootVC()
        root.loadViewIfNeeded()
        root.selectedIndex = 2
        root.shuttleNC.tabBarItem.title = "Updated"
        root.shuttleNC.tabBarItem.image = UIImage(systemName: "star")
        root.shuttleNC.tabBarItem.accessibilityIdentifier = "tab.shuttle.updated"
        root.refreshFloatingTabItem(for: root.shuttleNC)
        let button = root.floatingTabBar.button(at: 0)
        XCTAssertEqual(button?.accessibilityIdentifier, "tab.shuttle.updated")
        XCTAssertEqual(button?.accessibilityLabel, "Updated")
        XCTAssertEqual(button?.largeContentTitle, "Updated")
        XCTAssertNotNil(root.floatingTabBar.button(at: 4))
        XCTAssertNil(root.floatingTabBar.button(at: 5))
        XCTAssertEqual(root.selectedIndex, 2)
        XCTAssertEqual(root.floatingTabBar.selectedIndex, 2)
        root.shuttleNC.tabBarItem.title = String(localized: "tabbar.shuttle")
        root.shuttleNC.tabBarItem.image = UIImage(systemName: "bus")
        root.shuttleNC.tabBarItem.accessibilityIdentifier = "tab.shuttle"
        root.refreshFloatingTabItem(for: root.shuttleNC)
        XCTAssertEqual(button?.accessibilityIdentifier, "tab.shuttle")
        XCTAssertEqual(button?.accessibilityLabel, String(localized: "tabbar.shuttle"))
        XCTAssertEqual(button?.largeContentTitle, String(localized: "tabbar.shuttle"))
        XCTAssertEqual(root.selectedIndex, 2)
        XCTAssertEqual(root.floatingTabBar.selectedIndex, 2)
    }

    private func makeBar(selectedIndex: Int) -> FloatingTabBar {
        let bar = FloatingTabBar()
        bar.frame = CGRect(x: 0, y: 0, width: 358, height: 64)
        let items = (0..<5).map { index -> UITabBarItem in
            let item = UITabBarItem(title: "t\(index)", image: UIImage(systemName: "bus"), tag: index)
            item.accessibilityIdentifier = "tab.\(index)"
            return item
        }
        bar.setItems(items)
        bar.selectedIndex = selectedIndex
        bar.layoutIfNeeded()
        return bar
    }

    private func findView(withIdentifier id: String, in root: UIView) -> UIView? {
        if root.accessibilityIdentifier == id { return root }
        for view in root.subviews {
            if let found = findView(withIdentifier: id, in: view) { return found }
        }
        return nil
    }

    private func labels(in root: UIView) -> [UILabel] {
        var found = (root as? UILabel).map { [$0] } ?? []
        let children = root.subviews + ((root as? UIStackView)?.arrangedSubviews ?? [])
        for child in children { found.append(contentsOf: labels(in: child)) }
        return found
    }
}
