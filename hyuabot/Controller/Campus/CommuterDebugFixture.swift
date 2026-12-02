//
//  CommuterDebugFixture.swift
//  hyuabot
//

import Foundation

#if DEBUG
enum CommuterDebugFixture {
    enum Mode: String, CaseIterable {
        case standard
        case five
        case from
        case loading
        case noLocation
        case vacation
        case weekend
        case error
        case refresh
        case locationOff
        case manualRoute
    }

    struct Scenario {
        let routes: [CommuterRoute]
        let context: CommuterServiceContext?
        var load: CommuterLoad = .idle
        var failed = false
        var locationGranted = true
        var selection = CommuterSelection.auto
    }

    static var activeMode: Mode? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-commuterFixture"),
              arguments.indices.contains(arguments.index(after: index)) else { return nil }
        return Mode(rawValue: arguments[arguments.index(after: index)])
    }

    static let routes: [CommuterRoute] = CommuterDesignRoutes.all

    private static let endDay = CommuterBusLogic.day(year: 2026, month: 12, day: 21)
    private static let jamsil = ShuttleGeoCoordinate(latitude: 37.5162, longitude: 127.0998)

    /// A Monday in the semester at `nowMinutes`, optionally near `location`.
    private static func monday(_ nowMinutes: Int, _ location: ShuttleGeoCoordinate?) -> CommuterServiceContext {
        context(day: CommuterBusLogic.day(year: 2026, month: 11, day: 9), nowMinutes: nowMinutes,
                periodEndDay: endDay, userLocation: location)
    }

    static func scenario(_ mode: Mode) -> Scenario {
        let standard = monday(398, jamsil)
        switch mode {
        case .standard:
            return Scenario(routes: routes, context: standard)
        case .five:
            return Scenario(routes: routes, context: monday(439, ShuttleGeoCoordinate(latitude: 37.3270, longitude: 127.1092)))
        case .from:
            return Scenario(routes: routes, context: monday(1045, ShuttleGeoCoordinate(latitude: 37.2993, longitude: 126.8342)))
        case .loading:
            return Scenario(routes: routes, context: standard, load: .first)
        case .noLocation:
            return Scenario(routes: routes, context: monday(420, nil))
        case .error:
            return Scenario(routes: [], context: nil, failed: true)
        case .refresh:
            return Scenario(routes: routes, context: standard, load: .refresh)
        case .locationOff:
            return Scenario(routes: routes, context: monday(398, nil), locationGranted: false)
        case .manualRoute:
            return Scenario(routes: routes, context: standard, selection: CommuterSelection(routeName: "5", expanded: false))
        case .vacation:
            return Scenario(
                routes: routes,
                context: context(day: CommuterBusLogic.day(year: 2026, month: 12, day: 28), nowMinutes: 420,
                                 periodType: "vacation_session",
                                 periodEndDay: CommuterBusLogic.day(year: 2027, month: 1, day: 15),
                                 nextRunDay: CommuterBusLogic.day(year: 2027, month: 3, day: 2),
                                 userLocation: jamsil)
            )
        case .weekend:
            return Scenario(
                routes: routes,
                context: context(day: CommuterBusLogic.day(year: 2026, month: 11, day: 7), nowMinutes: 620,
                                 periodEndDay: endDay, userLocation: jamsil)
            )
        }
    }

    private static func context(
        day: Date,
        nowMinutes: Int,
        periodType: String = "semester",
        periodEndDay: Date,
        nextRunDay: Date? = nil,
        userLocation: ShuttleGeoCoordinate?
    ) -> CommuterServiceContext {
        CommuterServiceContext(
            date: day,
            nowMinutes: nowMinutes,
            periodType: periodType,
            periodEndDay: periodEndDay,
            holidayType: nil,
            nextRunDay: nextRunDay,
            userLocation: userLocation
        )
    }
}
#endif
