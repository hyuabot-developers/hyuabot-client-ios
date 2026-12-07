//
//  SettingsComponentTests.swift
//  hyuabot
//
@testable import hyuabot
import XCTest

@MainActor
final class SettingsComponentTests: XCTestCase {
    // A long dropdown value ("Follow system settings") must truncate, not squeeze the title to nothing.
    func testTileRowKeepsTitleReadableWithLongDropdownValue() {
        let row = SettingsTileRowView(
            symbolName: "circle.lefthalf.filled",
            title: "Theme",
            accessory: .dropdown("Follow system settings, follow system settings, follow system settings"),
            first: true
        )
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
        host.addSubview(row)
        row.frame = CGRect(x: 0, y: 0, width: 320, height: 60)
        row.layoutIfNeeded()
        let labels = allSubviews(of: row).compactMap { $0 as? UILabel }
        let title = labels.first { $0.text == "Theme" }
        let value = labels.first { $0.text?.hasPrefix("Follow") == true }
        XCTAssertNotNil(title)
        XCTAssertNotNil(value)
        XCTAssertGreaterThanOrEqual(title?.bounds.width ?? 0, title?.intrinsicContentSize.width ?? .greatestFiniteMagnitude)
        XCTAssertGreaterThan(value?.bounds.width ?? 0, 0)
        XCTAssertEqual(value?.lineBreakMode, .byTruncatingTail)
    }

    // The selected card's label already says "in use"; a .selected trait would make VoiceOver say it twice.
    func testSelectedCampusCardHasNoSelectedTrait() {
        let view = SettingsCampusCardView()
        view.setCampusID(2)
        let erica = allSubviews(of: view).first { $0.accessibilityIdentifier == "setting.campus_option.erica" }
        let seoul = allSubviews(of: view).first { $0.accessibilityIdentifier == "setting.campus_option.seoul" }
        XCTAssertEqual(erica?.accessibilityTraits, .button)
        XCTAssertEqual(seoul?.accessibilityTraits, .button)
        XCTAssertNotEqual(erica?.accessibilityLabel, seoul?.accessibilityLabel)
        XCTAssertTrue(erica?.accessibilityLabel?.contains(String(localized: "campus.erica")) == true)
    }

    private func allSubviews(of view: UIView) -> [UIView] {
        view.subviews + view.subviews.flatMap { allSubviews(of: $0) }
    }
}
