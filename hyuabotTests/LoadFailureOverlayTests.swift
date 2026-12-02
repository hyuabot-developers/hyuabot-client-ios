//
//  LoadFailureOverlayTests.swift
//  hyuabotTests
//
@testable import hyuabot
import UIKit
import XCTest

@MainActor
final class LoadFailureOverlayTests: XCTestCase {
    func testErrorShowsOnlyWhenNothingIsOnScreen() {
        XCTAssertTrue(LoadFailurePolicy.showsError(requestFailed: true, hasData: false))
        XCTAssertFalse(LoadFailurePolicy.showsError(requestFailed: true, hasData: true))
        XCTAssertFalse(LoadFailurePolicy.showsError(requestFailed: false, hasData: false))
        XCTAssertFalse(LoadFailurePolicy.showsError(requestFailed: false, hasData: true))
    }

    func testOverlayAddsAndRemovesTheErrorState() {
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let overlay = LoadFailureOverlay(sourceScreen: .readingRoom)
        overlay.update(visible: true, in: container, onRetry: {})
        XCTAssertTrue(overlay.isVisible)
        XCTAssertTrue(container.subviews.last is StateView)
        overlay.update(visible: true, in: container, onRetry: {})
        XCTAssertEqual(container.subviews.filter { $0 is StateView }.count, 1)
        overlay.update(visible: false, in: container, onRetry: {})
        XCTAssertFalse(overlay.isVisible)
        XCTAssertTrue(container.subviews.isEmpty)
    }
}
