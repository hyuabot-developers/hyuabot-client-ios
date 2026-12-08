//
//  RefreshFABTests.swift
//  hyuabotTests
//
//  The refresh button changes every second (the countdown) and on every fetch (seconds ↔ arrow). Those updates must
//  stay inside the button and not lay out the screen hosting it.
//

@testable import hyuabot
import SnapKit
import XCTest

@MainActor
final class RefreshFABTests: XCTestCase {
    private final class LayoutCountingView: UIView {
        var layoutCount = 0

        override func layoutSubviews() {
            super.layoutSubviews()
            layoutCount += 1
        }
    }

    private var window: UIWindow?

    override func tearDown() {
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    private func makeHost() -> (LayoutCountingView, RefreshFAB) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let host = LayoutCountingView(frame: window.bounds)
        window.addSubview(host)
        window.isHidden = false
        self.window = window
        let fab = RefreshFAB()
        host.addSubview(fab)
        fab.snp.makeConstraints { $0.trailing.bottom.equalToSuperview().inset(RefreshFAB.margin) }
        host.layoutIfNeeded()
        host.layoutCount = 0
        return (host, fab)
    }

    func testCountdownAndFetchChangesDoNotLayOutTheHost() {
        let (host, fab) = makeHost()

        fab.apply(.init(isFetching: true, nextFireDate: nil, interval: 15))
        host.layoutIfNeeded()
        fab.apply(.init(isFetching: false, nextFireDate: Date().addingTimeInterval(15), interval: 15))
        host.layoutIfNeeded()
        fab.apply(.init(isFetching: false, nextFireDate: Date().addingTimeInterval(9), interval: 15))
        host.layoutIfNeeded()
        fab.apply(.init(isFetching: true, nextFireDate: nil, interval: 15))
        host.layoutIfNeeded()

        XCTAssertEqual(host.layoutCount, 0)
    }

    func testToneChangeDoesNotLayOutTheHost() {
        let (host, fab) = makeHost()
        fab.tone = SettingsStyle.Android.busRedTone
        host.layoutIfNeeded()
        XCTAssertEqual(host.layoutCount, 0)
    }
}
