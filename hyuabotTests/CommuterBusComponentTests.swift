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
    func testStandardScreenRendersHeroSelectedRouteAndBus() throws {
        let vc = makeScreen(.standard)
        XCTAssertFalse(try XCTUnwrap(findView(withIdentifier: "commuter.timeline", in: vc.view)).isHidden)
        XCTAssertNotNil(findView(withIdentifier: "commuter.bus", in: vc.view))
        XCTAssertTrue(try visible("commuter.hero", in: vc.view))
        let route = try XCTUnwrap(findView(withIdentifier: "commuter.route.4", in: vc.view))
        XCTAssertTrue(route.accessibilityTraits.contains(.selected))
        XCTAssertFalse(try XCTUnwrap(findView(withIdentifier: "commuter.route.D", in: vc.view)).accessibilityTraits.contains(.selected))
        XCTAssertFalse(try visible("commuter.location_off", in: vc.view))
        XCTAssertNil(vc.navigationItem.rightBarButtonItem)
        XCTAssertEqual(vc.title, String(localized: "campus.commuter.title"))
        XCTAssertEqual(vc.view.accessibilityIdentifier, "commuter.root")
    }

    func testLoadingShowsSkeletonInsteadOfTimeline() throws {
        let vc = makeScreen(.loading)
        XCTAssertTrue(try visible("commuter.skeleton", in: vc.view))
        XCTAssertTrue(try XCTUnwrap(findView(withIdentifier: "commuter.timeline", in: vc.view)).isHidden)
        XCTAssertFalse(try visible("commuter.hero", in: vc.view))
    }

    /// Android has no weekend or vacation notice: an off day shows the route map without hero, note or bus.
    func testOffDayShowsRouteMapOnly() throws {
        let vc = makeScreen(.off)
        XCTAssertFalse(try visible("commuter.hero", in: vc.view))
        XCTAssertFalse(try visible("commuter.location_off", in: vc.view))
        XCTAssertNil(findView(withIdentifier: "commuter.bus", in: vc.view))
        XCTAssertNotNil(findView(withIdentifier: "commuter.stop.0", in: vc.view))
    }

    func testFromCampusShowsUnknownTimesNote() throws {
        let vc = makeScreen(.from)
        XCTAssertTrue(try visible("commuter.unknown_times", in: vc.view))
        XCTAssertTrue(try XCTUnwrap(findView(withIdentifier: "commuter.route.D", in: vc.view)).accessibilityTraits.contains(.selected))
    }

    func testNoLocationShowsNoteFoldExpandsAndRoutePickShowsReset() throws {
        let vc = makeScreen(.noLocation)
        XCTAssertTrue(try visible("commuter.location_off", in: vc.view))
        let fold = try XCTUnwrap(findView(withIdentifier: "commuter.fold", in: vc.view) as? UIControl)
        fold.sendActions(for: .touchUpInside)
        vc.view.layoutIfNeeded()
        XCTAssertNil(findView(withIdentifier: "commuter.fold", in: vc.view))

        let routeD = try XCTUnwrap(findView(withIdentifier: "commuter.route.D", in: vc.view) as? UIButton)
        routeD.sendActions(for: .touchUpInside)
        vc.view.layoutIfNeeded()
        let selectedD = try XCTUnwrap(findView(withIdentifier: "commuter.route.D", in: vc.view))
        XCTAssertTrue(selectedD.accessibilityTraits.contains(.selected))
        let reset = try XCTUnwrap(vc.navigationItem.rightBarButtonItem?.customView as? UIButton)
        XCTAssertEqual(reset.accessibilityIdentifier, "commuter.reset_nearest")
        reset.sendActions(for: .touchUpInside)
        XCTAssertNil(vc.navigationItem.rightBarButtonItem)
        XCTAssertTrue(try XCTUnwrap(findView(withIdentifier: "commuter.route.4", in: vc.view)).accessibilityTraits.contains(.selected))
    }

    func testDepartedHeroAndErrorState() throws {
        let departed = makeScreen(.departed)
        let hero = try XCTUnwrap(findView(withIdentifier: "commuter.hero", in: departed.view))
        XCTAssertFalse(hero.isHidden)
        XCTAssertTrue(hero.accessibilityLabel?.contains(String(localized: "commuter.c.departed_note")) == true)

        let failed = makeScreen(.error)
        XCTAssertTrue(try visible("commuter.error", in: failed.view))
        XCTAssertTrue(try XCTUnwrap(findView(withIdentifier: "commuter.timeline", in: failed.view)).isHidden)
        XCTAssertNil(findView(withIdentifier: "commuter.route.4", in: failed.view))
    }

    func testApplyDrivenScreenKeepsFixedClockAndDoesNotReload() {
        let vc = makeScreen(.standard)
        vc.refreshClock(now: CommuterBusLogic.day(year: 2026, month: 11, day: 10))
        vc.beginAppearanceTransition(true, animated: false)
        vc.endAppearanceTransition()
        vc.view.layoutIfNeeded()
        XCTAssertNotNil(findView(withIdentifier: "commuter.bus", in: vc.view))
    }

    /// Redrawing an unchanged board keeps the same row views, so VoiceOver focus survives the minute tick.
    func testUnchangedStateKeepsTimelineRows() throws {
        let vc = makeScreen(.standard)
        let before = try XCTUnwrap(firstStop(in: vc.view))
        let scenario = CommuterDebugFixture.scenario(.standard)
        vc.apply(routes: scenario.routes, context: scenario.context, isLoading: false)
        XCTAssertTrue(firstStop(in: vc.view) === before)

        let timeline = CommuterTimelineView()
        let model = CommuterBusLogic.makeModel(routes: scenario.routes, context: scenario.context, selection: .auto)
        timeline.configure(rows: model.rows)
        let first = try XCTUnwrap(firstStop(in: timeline))
        timeline.configure(rows: model.rows)
        XCTAssertTrue(firstStop(in: timeline) === first)
        timeline.configure(rows: [])
        XCTAssertNil(firstStop(in: timeline))
    }

    private func firstStop(in view: UIView) -> UIView? {
        if view.accessibilityIdentifier?.hasPrefix("commuter.stop.") == true { return view }
        for subview in view.subviews {
            if let result = firstStop(in: subview) { return result }
        }
        return nil
    }

    private func makeScreen(_ mode: CommuterDebugFixture.Mode) -> CommuterBusVC {
        let vc = CommuterBusVC(autoLoad: false)
        vc.loadViewIfNeeded()
        let scenario = CommuterDebugFixture.scenario(mode)
        vc.apply(routes: scenario.routes, context: scenario.context, isLoading: scenario.isLoading, failed: scenario.failed)
        vc.view.layoutIfNeeded()
        return vc
    }

    /// True when the view and every ancestor are shown.
    private func visible(_ identifier: String, in root: UIView) throws -> Bool {
        var view: UIView? = try XCTUnwrap(findView(withIdentifier: identifier, in: root))
        while let current = view, current !== root {
            if current.isHidden { return false }
            view = current.superview
        }
        return true
    }

    private func findView(withIdentifier identifier: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == identifier { return view }
        for subview in view.subviews {
            if let result = findView(withIdentifier: identifier, in: subview) { return result }
        }
        return nil
    }
}
