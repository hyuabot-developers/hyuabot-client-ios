//
//  CampusDebugFixture.swift
//  hyuabot
//
//  Android CampusFixture.kt: fixed Campus boards for `hyuabot://debug/campus?state=` and tests. No network.
//

import Foundation

enum CampusDebugFixture {
    static let events = [
        CampusEvent(id: 1, title: "2학기 수강 정정 기간", category: "학사", start: "2026-11-20", end: "2026-11-22", badge: .ongoing),
        CampusEvent(id: 2, title: "기말고사 수강 신청", category: "수강", start: "2026-11-23", end: "2026-11-27", badge: .days(3)),
        CampusEvent(id: 3, title: "교환학생 프로그램 설명회", category: "국제", start: "2026-11-24", end: "2026-11-24", badge: .days(4))
    ]

    private static let bus = CampusCommuterHero(
        routeName: "4", routeSummary: "천호/잠실/성남/수내", running: true,
        departTime: "06:46", departStop: "잠실5단지A 528동", arriveTime: "08:30", arriveStop: "ERICA 민주광장"
    )

    /// ERICA, commuter bus running, upcoming-events card with three rows.
    static let commuter = CampusScreenState(
        campusID: CampusLogic.ericaCampusID, hero: .commuter(bus), events: events, showsEventCard: true
    )

    /// Seoul: events hero, no events card.
    static let seoul = CampusScreenState(
        campusID: 1, hero: .events(first: events[0], rest: Array(events.dropFirst())), events: events
    )

    /// A from-campus bus that has left campus: the hero stays with the departure struck through.
    static let departed: CampusScreenState = {
        var state = commuter
        state.hero = .commuter(CampusCommuterHero(
            routeName: "D", routeSummary: bus.routeSummary, running: false,
            departTime: "17:40", departStop: "ERICA 민주광장", arriveTime: "19:00", arriveStop: "잠실5단지A 528동",
            departed: true
        ))
        return state
    }()

    static let loading: CampusScreenState = {
        var state = commuter
        state.hero = .loading
        return state
    }()

    static let failed: CampusScreenState = {
        var state = commuter
        state.hero = .failed
        return state
    }()

    /// ERICA on a day without service: events hero.
    static let commuterOff = CampusScreenState(
        campusID: CampusLogic.ericaCampusID, hero: .events(first: events[0], rest: Array(events.dropFirst())), events: events
    )

    static func state(named name: String) -> CampusScreenState? {
        switch name {
        case "commuter": commuter
        case "departed": departed
        case "seoul": seoul
        case "loading": loading
        case "failed": failed
        case "commuterOff": commuterOff
        default: nil
        }
    }
}
