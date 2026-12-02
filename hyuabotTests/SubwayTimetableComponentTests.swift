//
//  SubwayTimetableComponentTests.swift
//  hyuabotTests
//
@testable import hyuabot
import XCTest

@MainActor
final class SubwayTimetableComponentTests: XCTestCase {
    func testNextTileUsesTheLineSurfaceAndMergedTilesShowARingedDot() {
        let line4 = SubwayTimetableGrid.tile(row(line: .line4, isNext: true), merged: true)
        XCTAssertEqual(line4.minute, "05")
        XCTAssertEqual(line4.caption, "Seoul")
        XCTAssertEqual(line4.surface, .filled(SettingsStyle.Color.subwayLine4Surface))
        XCTAssertEqual(line4.minuteColor, .white)
        XCTAssertEqual(line4.captionColor, .white)
        XCTAssertTrue(line4.captionBold)
        XCTAssertEqual(line4.dot, .init(color: SettingsStyle.Color.subwayLine4Surface, ringed: true))
        XCTAssertEqual(line4.horizontalPadding, 6)

        let suin = SubwayTimetableGrid.tile(row(line: .suin, isNext: true), merged: true)
        XCTAssertEqual(suin.surface, .filled(SettingsStyle.Color.subwaySuinSurface))
        XCTAssertEqual(suin.minuteColor, SettingsStyle.Color.subwaySuinBadge)
        XCTAssertEqual(suin.dot, .init(color: SettingsStyle.Color.subwaySuinBadge, ringed: true))

        let upcoming = SubwayTimetableGrid.tile(row(line: .suin), merged: true)
        XCTAssertEqual(upcoming.surface, .plain)
        XCTAssertEqual(upcoming.captionColor, SettingsStyle.Color.secondaryText)
        XCTAssertEqual(upcoming.dot?.ringed, false)
        XCTAssertNil(SubwayTimetableGrid.tile(row(line: .line4), merged: false).dot)

        let past = SubwayTimetableGrid.tile(row(line: .line4, isPast: true), merged: false)
        XCTAssertEqual(past.surface, .outlined)
        XCTAssertFalse(past.minuteBold)
        XCTAssertEqual(past.minuteColor, SettingsStyle.Color.secondaryText)
    }

    func testHourIsHighlightedOnlyWhenItHoldsTheNextTrain() {
        let group = SubwayTimetableHourGroup(hour: 8, title: "08시", accessibilityLabel: "8시 출발", rows: [row(line: .line4)])
        let plain = SubwayTimetableGrid.block(group, merged: false)
        XCTAssertEqual(plain.hourText, "08시")
        XCTAssertEqual(plain.hourColor, SettingsStyle.Color.text)
        XCTAssertNil(plain.hourSubtitle)
        let next = SubwayTimetableHourGroup(hour: 8, title: "08시", accessibilityLabel: "8시 출발", rows: [row(line: .line4, isNext: true)])
        XCTAssertEqual(SubwayTimetableGrid.block(next, merged: false).hourColor, SettingsStyle.Color.link)
    }

    func testMergedDownHeaderHasLegend() {
        let down = header(line: .line4, heading: .down)
        let up = header(line: .line4, heading: .up)
        let width = CGFloat(390)
        let downHeight = down.systemLayoutSizeFitting(CGSize(width: width, height: 0)).height
        let upHeight = up.systemLayoutSizeFitting(CGSize(width: width, height: 0)).height
        XCTAssertGreaterThan(downHeight, upHeight)
    }

    func testFooterReservesSpaceForFootnote() {
        let footer = SubwayTimetableCardFooterView()
        footer.configure(showsFootnote: true)
        let withFootnote = footer.fittingHeight(width: 390)
        footer.configure(showsFootnote: false)
        XCTAssertGreaterThan(withFootnote, footer.fittingHeight(width: 390))
        XCTAssertGreaterThan(withFootnote, HYUMetrics.Layout.contentToFootnote + 40)
    }

    func testHiddenPastCountAddsHeaderHeight() {
        let normal = header(line: .line4, heading: .up, hiddenPastCount: 0)
        let folded = header(line: .line4, heading: .up, hiddenPastCount: 3)
        let size = CGSize(width: 390, height: 0)
        XCTAssertGreaterThan(folded.systemLayoutSizeFitting(size).height, normal.systemLayoutSizeFitting(size).height)
    }

    private func header(line: SubwayLine, heading: SubwayHeadingEnum, hiddenPastCount: Int = 0) -> SubwayTimetableHeaderView {
        let view = SubwayTimetableHeaderView()
        view.configure(
            line: line,
            heading: heading,
            day: .weekdays,
            weekdayCount: nil,
            weekendCount: nil,
            isLoading: false,
            hiddenPastCount: hiddenPastCount
        )
        return view
    }

    private func row(line: SubwayLine, isNext: Bool = false, isPast: Bool = false) -> SubwayTimetableRowModel {
        SubwayTimetableRowModel(
            timeText: "08:05",
            terminalName: "Seoul",
            line: line,
            isPast: isPast,
            isNext: isNext,
            isFirst: false,
            isLast: false,
            accessibilityLabel: "08:05 Seoul"
        )
    }
}
