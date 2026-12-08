//
//  ReadingRoomRenderCountTests.swift
//  hyuabotTests
//
//  A 15 s reading-room poll that returns the same rooms must not reload the list
//  (it used to reload twice: once for the rooms, once for the loading flag).
//

@testable import hyuabot
import RxRelay
import XCTest

@MainActor
final class ReadingRoomRenderCountTests: XCTestCase {
    override func tearDown() {
        ReloadCounter.clearScope()
        super.tearDown()
    }

    func testPollWithSameRoomsDoesNotReload() throws {
        ReloadCounter.install()
        let screen = ReadingRoomVC()
        screen.loadViewIfNeeded()
        ReloadCounter.scope(to: screen)
        screen.roomSubject.accept([])
        ReloadCounter.reset()

        // One poll with the same answer: rooms, then the loading flag set to false again.
        screen.roomSubject.accept([])
        try XCTUnwrap(loadingFlag(of: screen), "ReadingRoomVC.isLoading was renamed").accept(false)

        ReloadCounter.report("[render] reading room: 15 s poll, same rooms -> table reloads = \(ReloadCounter.tables)")
        XCTAssertEqual(ReloadCounter.tables, 0)
    }

    /// The screen's private loading relay, which the fetch handler sets to false after every poll.
    private func loadingFlag(of screen: ReadingRoomVC) -> BehaviorRelay<Bool>? {
        Mirror(reflecting: screen).children.first { $0.label == "isLoading" }?.value as? BehaviorRelay<Bool>
    }
}
