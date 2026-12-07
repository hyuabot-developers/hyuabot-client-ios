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
        /// A Saturday afternoon at campus: no service, D 하교 picked, the campus stop near me.
        case off
        /// 17:50 on a weekday at campus: route D left at 17:40 ("이미 출발").
        case departed
        case error
    }

    struct Scenario {
        let routes: [CommuterRoute]
        let context: CommuterServiceContext
        let isLoading: Bool
        var failed = false
        var selection = CommuterSelection.auto
    }

    /// ERICA 본관 앞, the boarding stop of the from-campus routes.
    private static let campus = ShuttleGeoCoordinate(latitude: 37.2984, longitude: 126.8336)

    /// Set by the `hyuabot://debug/commuter?fixture=` link; wins over the launch argument.
    @MainActor static var overrideMode: Mode?

    @MainActor static var activeMode: Mode? {
        if let overrideMode { return overrideMode }
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-commuterFixture"),
              arguments.indices.contains(arguments.index(after: index)) else { return nil }
        return Mode(rawValue: arguments[arguments.index(after: index)])
    }

    static let routes: [CommuterRoute] = CommuterDesignRoutes.all

    static func scenario(_ mode: Mode) -> Scenario {
        let monday = CommuterBusLogic.day(year: 2026, month: 11, day: 9)
        let saturday = CommuterBusLogic.day(year: 2026, month: 11, day: 7)
        let jamsil = ShuttleGeoCoordinate(latitude: 37.5162, longitude: 127.0998)
        func onDay(_ day: Date, _ nowMinutes: Int, _ location: ShuttleGeoCoordinate?) -> Scenario {
            Scenario(routes: routes,
                     context: context(day: day, nowMinutes: nowMinutes, userLocation: location),
                     isLoading: false)
        }
        let standard = context(day: monday, nowMinutes: 398, userLocation: jamsil)

        switch mode {
        case .standard:
            return Scenario(routes: routes, context: standard, isLoading: false)
        case .five:
            return onDay(monday, 439, ShuttleGeoCoordinate(latitude: 37.3270, longitude: 127.1092))
        case .from:
            return onDay(monday, 1045, ShuttleGeoCoordinate(latitude: 37.2993, longitude: 126.8342))
        case .loading:
            return Scenario(routes: routes, context: standard, isLoading: true)
        case .noLocation:
            return onDay(monday, 420, nil)
        case .vacation:
            return Scenario(
                routes: routes,
                context: context(day: CommuterBusLogic.day(year: 2026, month: 12, day: 28), nowMinutes: 420,
                                 periodType: "vacation_session",
                                 userLocation: ShuttleGeoCoordinate(latitude: 37.5162, longitude: 127.0998)),
                isLoading: false
            )
        case .off:
            return onDay(saturday, 1020, campus)
        case .departed:
            return onDay(monday, 1070, campus)
        case .error:
            return Scenario(routes: [], context: standard, isLoading: false, failed: true)
        case .weekend:
            return onDay(saturday, 620, jamsil)
        }
    }

    private static func context(
        day: Date,
        nowMinutes: Int,
        periodType: String = "semester",
        userLocation: ShuttleGeoCoordinate?
    ) -> CommuterServiceContext {
        CommuterServiceContext(
            date: day,
            nowMinutes: nowMinutes,
            periodType: periodType,
            holidayType: nil,
            userLocation: userLocation
        )
    }
}
#endif
