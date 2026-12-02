//
//  CommuterBusComponentTests.swift
//  hyuabot
//
//  Created by Codex on 11/8/26.
//

@testable import hyuabot
import XCTest

@MainActor
final class CommuterBusComponentTests: XCTestCase {
    func testStandardScreenRendersHeroSegmentsAndBus() throws {
        let vc = makeScreen(.standard)
        XCTAssertFalse(try XCTUnwrap(view("commuter.timeline", in: vc)).isHidden)
        XCTAssertFalse(try XCTUnwrap(view("commuter.hero", in: vc)).isHidden)
        let card = try XCTUnwrap(view("commuter.hero.card", in: vc))
        XCTAssertEqual(card.backgroundColor, SettingsStyle.Color.brandDeep)
        XCTAssertTrue(card.accessibilityLabel?.contains("06:46") == true)
        XCTAssertNotNil(view("commuter.bus", in: vc))
        let route = try XCTUnwrap(view("commuter.route.4", in: vc) as? UIControl)
        XCTAssertTrue(route.accessibilityTraits.contains(.selected))
        XCTAssertNotNil(view("commuter.route.D", in: vc))
        XCTAssertEqual(try XCTUnwrap(view("commuter.stop.3", in: vc)).backgroundColor, SettingsStyle.Color.brandTint)
        XCTAssertNil(view("commuter.notice.off", in: vc))
        XCTAssertTrue(try XCTUnwrap(view("commuter.location_off", in: vc)).isHidden)
        XCTAssertNil(vc.navigationItem.rightBarButtonItem)
        XCTAssertEqual(vc.title, String(localized: "campus.commuter.title"))
        XCTAssertEqual(vc.view.accessibilityIdentifier, "commuter.root")
    }

    func testRemovedElementsAreGone() {
        let vc = makeScreen(.standard)
        for identifier in ["commuter.direction.toCampus", "commuter.direction.fromCampus", "commuter.chip", "commuter.gap"] {
            XCTAssertNil(view(identifier, in: vc), identifier)
        }
    }

    func testLoadingShowsSkeletonInsteadOfTimeline() throws {
        let vc = makeScreen(.loading)
        XCTAssertFalse(try XCTUnwrap(view("commuter.skeleton", in: vc)).isHidden)
        XCTAssertFalse(try XCTUnwrap(view("commuter.skeleton.hero", in: vc)).isHidden)
        XCTAssertTrue(try XCTUnwrap(view("commuter.timeline", in: vc)).isHidden)
        let routes = try XCTUnwrap(view("commuter.routes", in: vc))
        XCTAssertFalse(routes.isHidden)
        XCTAssertEqual(routes.alpha, 0.5)
        XCTAssertNil(view("state.error", in: vc))
    }

    func testWeekendShowsOffNoticeWithoutHero() throws {
        let vc = makeScreen(.weekend)
        XCTAssertFalse(try XCTUnwrap(view("commuter.notice.off", in: vc)).isHidden)
        XCTAssertTrue(try XCTUnwrap(view("commuter.hero", in: vc)).isHidden)
        XCTAssertNil(view("commuter.bus", in: vc))
        XCTAssertFalse(try XCTUnwrap(view("commuter.timeline", in: vc)).isHidden)
    }

    func testFromCampusShowsPartialNotice() throws {
        let vc = makeScreen(.from)
        XCTAssertFalse(try XCTUnwrap(view("commuter.notice.partial", in: vc)).isHidden)
    }

    func testNoLocationFoldExpandsAndRouteSelectionShowsReset() throws {
        let vc = makeScreen(.noLocation)
        let fold = try XCTUnwrap(view("commuter.fold", in: vc) as? UIControl)
        fold.sendActions(for: .touchUpInside)
        vc.view.layoutIfNeeded()
        XCTAssertNil(view("commuter.fold", in: vc))

        let routeD = try XCTUnwrap(view("commuter.route.D", in: vc) as? UIControl)
        routeD.sendActions(for: .touchUpInside)
        vc.view.layoutIfNeeded()
        let selected = try XCTUnwrap(view("commuter.route.D", in: vc) as? UIControl)
        XCTAssertTrue(selected.accessibilityTraits.contains(.selected))
        let reset = try XCTUnwrap(vc.navigationItem.rightBarButtonItem)
        XCTAssertEqual(reset.accessibilityIdentifier, "commuter.reset_nearest")
        (reset.customView as? UIButton)?.sendActions(for: .touchUpInside)
        XCTAssertNil(vc.navigationItem.rightBarButtonItem)
        XCTAssertTrue(try XCTUnwrap(view("commuter.route.4", in: vc) as? UIControl).accessibilityTraits.contains(.selected))
    }

    func testManualRouteShowsResetInNavigationBar() {
        let vc = makeScreen(.manualRoute)
        XCTAssertEqual(vc.navigationItem.rightBarButtonItem?.accessibilityIdentifier, "commuter.reset_nearest")
    }

    func testLocationOffNoteOnlyOnRunningDays() throws {
        XCTAssertFalse(try XCTUnwrap(view("commuter.location_off", in: makeScreen(.locationOff))).isHidden)
        let weekend = makeScreen(.weekend)
        weekend.apply(
            routes: CommuterDebugFixture.routes,
            context: CommuterDebugFixture.scenario(.weekend).context,
            locationGranted: false
        )
        XCTAssertTrue(try XCTUnwrap(view("commuter.location_off", in: weekend)).isHidden)
    }

    func testRefreshKeepsContentVisible() throws {
        let vc = makeScreen(.refresh)
        XCTAssertTrue(try XCTUnwrap(view("commuter.skeleton", in: vc)).isHidden)
        XCTAssertFalse(try XCTUnwrap(view("commuter.timeline", in: vc)).isHidden)
        XCTAssertNil(vc.navigationItem.rightBarButtonItem)
    }

    func testErrorShowsOnlyWithoutContent() throws {
        let vc = makeScreen(.error)
        XCTAssertNotNil(view("state.error", in: vc))
        XCTAssertTrue(try XCTUnwrap(view("commuter.timeline", in: vc)).isHidden)
        let scenario = CommuterDebugFixture.scenario(.standard)
        vc.apply(routes: scenario.routes, context: scenario.context, failed: true)
        XCTAssertNil(view("state.error", in: vc))
        XCTAssertFalse(try XCTUnwrap(view("commuter.timeline", in: vc)).isHidden)
    }

    func testApplyDrivenScreenKeepsFixedClockAndDoesNotReload() {
        let vc = makeScreen(.standard)
        vc.refreshClock(now: CommuterBusLogic.day(year: 2026, month: 11, day: 10))
        vc.beginAppearanceTransition(true, animated: false)
        vc.endAppearanceTransition()
        vc.view.layoutIfNeeded()
        XCTAssertNotNil(view("commuter.bus", in: vc))
        XCTAssertNil(view("commuter.notice.off", in: vc))
    }

    func testMapButtonPresentsStopSheet() throws {
        let vc = makeScreen(.standard)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = vc
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let button = try XCTUnwrap(view("commuter.map.3", in: vc) as? UIControl)
        button.sendActions(for: .touchUpInside)
        let sheet = try XCTUnwrap(vc.presentedViewController as? CommuterStopMapSheetVC)
        sheet.loadViewIfNeeded()
        XCTAssertEqual(sheet.sheetPresentationController?.detents.map(\.identifier), [.large])
        XCTAssertFalse(sheet.mapView.isScrollEnabled)
        XCTAssertFalse(sheet.mapView.isZoomEnabled)
        XCTAssertEqual(sheet.mapView.annotations.count, 1)
        XCTAssertNotNil(find("commuter.map_sheet.open", in: sheet.view))
    }

    private func makeScreen(_ mode: CommuterDebugFixture.Mode) -> CommuterBusVC {
        let vc = CommuterBusVC(autoLoad: false)
        vc.loadViewIfNeeded()
        vc.apply(CommuterDebugFixture.scenario(mode))
        vc.view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        vc.view.layoutIfNeeded()
        return vc
    }

    private func view(_ identifier: String, in vc: UIViewController) -> UIView? {
        find(identifier, in: vc.view)
    }

    private func find(_ identifier: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == identifier { return view }
        for subview in view.subviews {
            if let result = find(identifier, in: subview) { return result }
        }
        return nil
    }
}
