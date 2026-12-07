//
//  SubwayTimetableComponentTests.swift
//  hyuabotTests
//
//  The timetable is now Android's hour-block grid (SubwayTimetableHourBlockCell + SubwayTimetableMinuteCell)
//  instead of a 44-pt list under pinned hour headers, so the old row, pinned header and footnote footer tests
//  were replaced with grid, legend, fold, skeleton and error checks.
//
@testable import hyuabot
import XCTest

@MainActor
final class SubwayTimetableComponentTests: XCTestCase {
    func testMinuteCellUsesFiftyTwoPointMinimumAndMarksNext() {
        let past = SubwayTimetableMinuteCell(row: row(minute: 5, isPast: true), merged: false)
        XCTAssertGreaterThanOrEqual(fit(past, width: 80).height, SubwayTimetableHourBlockCell.cellMinHeight - 0.5)
        XCTAssertEqual(past.layer.cornerRadius, 12)
        XCTAssertNil(past.accessibilityIdentifier)
        let next = SubwayTimetableMinuteCell(row: row(minute: 9, isNext: true), merged: true)
        XCTAssertEqual(next.accessibilityIdentifier, "subway.timetable.next")
    }

    func testHourBlockWrapsIntoFourColumns() {
        let one = blockHeight(rows: 4)
        let two = blockHeight(rows: 5)
        XCTAssertGreaterThanOrEqual(two - one, SubwayTimetableHourBlockCell.cellMinHeight + SubwayTimetableHourBlockCell.gridSpacing - 1)
        XCTAssertEqual(SubwayTimetableHourBlockCell.columns(for: .large), 4)
        XCTAssertEqual(SubwayTimetableHourBlockCell.columns(for: .accessibilityExtraLarge), 3)
    }

    func testHourGroupDisplayHourAndNext() {
        let group = SubwayTimetableHourGroup(hour: 24, title: "00", accessibilityLabel: "00", rows: [row(minute: 3, isNext: true)])
        XCTAssertEqual(group.displayHour, 0)
        XCTAssertTrue(group.hasNext)
        XCTAssertEqual(group.rows[0].minuteText, "03")
    }

    func testMergedDownHeaderHasLegend() {
        let down = header(line: .line4, heading: .down)
        let up = header(line: .line4, heading: .up)
        XCTAssertGreaterThan(down.fittingHeight(width: 390), up.fittingHeight(width: 390))
    }

    func testHiddenPastCountAddsFoldButton() {
        let normal = header(line: .line4, heading: .up, hiddenPastCount: 0)
        let folded = header(line: .line4, heading: .up, hiddenPastCount: 3)
        // 6 above (the pinned segment already leaves 10 below it, 16 in all as on Android) + 44 button.
        XCTAssertGreaterThanOrEqual(folded.fittingHeight(width: 390) - normal.fittingHeight(width: 390), 6 + 44 - 1)
    }

    func testLoadingShowsSkeletonAndDisablesSegment() {
        let loading = header(line: .suin, heading: .up, isLoading: true)
        let ready = header(line: .suin, heading: .up)
        XCTAssertGreaterThan(loading.fittingHeight(width: 390), ready.fittingHeight(width: 390) + 5 * 52)
        XCTAssertFalse(loading.segment.isUserInteractionEnabled)
        XCTAssertTrue(ready.segment.isUserInteractionEnabled)
        XCTAssertEqual(ready.segment.button(at: 1)?.accessibilityIdentifier, "subway.timetable.day.1")
    }

    func testFailedShowsErrorBlockWithoutFold() {
        let failed = header(line: .line4, heading: .up, isFailed: true, hiddenPastCount: 3)
        let ready = header(line: .line4, heading: .up)
        XCTAssertGreaterThan(failed.fittingHeight(width: 390), ready.fittingHeight(width: 390) + 72)
    }

    private func blockHeight(rows count: Int) -> CGFloat {
        let cell = SubwayTimetableHourBlockCell(style: .default, reuseIdentifier: nil)
        let group = SubwayTimetableHourGroup(
            hour: 8, title: "08", accessibilityLabel: "08", rows: (0 ..< count).map { row(minute: $0 * 10) }
        )
        cell.configure(group, showsDivider: true, merged: false)
        return fit(cell.contentView, width: 390).height
    }

    private func fit(_ view: UIView, width: CGFloat) -> CGSize {
        view.setNeedsLayout()
        view.layoutIfNeeded()
        return view.systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
    }

    private func header(
        line: SubwayLine,
        heading: SubwayHeadingEnum,
        isLoading: Bool = false,
        isFailed: Bool = false,
        hiddenPastCount: Int = 0
    ) -> SubwayTimetableHeaderView {
        let view = SubwayTimetableHeaderView()
        view.configure(
            line: line, heading: heading, day: .weekdays,
            isLoading: isLoading, isFailed: isFailed, hiddenPastCount: hiddenPastCount
        )
        return view
    }

    private func row(minute: Int, isPast: Bool = false, isNext: Bool = false) -> SubwayTimetableRowModel {
        SubwayTimetableRowModel(
            timeText: String(format: "08:%02d", minute),
            destination: "당고개행",
            line: .line4,
            isPast: isPast,
            isNext: isNext,
            nextText: nil,
            isFirst: false,
            isLast: false,
            accessibilityLabel: "08:\(minute) 당고개",
            terminalName: "당고개"
        )
    }
}
