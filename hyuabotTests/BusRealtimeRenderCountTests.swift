//
//  BusRealtimeRenderCountTests.swift
//  hyuabotTests
//
//  How many card and row views a 15 s bus poll rebuilds. Each poll calls `render` about three times
//  (relay, loading flag, response handler), so the same content must keep the views it already has.
//

@testable import hyuabot
import XCTest

@MainActor
final class BusRealtimeRenderCountTests: XCTestCase {
    private let specs = [
        BusRealtimeSectionSpec(stopID: 216_000_379, routes: [216_000_068], routeNames: ["3102"], stopName: "한양대게스트하우스"),
        BusRealtimeSectionSpec(stopID: 216_000_719, routes: [216_000_026], routeNames: ["10-1"], stopName: "한양대정문"),
    ]

    private func row(_ route: String, minutes: Int) -> BusArrivalRowModel {
        BusArrivalRowModel(
            route: route, isRealtime: true, primary: .stopsBefore(3), remaining: .minutes(minutes),
            seats: .available(3), isLowFloor: false, destinationArrival: nil, destinationName: nil, minutes: minutes
        )
    }

    private func contents(secondMinutes: Int = 9) -> [BusSectionContent] {
        [
            BusSectionContent(
                routeNames: ["3102"], stopName: "한양대게스트하우스",
                rows: [row("3102", minutes: 4), row("3102", minutes: 21)], isLoading: false
            ),
            BusSectionContent(
                routeNames: ["10-1"], stopName: "한양대정문",
                rows: [row("10-1", minutes: secondMinutes), row("10-1", minutes: 30)], isLoading: false
            ),
        ]
    }

    private func makeView() -> BusRealtimeContentView {
        let view = BusRealtimeContentView()
        view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        return view
    }

    private func render(_ view: BusRealtimeContentView, _ contents: [BusSectionContent]) {
        let top = BusRealtimeTopState.hero(BusDisplayLogic.heroEntries(cards: zip(specs, contents).map { ($0.stopID, $1.rows) }))
        view.render(tab: .seoul, specs: specs, contents: contents, top: top)
    }

    /// Card and row views currently in the content view.
    private func cardAndRowViews(in view: UIView) -> Set<ObjectIdentifier> {
        var found = Set<ObjectIdentifier>()
        func walk(_ node: UIView) {
            if node is BusSectionCardView || node is BusArrivalRowView { found.insert(ObjectIdentifier(node)) }
            node.subviews.forEach(walk)
        }
        walk(view)
        return found
    }

    func testPollWithSameArrivalsKeepsEveryView() {
        let view = makeView()
        render(view, contents())
        let before = cardAndRowViews(in: view)

        // One poll: the relay, the loading flag and the response handler each render.
        for _ in 0 ..< 3 { render(view, contents()) }

        let rebuilt = cardAndRowViews(in: view).subtracting(before).count
        ReloadCounter.report("[render] bus: 15 s poll, same arrivals -> card/row views rebuilt = \(rebuilt) of \(before.count)")
        XCTAssertEqual(rebuilt, 0)
    }

    func testOneChangedArrivalRebuildsOnlyItsCard() {
        let view = makeView()
        render(view, contents())
        let before = cardAndRowViews(in: view)

        for _ in 0 ..< 3 { render(view, contents(secondMinutes: 8)) }

        let rebuilt = cardAndRowViews(in: view).subtracting(before).count
        ReloadCounter.report("[render] bus: 15 s poll, one arrival changed -> card/row views rebuilt = \(rebuilt) of \(before.count)")
        // The first card and its rows stay; only the second card's rows may be rebuilt.
        XCTAssertLessThanOrEqual(rebuilt, 2)
    }

    /// Cards are now reused across polls, so a card that went loading → rows → empty → rows must look like a new one.
    func testReusedCardMatchesAFreshCard() {
        let rows = contents()[0]
        let reused = BusSectionCardView()
        for content in [
            BusSectionContent(routeNames: ["3102"], stopName: "한양대게스트하우스", rows: [], isLoading: true),
            rows,
            BusSectionContent(routeNames: ["3102"], stopName: "한양대게스트하우스", rows: [], isLoading: false),
            rows,
        ] { reused.configure(content) }
        let fresh = BusSectionCardView()
        fresh.configure(rows)

        XCTAssertEqual(rowCount(in: reused), rowCount(in: fresh))
        XCTAssertEqual(height(of: reused), height(of: fresh), accuracy: 0.5)
    }

    func testReusedNoticeCarouselRestartsRotationAfterStop() {
        let carousel = NoticeCarouselView()
        let notices = [Notice(title: "a", url: "https://a"), Notice(title: "b", url: "https://b")]
        carousel.setupUI(with: notices)
        carousel.stopAutoScroll()   // the screen disappeared

        carousel.setupUI(with: notices)   // it came back and the poll returned the same notices

        let timer = Mirror(reflecting: carousel).children.first { $0.label == "timer" }?.value as? Timer
        XCTAssertNotNil(timer, "rotation must resume when the same notices arrive again")
    }

    private func rowCount(in view: UIView) -> Int {
        (view is BusArrivalRowView ? 1 : 0) + view.subviews.reduce(0) { $0 + rowCount(in: $1) }
    }

    private func height(of card: UIView) -> CGFloat {
        card.systemLayoutSizeFitting(
            CGSize(width: 370, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
        ).height
    }
}
