//
//  SubwayComponentTests.swift
//  hyuabotTests
//
@testable import hyuabot
import XCTest

@MainActor
final class SubwayComponentTests: XCTestCase {
    func testBadgeSizesAndLongLabel() {
        let regular = SubwayLineBadgeView(size: .regular)
        regular.configure(.line4)
        XCTAssertEqual(fit(regular).height, 22, accuracy: 1)
        XCTAssertEqual(fit(regular).width, 22, accuracy: 1)
        XCTAssertEqual(regular.backgroundColor, SettingsStyle.Color.subwayLine4Surface)
        let large = SubwayLineBadgeView(size: .large)
        large.configure(.line4)
        XCTAssertEqual(fit(large).height, 28, accuracy: 1)
        XCTAssertEqual(fit(large).width, 28, accuracy: 1)
        let suin = SubwayLineBadgeView(size: .regular)
        suin.configure(.suin)
        XCTAssertEqual(fit(suin).height, 22, accuracy: 1)
        XCTAssertGreaterThan(fit(suin).width, 22)
        XCTAssertEqual(suin.backgroundColor, SettingsStyle.Color.subwaySuinBadge)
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

    func testArrivalSubtitleHeight() {
        let row = SubwayArrivalRowView()
        row.configure(arrival(subtitle: "곧 도착"))
        XCTAssertEqual(fit(row).height, 64, accuracy: 1)
    }

    func testArrivalSubtitleSitsUnderMinutes() throws {
        let row = SubwayArrivalRowView()
        row.configure(arrival(subtitle: "곧 도착"))
        row.frame = CGRect(x: 0, y: 0, width: 375, height: 64)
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

    func testSectionCardEmptyAndFourArrivalHeights() {
        let empty = SubwaySectionCardView()
        empty.configure(section(rows: []))
        XCTAssertEqual(fit(empty).height, 48 + 60, accuracy: 1)
        let four = SubwaySectionCardView()
        four.configure(section(rows: Array(repeating: arrival(subtitle: "곧 도착"), count: 4)))
        XCTAssertEqual(fit(four).height, 48 + 4 * 64, accuracy: 1)
    }

    func testLastTrainBadgeUsesPageSurfaceAndErrorText() throws {
        let row = SubwayArrivalRowView()
        row.configure(.init(
            destination: "인천", minutesText: "3분", subtitle: nil, isRealtime: true,
            isSoon: false, isLast: true, accessibilityLabel: "인천 3분"
        ))
        let badge = try XCTUnwrap(descendants(of: row).first { $0.accessibilityIdentifier == "subway.row.last" } as? UILabel)
        XCTAssertEqual(badge.layer.cornerRadius, 11)
        XCTAssertEqual(badge.backgroundColor, SettingsStyle.Color.background)
        XCTAssertEqual(badge.textColor, SettingsStyle.Color.error)
    }

    func testTransferCardDrawsRouteIconAndDropsLineName() throws {
        let card = SubwaySectionCardView()
        let leg = SubwayTransferLegModel(
            line: .line4, destination: "오이도행", lineName: "4호선", trailingText: "5분 후", isStrong: true, isSoon: false
        )
        let second = SubwayTransferLegModel(
            line: .suin, destination: "인천행", lineName: "수인분당선", trailingText: "14:21 출발", isStrong: false, isSoon: false
        )
        card.configure(.init(
            badge: .transfer(from: .line4, to: .suin),
            title: "한대앞 출발",
            timetable: nil,
            rows: .transfers([.init(first: leg, transferStation: "오이도", waitText: "4분 대기", second: second, accessibilityLabel: "a")]),
            emptyMessage: ""
        ))
        card.frame = CGRect(x: 0, y: 0, width: 358, height: 300)
        card.layoutIfNeeded()
        let icon = try XCTUnwrap(descendants(of: card).first { $0.accessibilityIdentifier == "subway.transfer.icon" })
        XCTAssertFalse(icon.isHidden)
        XCTAssertEqual(icon.bounds.size, SubwayTransferIconView.size)
        let texts = descendants(of: card).compactMap { ($0 as? UILabel)?.attributedText?.string ?? ($0 as? UILabel)?.text }
        XCTAssertFalse(texts.contains("4호선"))
        XCTAssertFalse(texts.contains("오이도"))
        XCTAssertTrue(texts.contains("4분 대기"))
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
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

    private func section(rows: [SubwayArrivalRowModel]) -> SubwaySectionContent {
        .init(
            badge: .line(.line4),
            title: "인천 방면",
            timetable: nil,
            rows: .arrivals(rows),
            emptyMessage: "도착 정보가 없습니다."
        )
    }
}
