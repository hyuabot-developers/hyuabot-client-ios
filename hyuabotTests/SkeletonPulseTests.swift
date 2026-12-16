//
//  SkeletonPulseTests.swift
//  hyuabotTests
//
//  A table view hides a skeleton cell while it waits in the reuse pool. The pulse must stop there (a repeating
//  animation on a hidden layer still makes the render server composite every frame) and run again once shown.
//

@testable import hyuabot
import XCTest

@MainActor
final class SkeletonPulseTests: XCTestCase {
    private var window: UIWindow?

    override func tearDown() {
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    private func host(_ cell: UITableViewCell) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        cell.frame = CGRect(x: 0, y: 0, width: 390, height: 60)
        window.addSubview(cell)
        window.isHidden = false
        self.window = window
    }

    private func animatedLayerCount(in layer: CALayer) -> Int {
        let own = (layer.animationKeys() ?? []).isEmpty ? 0 : 1
        return (layer.sublayers ?? []).reduce(own) { $0 + animatedLayerCount(in: $1) }
    }

    private func assertPulsesOnlyWhileShown(_ cell: UITableViewCell, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(animatedLayerCount(in: cell.layer), 0, "off screen", file: file, line: line)
        host(cell)
        XCTAssertGreaterThan(animatedLayerCount(in: cell.layer), 0, "in a window", file: file, line: line)
        cell.isHidden = true
        XCTAssertEqual(animatedLayerCount(in: cell.layer), 0, "hidden", file: file, line: line)
        cell.isHidden = false
        XCTAssertGreaterThan(animatedLayerCount(in: cell.layer), 0, "shown again", file: file, line: line)
        // UIKit does not always go through the view's own setter, so the layer has to report it too.
        cell.layer.isHidden = true
        XCTAssertEqual(animatedLayerCount(in: cell.layer), 0, "layer hidden", file: file, line: line)
        cell.layer.isHidden = false
        XCTAssertGreaterThan(animatedLayerCount(in: cell.layer), 0, "layer shown again", file: file, line: line)
        cell.removeFromSuperview()
        XCTAssertEqual(animatedLayerCount(in: cell.layer), 0, "removed from the window", file: file, line: line)
    }

    func testShuttleRealtimeSkeletonPulsesOnlyWhileShown() {
        assertPulsesOnlyWhileShown(ShuttleRealtimeSkeletonCellView(style: .default, reuseIdentifier: nil))
    }

    func testShuttleTimetableSkeletonPulsesOnlyWhileShown() {
        assertPulsesOnlyWhileShown(ShuttleTimetableSkeletonCellView(style: .default, reuseIdentifier: nil))
    }

    func testReadingRoomSkeletonPulsesOnlyWhileShown() {
        assertPulsesOnlyWhileShown(ReadingRoomSkeletonCellView(style: .default, reuseIdentifier: nil))
    }
}
