//
//  ShuttleWeatherTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

@MainActor
final class ShuttleWeatherTests: XCTestCase {
    /// 2026-12-10 10:30 in Seoul.
    private let now = Date(timeIntervalSince1970: 1_796_866_200)

    private func make(
        expiresAt: String = "2026-12-10T02:20:00.000Z",
        temperature: Double? = 3.6,
        current: String? = "NONE",
        primary: String = "CLEAR",
        startAt: String? = nil,
        type: String = "NONE",
        now: Date? = nil
    ) -> ShuttleWeather? {
        ShuttleWeatherLogic.make(
            expiresAt: expiresAt,
            currentTemperature: temperature,
            currentPrecipitationType: current,
            primaryCondition: primary,
            precipitationStartAt: startAt,
            precipitationType: type,
            now: now ?? self.now
        )
    }

    func testExpiredPayloadShowsNothing() {
        XCTAssertNil(make(expiresAt: "2026-12-10T01:00:00.000Z"))
        XCTAssertNil(make(expiresAt: "not a date"))
    }

    func testClearDayIsQuietWithRoundedTemperature() throws {
        let weather = try XCTUnwrap(make())
        XCTAssertEqual(weather.condition, .clear)
        XCTAssertEqual(weather.precipitation, ShuttleWeather.Precipitation.none)
        XCTAssertEqual(weather.temperature, 4)
        XCTAssertEqual(weather.symbolName, "sun.max.fill")
        XCTAssertFalse(weather.isEmphasized)
        XCTAssertEqual(weather.expiresAt, "2026-12-10T02:20:00.000Z".toZonedDateTimeOrNil())
    }

    func testClearNightShowsMoon() throws {
        let evening = try XCTUnwrap("2026-12-10T10:00:00.000Z".toZonedDateTimeOrNil())
        let weather = try XCTUnwrap(make(expiresAt: "2026-12-10T11:00:00.000Z", now: evening))
        XCTAssertEqual(weather.symbolName, "moon.stars.fill")
    }

    func testObservedPrecipitationWinsOverForecast() throws {
        let weather = try XCTUnwrap(make(current: "SNOW", primary: "RAIN", startAt: "2026-12-10T06:00:00.000Z", type: "RAIN"))
        XCTAssertEqual(weather.condition, .snow)
        XCTAssertEqual(weather.precipitation, .now)
        XCTAssertTrue(weather.isEmphasized)
    }

    func testFutureStartGivesSeoulHour() throws {
        let weather = try XCTUnwrap(make(primary: "RAIN", startAt: "2026-12-10T06:00:00.000Z", type: "RAIN"))
        XCTAssertEqual(weather.condition, .rain)
        XCTAssertEqual(weather.precipitation, .startsAt(hour: 15))
        XCTAssertEqual(weather.symbolName, "cloud.rain.fill")
    }

    /// Production on 2026-12-10: rain forecast from the current hour, nothing observed yet.
    func testPastStartFallsBackToExpected() throws {
        let weather = try XCTUnwrap(make(primary: "RAIN", startAt: "2026-12-10T00:00:00.000Z", type: "RAIN"))
        XCTAssertEqual(weather.condition, .rain)
        XCTAssertEqual(weather.precipitation, .expected)
    }

    func testUnknownConditionKeepsTemperatureOrHides() throws {
        XCTAssertEqual(try XCTUnwrap(make(primary: "FOG")).condition, .cloudy)
        XCTAssertNil(make(temperature: nil, primary: "FOG"))
    }

    func testMostlyCloudyIsKnownAndQuiet() throws {
        let weather = try XCTUnwrap(make(temperature: nil, primary: "MOSTLY_CLOUDY"))
        XCTAssertEqual(weather.condition, .mostlyCloudy)
        XCTAssertFalse(weather.isEmphasized)
        XCTAssertEqual(weather.symbolName, "cloud.sun.fill")
        XCTAssertNil(ShuttleWeatherLogic.tokenText(weather))
        let name = String(localized: "shuttle.weather.condition.mostly_cloudy")
        XCTAssertTrue(ShuttleWeatherLogic.accessibilityLabel(weather).contains(name))
    }

    func testUnexpiredDropsWeatherAtExpiry() throws {
        let weather = try XCTUnwrap(make())
        XCTAssertEqual(ShuttleWeatherLogic.unexpired(weather, now: weather.expiresAt.addingTimeInterval(-1)), weather)
        XCTAssertNil(ShuttleWeatherLogic.unexpired(weather, now: weather.expiresAt))
        XCTAssertNil(ShuttleWeatherLogic.unexpired(nil, now: weather.expiresAt))
    }

    func testTokenAndAccessibilityText() throws {
        let clear = try XCTUnwrap(make())
        XCTAssertEqual(ShuttleWeatherLogic.tokenText(clear), String(format: String(localized: "shuttle.weather.temperature.%lld"), 4))
        let label = ShuttleWeatherLogic.accessibilityLabel(clear)
        XCTAssertTrue(label.contains(String(localized: "shuttle.weather.condition.clear")))

        let rain = try XCTUnwrap(make(temperature: nil, primary: "RAIN", startAt: "2026-12-10T06:00:00.000Z", type: "RAIN"))
        XCTAssertEqual(ShuttleWeatherLogic.tokenText(rain), String(localized: "shuttle.weather.condition.rain"))
        let rainFrom = String(format: String(localized: "shuttle.weather.from.rain.%lld"), 15)
        XCTAssertTrue(ShuttleWeatherLogic.accessibilityLabel(rain).contains(rainFrom))
    }

    func testTokenShowsAndHides() throws {
        let token = ShuttleWeatherTokenView()
        XCTAssertTrue(token.isHidden)
        token.configure(try XCTUnwrap(make(current: "RAIN")))
        XCTAssertFalse(token.isHidden)
        XCTAssertTrue(token.isAccessibilityElement)
        XCTAssertNotNil(token.accessibilityLabel)
        token.configure(nil)
        XCTAssertTrue(token.isHidden)
    }
}
