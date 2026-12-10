//
//  ShuttleWeather.swift
//  hyuabot
//

import Foundation

/// The weather the shuttle header shows: a short token in the navigation bar.
struct ShuttleWeather: Equatable {
    enum Condition: String, Equatable {
        case clear = "CLEAR"
        case mostlyCloudy = "MOSTLY_CLOUDY"
        case cloudy = "CLOUDY"
        case rain = "RAIN"
        case sleet = "SLEET"
        case snow = "SNOW"

        var isPrecipitation: Bool { self == .rain || self == .sleet || self == .snow }
    }

    /// How the precipitation part of the forecast reads.
    enum Precipitation: Equatable {
        /// Clear or cloudy: nothing to call out.
        case none
        /// Observed right now.
        case now
        /// Expected to start at the given hour (0–23, Seoul).
        case startsAt(hour: Int)
        /// Expected today, with no future start time to show.
        case expected
    }

    let condition: Condition
    let precipitation: Precipitation
    /// Rounded current temperature.
    let temperature: Int?
    /// SF Symbol for the token. Part of equality so a clear evening swaps sun for moon.
    let symbolName: String
    /// After this the weather is gone, even if no newer response arrives (offline, failing polls).
    let expiresAt: Date

    /// Rain, sleet or snow make the token stand out; clear and cloudy stay quiet.
    var isEmphasized: Bool { precipitation != .none }
}

enum ShuttleWeatherLogic {
    // swiftlint:disable:next function_parameter_count
    static func make(
        expiresAt: String,
        currentTemperature: Double?,
        currentPrecipitationType: String?,
        primaryCondition: String,
        precipitationStartAt: String?,
        precipitationType: String,
        now: Date
    ) -> ShuttleWeather? {
        // The backend stops serving an expired payload, but a response can outlive its expiry between polls.
        guard let expiry = expiresAt.toZonedDateTimeOrNil(), expiry > now else { return nil }
        let temperature = currentTemperature.map { Int($0.rounded()) }
        func weather(_ condition: ShuttleWeather.Condition, _ precipitation: ShuttleWeather.Precipitation) -> ShuttleWeather {
            ShuttleWeather(
                condition: condition,
                precipitation: precipitation,
                temperature: temperature,
                symbolName: symbolName(for: condition, now: now),
                expiresAt: expiry
            )
        }
        if let current = currentPrecipitationType.flatMap(ShuttleWeather.Condition.init(rawValue:)), current.isPrecipitation {
            return weather(current, .now)
        }
        if let forecast = ShuttleWeather.Condition(rawValue: precipitationType), forecast.isPrecipitation,
           let start = precipitationStartAt?.toZonedDateTimeOrNil(), start > now {
            return weather(forecast, .startsAt(hour: seoulHour(start)))
        }
        guard let primary = ShuttleWeather.Condition(rawValue: primaryCondition) else {
            // An unknown condition still shows the temperature, under a neutral cloud.
            return temperature == nil ? nil : weather(.cloudy, .none)
        }
        return weather(primary, primary.isPrecipitation ? .expected : .none)
    }

    /// nil once [weather] has expired, so a failed or not-yet-finished poll never shows stale weather.
    static func unexpired(_ weather: ShuttleWeather?, now: Date) -> ShuttleWeather? {
        guard let weather, weather.expiresAt > now else { return nil }
        return weather
    }

    /// SF Symbol for the token. Clear and mostly cloudy nights show the moon.
    static func symbolName(for condition: ShuttleWeather.Condition, now: Date) -> String {
        switch condition {
        case .clear: isNight(now) ? "moon.stars.fill" : "sun.max.fill"
        case .mostlyCloudy: isNight(now) ? "cloud.moon.fill" : "cloud.sun.fill"
        case .cloudy: "cloud.fill"
        case .rain: "cloud.rain.fill"
        case .sleet: "cloud.sleet.fill"
        case .snow: "cloud.snow.fill"
        }
    }

    /// "4°", "4° · 비" or just "비"; nil when there is nothing to say. Timing ("15시부터", "예보") stays in the accessibility label.
    static func tokenText(_ weather: ShuttleWeather) -> String? {
        let parts = [
            weather.temperature.map { String(format: String(localized: "shuttle.weather.temperature.%lld"), $0) },
            weather.precipitation == .none ? nil : conditionName(weather.condition),
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The token is terse, so VoiceOver gets the full description.
    static func accessibilityLabel(_ weather: ShuttleWeather) -> String {
        [
            String(localized: "shuttle.weather.a11y.title"),
            weather.temperature.map { String(format: String(localized: "shuttle.weather.a11y.temperature.%lld"), $0) },
            precipitationText(weather) ?? conditionName(weather.condition),
        ].compactMap { $0 }.joined(separator: ", ")
    }

    private static func precipitationText(_ weather: ShuttleWeather) -> String? {
        switch weather.precipitation {
        case .none:
            nil
        case .now:
            conditionName(weather.condition)
        case let .startsAt(hour):
            String(format: startsAtFormat(weather.condition), hour)
        case .expected:
            expectedText(weather.condition)
        }
    }

    // Literal keys so the string catalog sees each one in use.
    private static func conditionName(_ condition: ShuttleWeather.Condition) -> String {
        switch condition {
        case .clear: String(localized: "shuttle.weather.condition.clear")
        case .mostlyCloudy: String(localized: "shuttle.weather.condition.mostly_cloudy")
        case .cloudy: String(localized: "shuttle.weather.condition.cloudy")
        case .rain: String(localized: "shuttle.weather.condition.rain")
        case .sleet: String(localized: "shuttle.weather.condition.sleet")
        case .snow: String(localized: "shuttle.weather.condition.snow")
        }
    }

    private static func startsAtFormat(_ condition: ShuttleWeather.Condition) -> String {
        switch condition {
        case .sleet: String(localized: "shuttle.weather.from.sleet.%lld")
        case .snow: String(localized: "shuttle.weather.from.snow.%lld")
        case .rain, .clear, .mostlyCloudy, .cloudy: String(localized: "shuttle.weather.from.rain.%lld")
        }
    }

    private static func expectedText(_ condition: ShuttleWeather.Condition) -> String {
        switch condition {
        case .sleet: String(localized: "shuttle.weather.forecast.sleet")
        case .snow: String(localized: "shuttle.weather.forecast.snow")
        case .rain, .clear, .mostlyCloudy, .cloudy: String(localized: "shuttle.weather.forecast.rain")
        }
    }

    private static let seoul = TimeZone(identifier: "Asia/Seoul") ?? .current

    private static func seoulHour(_ date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = seoul
        return calendar.component(.hour, from: date)
    }

    private static func isNight(_ date: Date) -> Bool {
        let hour = seoulHour(date)
        return hour < 6 || hour >= 18
    }
}
