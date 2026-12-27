//
//  CafeteriaPhotoUITests.swift
//  hyuabotUITests
//

import XCTest

final class CafeteriaPhotoUITests: XCTestCase {
    @MainActor
    func testPhotoOpensZoomsAndCloses() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "-UITestsDisableReviewPrompt", "-cafeteriaFixture", "photos", "-UITestInitialRoute", "cafeteria", "-AppleLanguages", "(ko)"
        ]
        app.launch()
        // The row is one accessibility element, so its photo is tapped by position.
        let row = app.descendants(matching: .any)["cafeteria.row.0"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.4)).tap()
        let photo = app.images["닭곰탕&소면사리"]
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        let width = photo.frame.width
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap()
        let zoomed = expectation(for: NSPredicate { _, _ in photo.frame.width > width * 1.5 }, evaluatedWith: nil)
        wait(for: [zoomed], timeout: 5)
        app.buttons["cafeteria.photo.close"].tap()
        XCTAssertTrue(photo.waitForNonExistence(timeout: 5))
    }
}
