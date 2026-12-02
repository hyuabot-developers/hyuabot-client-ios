//
//  AnalyticsConfigurationTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

final class AnalyticsConfigurationTests: XCTestCase {
    func testFirebaseAutomaticScreenReportingIsDisabled() throws {
        let infoPlist = try loadInfoPlist()

        XCTAssertEqual(infoPlist["FirebaseAutomaticScreenReportingEnabled"] as? Bool, false)
    }

    func testAnalyticsScreenNamesAreReportable() {
        for screen in AnalyticsScreen.allCases {
            XCTAssertTrue(isReportable(screen.rawValue))
        }
        XCTAssertEqual(Set(AnalyticsScreen.allCases.map(\.rawValue)).count, AnalyticsScreen.allCases.count)
    }

    func testAnalyticsItemNamesAreReportable() {
        for item in AnalyticsItem.allCases {
            XCTAssertTrue(isReportable(item.rawValue))
        }
        XCTAssertEqual(Set(AnalyticsItem.allCases.map(\.rawValue)).count, AnalyticsItem.allCases.count)
    }

    func testAnalyticsContentTypesAreReportable() {
        for type in AnalyticsContentType.allCases {
            XCTAssertTrue(isReportable(type.rawValue))
        }
        XCTAssertEqual(Set(AnalyticsContentType.allCases.map(\.rawValue)).count, AnalyticsContentType.allCases.count)
    }

    func testCommuterAnalyticsMatchAndroidCatalog() {
        XCTAssertEqual(AnalyticsScreen.commuterBus.rawValue, "commuter_bus")
        XCTAssertEqual(
            [AnalyticsItem.commuterSelectRoute, .commuterResetNearest, .commuterExpandStops, .commuterSelectMapApp].map(\.rawValue),
            ["commuter_select_route", "commuter_reset_nearest", "commuter_expand_stops", "commuter_select_map_app"]
        )
    }

    func testSelectionParametersIncludeReportableDimensions() {
        let parameters = AnalyticsManager.selectionParameters(
            .campusSelectTool,
            type: .listItem,
            name: "map",
            destinationID: "map"
        )

        XCTAssertEqual(parameters[AnalyticsParameter.schemaVersion] as? String, analyticsSchemaVersion)
        XCTAssertEqual(parameters[AnalyticsParameter.elementID] as? String, "campus_select_tool")
        XCTAssertEqual(parameters[AnalyticsParameter.elementType] as? String, "list_item")
        XCTAssertEqual(parameters[AnalyticsParameter.destinationID] as? String, "map")
    }

    func testEmptyStateEventAndKindsAreReportable() {
        XCTAssertTrue(isReportable(analyticsEventEmptyStateShown))
        for kind in [StateKind.empty, .ended, .suspended, .error, .permissionDenied] {
            XCTAssertTrue(isReportable(kind.rawValue), kind.rawValue)
        }
    }

    func testEmptyStateParametersIncludeKindAndSourceScreen() {
        let parameters = AnalyticsManager.emptyStateParameters(kind: .permissionDenied, screen: .shuttleTimetable)

        XCTAssertEqual(parameters[AnalyticsParameter.kind] as? String, "permission_denied")
        XCTAssertEqual(parameters[AnalyticsParameter.sourceScreen] as? String, "shuttle_timetable")
        XCTAssertEqual(parameters[AnalyticsParameter.schemaVersion] as? String, analyticsSchemaVersion)
    }

    private func loadInfoPlist() throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("hyuabot/Info.plist")
        let data = try Data(contentsOf: url)
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    private func isReportable(_ id: String) -> Bool {
        guard !id.isEmpty, id.count <= 40, id.first?.isLetter == true else { return false }
        return id.allSatisfy { $0.isLowercase || $0.isNumber || $0 == "_" }
    }
}
