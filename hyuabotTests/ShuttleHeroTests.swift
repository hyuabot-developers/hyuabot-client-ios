//
//  ShuttleHeroTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class ShuttleHeroTests: XCTestCase {
    func testSelectsFirstRowOfEachRunningDirection() {
        let picked = ShuttleHeroLogic.selectCells(directions: [["a1", "a2"], [], ["c1"]])
        XCTAssertEqual(picked.map(\.direction), [0, 2])
        XCTAssertEqual(picked.map(\.row), ["a1", "c1"])
    }

    func testSelectsAtMostThreeCells() {
        let picked = ShuttleHeroLogic.selectCells(directions: [["a"], ["b"], ["c"], ["d"]])
        XCTAssertEqual(picked.map(\.row), ["a", "b", "c"])
    }

    func testNoRunningDirectionGivesNoCells() {
        XCTAssertTrue(ShuttleHeroLogic.selectCells(directions: [[String](), []]).isEmpty)
    }

    func testLabelUsesFullTitleOnlyForSingleCell() {
        XCTAssertEqual(ShuttleHeroLogic.label(cellCount: 1, title: "캠퍼스 방면", shortTitle: "캠퍼스"), "캠퍼스 방면")
        XCTAssertEqual(ShuttleHeroLogic.label(cellCount: 3, title: "한대앞 방면", shortTitle: "한대앞"), "한대앞")
    }

    func testHeaderHidesHeroForEmptyCellsAndShowsSkeletonWhileLoading() {
        let header = ShuttleRealtimeListHeaderView(stopTitles: ["A", "B", "C"])
        header.setHero(.loading, showsDepartureTime: false)
        XCTAssertTrue(header.heroView.isHidden)
        header.setHero(.cells([]), showsDepartureTime: false)
        XCTAssertTrue(header.heroView.isHidden)
        let cell = ShuttleHeroCell(label: "한대앞", direction: "한대앞 방면", route: "직행", departure: Date().addingTimeInterval(600))
        header.setHero(.cells([cell]), showsDepartureTime: false)
        XCTAssertFalse(header.heroView.isHidden)
        XCTAssertTrue(header.heroView.isAccessibilityElement)
        XCTAssertEqual(header.heroView.accessibilityIdentifier, "shuttle.hero")
        XCTAssertFalse(header.heroView.accessibilityLabel?.isEmpty ?? true)
        header.setHero(.hidden, showsDepartureTime: false)
        XCTAssertTrue(header.heroView.isHidden)
    }

    /// iPhone Duo: the system strip is a horizontal safe-area inset; refreshes must not add it to the margins again.
    func testRefreshingHeroKeepsHeaderWidthBesideTheSystemStrip() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 466, height: 678))
        let controller = UIViewController()
        controller.additionalSafeAreaInsets.right = 84
        window.rootViewController = controller
        window.isHidden = false
        let header = ShuttleRealtimeListHeaderView(stopTitles: ["A", "B", "C"])
        controller.view.addSubview(header)
        header.frame = CGRect(x: 0, y: 0, width: 466, height: 340)
        window.layoutIfNeeded()
        let width = header.segmentView.frame.width
        XCTAssertEqual(width, 466 - 84 - 2 * HYUMetrics.Layout.screenGutter, accuracy: 0.5)
        for _ in 0 ..< 3 {
            header.setHero(.loading, showsDepartureTime: false)
            header.setHero(.hidden, showsDepartureTime: false)
            header.layoutIfNeeded()
        }
        XCTAssertEqual(header.segmentView.frame.width, width, accuracy: 0.5)
    }

    func testLongRouteFlagStaysInsideItsNarrowColumn() throws {
        let hero = ShuttleHeroView()
        let departure = Date().addingTimeInterval(600)
        let cells = ["한대앞", "예술인", "캠퍼스"].map {
            ShuttleHeroCell(label: $0, direction: $0, route: "Direct (Shuttlecock)", departure: departure)
        }
        hero.configure(cells: cells, showsDepartureTime: false)
        hero.frame = CGRect(x: 0, y: 0, width: 288, height: 200)
        hero.setNeedsLayout()
        hero.layoutIfNeeded()

        let flags = descendants(of: hero).compactMap { $0 as? ShuttleFlagView }
        XCTAssertEqual(flags.count, 3)
        for flag in flags {
            let flagRow = try XCTUnwrap(flag.superview)
            XCTAssertLessThanOrEqual(flag.frame.maxX, flagRow.bounds.width + 0.5)
        }
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
