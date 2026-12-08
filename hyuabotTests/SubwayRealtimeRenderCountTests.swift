//
//  SubwayRealtimeRenderCountTests.swift
//  hyuabotTests
//
//  How many row views a 15 s subway poll rebuilds. Each poll renders three times (two transfer relays and
//  the response handler), so the same trains must keep the rows already on screen.
//

@testable import hyuabot
import XCTest

@MainActor
final class SubwayRealtimeRenderCountTests: XCTestCase {
    private func row(_ destination: String, minutes: Int) -> SubwayArrivalRowModel {
        SubwayArrivalRowModel(
            destination: destination, minutesText: "\(minutes)분", subtitle: nil, isRealtime: true, isSoon: false,
            isLast: false, accessibilityLabel: "\(destination) \(minutes)분", minutes: minutes
        )
    }

    private func sections(firstUpMinutes: Int = 2) -> [SubwaySectionContent] {
        [
            SubwaySectionContent(
                badge: .line(.line4), title: "당고개 방면", timetable: nil,
                rows: .arrivals([row("당고개", minutes: firstUpMinutes), row("진접", minutes: 7)]), emptyMessage: ""
            ),
            SubwaySectionContent(
                badge: .line(.line4), title: "오이도 방면", timetable: nil,
                rows: .arrivals([row("오이도", minutes: 1), row("안산", minutes: 6)]), emptyMessage: ""
            ),
        ]
    }

    private func rowViews(in view: UIView) -> Set<ObjectIdentifier> {
        var found = Set<ObjectIdentifier>()
        func walk(_ node: UIView) {
            if node is SubwayArrivalRowView { found.insert(ObjectIdentifier(node)) }
            node.subviews.forEach(walk)
        }
        walk(view)
        return found
    }

    private func makeView() -> SubwayRealtimeContentView {
        let view = SubwayRealtimeContentView()
        view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        return view
    }

    func testPollWithSameTrainsKeepsEveryRow() {
        let view = makeView()
        view.render(tab: .line4, isLoading: false, sections: sections())
        let before = rowViews(in: view)

        for _ in 0 ..< 3 { view.render(tab: .line4, isLoading: false, sections: sections()) }

        let rebuilt = rowViews(in: view).subtracting(before).count
        ReloadCounter.report("[render] subway: 15 s poll, same trains -> row views rebuilt = \(rebuilt) of \(before.count)")
        XCTAssertEqual(rebuilt, 0)
    }

    func testOneChangedTrainRebuildsOnlyItsCard() {
        let view = makeView()
        view.render(tab: .line4, isLoading: false, sections: sections())
        let before = rowViews(in: view)

        for _ in 0 ..< 3 { view.render(tab: .line4, isLoading: false, sections: sections(firstUpMinutes: 3)) }

        let rebuilt = rowViews(in: view).subtracting(before).count
        ReloadCounter.report("[render] subway: 15 s poll, one train changed -> row views rebuilt = \(rebuilt) of \(before.count)")
        XCTAssertLessThanOrEqual(rebuilt, 2)
    }
}
