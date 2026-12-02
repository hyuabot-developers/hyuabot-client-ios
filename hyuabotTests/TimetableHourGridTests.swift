//
//  TimetableHourGridTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class TimetableHourGridTests: XCTestCase {
    func testColumnsDropToThreeAtLargeTextSizes() {
        XCTAssertEqual(TimetableHourGrid.columns(for: .large), 4)
        XCTAssertEqual(TimetableHourGrid.columns(for: .extraExtraLarge), 4)
        XCTAssertEqual(TimetableHourGrid.columns(for: .extraExtraExtraLarge), 3)
        XCTAssertEqual(TimetableHourGrid.columns(for: .accessibilityExtraExtraExtraLarge), 3)
    }

    func testBlockTopInsets() {
        XCTAssertEqual(TimetableHourGrid.topInset(isFirst: true, belowFold: false), 16)
        XCTAssertEqual(TimetableHourGrid.topInset(isFirst: true, belowFold: true), 4)
        XCTAssertEqual(TimetableHourGrid.topInset(isFirst: false, belowFold: true), 12)
    }

    func testCellLaysTilesOutInRowsAndKeepsLastRowWidths() throws {
        let cell = TimetableHourBlockCell(style: .default, reuseIdentifier: nil)
        cell.configure(block(tiles: 6), columns: 4, isFirst: false, belowFold: false, tappable: false)
        cell.frame = CGRect(x: 0, y: 0, width: 390, height: 400)
        let height = cell.contentView.systemLayoutSizeFitting(
            CGSize(width: 390, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        cell.frame.size.height = height
        cell.layoutIfNeeded()
        XCTAssertEqual(cell.tileViews.count, 6)
        let first = cell.tileViews[0]
        let fifth = cell.tileViews[4]
        XCTAssertEqual(first.frame.width, fifth.frame.width, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(first.frame.height, TimetableHourGrid.tileMinHeight)
        XCTAssertGreaterThan(fifth.convert(fifth.bounds, to: cell).minY, first.convert(first.bounds, to: cell).maxY)
        XCTAssertEqual(first.layer.cornerRadius, 12)
        XCTAssertEqual(first.minuteText, "00")
        XCTAssertFalse(first.isUserInteractionEnabled)
        XCTAssertEqual(cell.accessibilityElements?.count, 7)
    }

    func testTappableTilesReportTheirIndexAndSurfaceMatchesState() {
        let cell = TimetableHourBlockCell(style: .default, reuseIdentifier: nil)
        var tapped: [Int] = []
        cell.configure(block(tiles: 3), columns: 3, isFirst: true, belowFold: false, tappable: true)
        cell.onSelectTile = { tapped.append($0) }
        cell.tileViews[2].sendActions(for: .touchUpInside)
        XCTAssertEqual(tapped, [2])
        XCTAssertTrue(cell.tileViews[0].accessibilityTraits.contains(.button))
        XCTAssertEqual(cell.tileViews[0].backgroundColor, SettingsStyle.Color.brandDeep)
        XCTAssertEqual(cell.tileViews[1].layer.borderWidth, 1)
        XCTAssertEqual(cell.tileViews[2].backgroundColor, SettingsStyle.Color.card)
    }

    private func block(tiles count: Int) -> TimetableHourBlock {
        let surfaces: [TimetableGridTile.Surface] = [.filled(SettingsStyle.Color.brandDeep), .outlined, .plain]
        return TimetableHourBlock(
            hourText: "8",
            hourColor: SettingsStyle.Color.text,
            accessibilityLabel: "8",
            tiles: (0 ..< count).map { index in
                TimetableGridTile(
                    minute: String(format: "%02d", index * 10),
                    caption: "Route",
                    minuteColor: SettingsStyle.Color.text,
                    minuteBold: true,
                    captionColor: SettingsStyle.Color.secondaryText,
                    captionBold: false,
                    surface: surfaces[index % surfaces.count],
                    accessibilityLabel: "tile \(index)"
                )
            }
        )
    }
}
