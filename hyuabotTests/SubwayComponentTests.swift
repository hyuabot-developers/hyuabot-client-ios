//
//  SubwayComponentTests.swift
//  hyuabotTests
//
@testable import hyuabot
import XCTest

@MainActor
final class SubwayComponentTests: XCTestCase {
    // Android SubwayBadge is 22 (was 24 on iOS); the large variant stays 28.
    func testBadgeSizesAndLongLabel() {
        let regular = SubwayLineBadgeView(size: .regular)
        regular.configure(.line(.line4))
        XCTAssertEqual(fit(regular).height, 22, accuracy: 1)
        XCTAssertEqual(fit(regular).width, 22, accuracy: 1)
        let large = SubwayLineBadgeView(size: .large)
        large.configure(.line(.line4))
        XCTAssertEqual(fit(large).height, 28, accuracy: 1)
        XCTAssertEqual(fit(large).width, 28, accuracy: 1)
        let suin = SubwayLineBadgeView(size: .regular)
        suin.configure(.line(.suin))
        XCTAssertEqual(fit(suin).height, 22, accuracy: 1)
        XCTAssertGreaterThan(fit(suin).width, 22)
    }

    func testSegmentHeightAndAccessibilityIdentifier() throws {
        let view = SubwaySegmentView(buttonIdentifierPrefix: "viewpager.tab")
        view.configure(items: [item("1"), item("2"), item("3")], selected: 0)
        XCTAssertEqual(fit(view).height, 44, accuracy: 1)
        XCTAssertEqual(try XCTUnwrap(view.button(at: 2)).accessibilityIdentifier, "viewpager.tab.2")
    }

    func testGridSegmentWrapsIntoRows() throws {
        let segment = SubwaySegmentView(buttonIdentifierPrefix: "viewpager.tab", columns: 3)
        segment.configure(items: (1...6).map { item("\($0)") }, selected: 0)
        segment.frame = CGRect(x: 0, y: 0, width: 358, height: 84)
        segment.layoutIfNeeded()
        let b0 = try XCTUnwrap(segment.button(at: 0))
        let b3 = try XCTUnwrap(segment.button(at: 3))
        XCTAssertEqual(try XCTUnwrap(segment.button(at: 5)).accessibilityIdentifier, "viewpager.tab.5")
        let first = segment.convert(b0.bounds, from: b0)
        let fourth = segment.convert(b3.bounds, from: b3)
        XCTAssertGreaterThanOrEqual(fourth.minY, first.maxY + 4 - 0.5)
        XCTAssertLessThan(abs(fourth.minX - first.minX), 0.5)
        XCTAssertEqual(segment.systemLayoutSizeFitting(
            CGSize(width: 358, height: 0), withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height, 84)
    }

    func testSetSelectedDoesNotFireOnSelect() {
        let segment = SubwaySegmentView(buttonIdentifierPrefix: "viewpager.tab")
        segment.configure(items: [item("1"), item("2"), item("3")], selected: 0)
        var didSelect = false
        segment.onSelect = { _ in didSelect = true }
        segment.setSelected(2)
        XCTAssertFalse(didSelect)
        XCTAssertEqual(segment.selectedIndex, 2)
    }

    // Tight two-line rows (user feedback): 10 vertical padding, 1pt title/subtitle gap, min 52 (was 64 tall).
    func testArrivalSubtitleHeight() {
        let row = SubwayArrivalRowView()
        row.configure(arrival(subtitle: "곧 도착"), showsSeparator: false)
        XCTAssertGreaterThanOrEqual(fit(row).height, SubwayArrivalRowView.minimumHeight - 0.5)
        XCTAssertLessThanOrEqual(fit(row).height, 60)
    }

    func testArrivalSubtitleSitsUnderMinutes() throws {
        let row = SubwayArrivalRowView()
        row.configure(arrival(subtitle: "곧 도착"), showsSeparator: false)
        row.frame = CGRect(x: 0, y: 0, width: 375, height: SubwayArrivalRowView.minimumHeight)
        row.layoutIfNeeded()

        func findSubtitle(in view: UIView) -> UILabel? {
            if let label = view as? UILabel, label.text == "곧 도착" {
                return label
            }
            for subview in view.subviews {
                if let label = findSubtitle(in: subview) {
                    return label
                }
            }
            return nil
        }

        let subtitle = try XCTUnwrap(findSubtitle(in: row))
        let subtitleFrame = row.convert(subtitle.bounds, from: subtitle)
        XCTAssertGreaterThan(subtitleFrame.minX, row.bounds.midX)
    }

    // Android SubwayDirectionCard: a 48 header, rows that draw their own inset dividers (no header separator),
    // an empty line of at least 60, and the "전체 시간표" footer (1 divider + 44) only when a timetable exists.
    func testSectionCardEmptyAndFourArrivalHeights() {
        let empty = SubwaySectionCardView()
        empty.configure(section(rows: []))
        XCTAssertEqual(
            fit(empty).height, SubwaySectionCardView.headerHeight + SubwaySectionCardView.emptyLineHeight, accuracy: 1
        )
        let rowHeight = fit(configuredRow()).height
        let four = SubwaySectionCardView()
        four.configure(section(rows: Array(repeating: arrival(subtitle: "곧 도착"), count: 4)))
        XCTAssertEqual(fit(four).height, SubwaySectionCardView.headerHeight + 4 * rowHeight, accuracy: 1)
        let linked = SubwaySectionCardView()
        linked.configure(section(rows: Array(repeating: arrival(subtitle: "곧 도착"), count: 4), timetable: target()))
        XCTAssertEqual(
            fit(linked).height,
            SubwaySectionCardView.headerHeight + 4 * rowHeight + 1 + SubwaySectionCardView.footerHeight,
            accuracy: 1
        )
    }

    // Android: a single train that is not the last one gets a "no more trains" line under it.
    func testSingleNonLastArrivalAddsNoMoreLine() {
        let rowHeight = fit(configuredRow()).height
        let single = SubwaySectionCardView()
        single.configure(section(rows: [arrival(subtitle: "곧 도착")]))
        XCTAssertEqual(
            fit(single).height,
            SubwaySectionCardView.headerHeight + rowHeight + SubwaySectionCardView.emptyLineHeight,
            accuracy: 1
        )
    }

    // New hero: both halves render, and both-ended content reports service ended (the VC swaps in the card).
    func testHeroContentAndServiceEnded() throws {
        let live = try XCTUnwrap(SubwayHeroContent(
            sections: [section(rows: [arrival(subtitle: nil)]), section(rows: [])], line: .line4
        ))
        XCTAssertNotNil(live.up)
        XCTAssertNil(live.down)
        XCTAssertFalse(live.isServiceEnded)
        let ended = try XCTUnwrap(SubwayHeroContent(sections: [section(rows: []), section(rows: [])], line: .suin))
        XCTAssertTrue(ended.isServiceEnded)
        XCTAssertNil(SubwayHeroContent(sections: [section(rows: [])], line: .line4))
        let hero = SubwayHeroView()
        hero.configure(live)
        XCTAssertEqual(hero.accessibilityIdentifier, "subway.hero")
        XCTAssertGreaterThan(fit(hero).height, 120)
        XCTAssertGreaterThanOrEqual(fit(SubwayServiceEndedCardView()).height, 136)
    }

    func testCompactBarRevealAndAccessibility() {
        XCTAssertEqual(SubwayCompactBarView.revealProgress(contentOffsetY: 36, adjustedTopInset: 0), 0, accuracy: 0.001)
        XCTAssertEqual(SubwayCompactBarView.revealProgress(contentOffsetY: 44, adjustedTopInset: 0), 0.5, accuracy: 0.001)
        XCTAssertEqual(SubwayCompactBarView.revealProgress(contentOffsetY: 52, adjustedTopInset: 0), 1, accuracy: 0.001)
        XCTAssertEqual(SubwayCompactBarView.revealProgress(contentOffsetY: -47, adjustedTopInset: 47), 0, accuracy: 0.001)
        XCTAssertEqual(SubwayCompactBarView.revealProgress(contentOffsetY: -3, adjustedTopInset: 47), 0.5, accuracy: 0.001)
        let bar = SubwayCompactBarView(maxTitleWidth: nil)
        bar.setRevealProgress(0.4)
        XCTAssertEqual(bar.alpha, 0.4, accuracy: 0.001)
        XCTAssertTrue(bar.accessibilityElementsHidden)
        bar.setRevealProgress(1)
        XCTAssertFalse(bar.accessibilityElementsHidden)
    }

    private func fit(_ view: UIView) -> CGSize {
        view.setNeedsLayout()
        view.layoutIfNeeded()
        return view.systemLayoutSizeFitting(
            CGSize(width: 358, height: 0), withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
    }

    private func item(_ title: String) -> SubwaySegmentView.Item {
        .init(title: title, dotColors: [SubwayRouteLine.line4.color], count: nil)
    }

    private func arrival(subtitle: String?) -> SubwayArrivalRowModel {
        .init(
            destination: "인천",
            minutesText: "3분",
            subtitle: subtitle,
            isRealtime: true,
            isSoon: false,
            isLast: false,
            accessibilityLabel: "인천 3분"
        )
    }

    private func configuredRow() -> SubwayArrivalRowView {
        let row = SubwayArrivalRowView()
        row.configure(arrival(subtitle: "곧 도착"), showsSeparator: true)
        return row
    }

    private func target() -> SubwayTimetableTarget {
        .init(line: .line4, heading: .up, accessibilityLabel: "시간표")
    }

    /// A failed refetch shows the error block only while no data is loaded for the current language; it never
    /// turns an empty list into "service ended".
    func testTopStateShowsErrorOnlyWithoutDataForCurrentKeys() throws {
        let live = try XCTUnwrap(SubwayHeroContent(
            sections: [section(rows: [arrival(subtitle: nil)]), section(rows: [])], line: .line4
        ))
        let ended = try XCTUnwrap(SubwayHeroContent(sections: [section(rows: []), section(rows: [])], line: .line4))
        func top(failed: Bool, hasData: Bool, transfer: Bool = false, _ hero: SubwayHeroContent?) -> SubwayRealtimeTopState {
            SubwayRealtimeTopState.resolve(lastRequestFailed: failed, hasData: hasData, isTransfer: transfer, hero: hero)
        }
        // After a language change cleared the data, a failed fetch is an error, not "service ended".
        XCTAssertEqual(top(failed: true, hasData: false, ended), .failed)
        XCTAssertEqual(top(failed: true, hasData: false, transfer: true, nil), .failed)
        // Stale data stays on screen when a poll fails.
        XCTAssertEqual(top(failed: true, hasData: true, live), .hero(live))
        XCTAssertEqual(top(failed: false, hasData: true, ended), .serviceEnded)
        XCTAssertEqual(top(failed: false, hasData: true, transfer: true, live), SubwayRealtimeTopState.none)
        XCTAssertEqual(top(failed: false, hasData: false, nil), SubwayRealtimeTopState.none)
    }

    private func section(rows: [SubwayArrivalRowModel], timetable: SubwayTimetableTarget? = nil) -> SubwaySectionContent {
        .init(
            badge: .line(.line4),
            title: "인천 방면",
            timetable: timetable,
            rows: .arrivals(rows),
            emptyMessage: "도착 정보가 없습니다."
        )
    }
}
