//
//  AnalyticsManager.swift
//  hyuabot
//
//  Central Firebase Analytics catalog.
//
//  All event names, screen names, and item identifiers live here so that the
//  set of tracked events is defined in a single place. The string values use
//  GA4-style snake_case and the GA4 reserved events (`screen_view`,
//  `select_content`) so that the Android client can adopt the exact same
//  catalog later for cross-platform unification.
//
//  Unification rule: when adding/changing an entry, keep the rawValue identical
//  to the Android client. The Swift case name may differ, but the rawValue is
//  the contract.
//

import FirebaseAnalytics
import FirebaseCrashlytics
import UIKit

// MARK: - Screens (GA4 `screen_view` -> screen_name)

/// Every user-visible screen. rawValue == GA4 `screen_name` (shared with Android).
enum AnalyticsScreen: String, CaseIterable {
    // Shuttle
    case shuttleRealtime = "shuttle_realtime"
    case shuttleTimetable = "shuttle_timetable"
    case shuttleTimetableFilter = "shuttle_timetable_filter"
    case shuttleStopInfo = "shuttle_stop_info"
    case shuttleVia = "shuttle_via"
    case shuttleHelp = "shuttle_help"
    // Bus
    case busRealtime = "bus_realtime"
    case busTimetable = "bus_timetable"
    case busStopInfo = "bus_stop_info"
    case busApproach = "bus_approach"
    case busDepartureLog = "bus_departure_log"
    case busHelp = "bus_help"
    // Subway
    case subwayRealtime = "subway_realtime"
    case subwayTimetable = "subway_timetable"
    // Cafeteria
    case cafeteria
    case cafeteriaInfo = "cafeteria_info"
    // Map
    case map
    case mapBuilding = "map_building"
    case mapRooms = "map_rooms"
    case mapIndoor = "map_indoor"
    case mapRoute = "map_route"
    // Others
    case campus
    case commuterBus = "commuter_bus"
    case readingRoom = "reading_room"
    case contact
    case calendar
    case setting
    case webView = "web_view"
    case birthday
}

// MARK: - Content types (GA4 `select_content` -> content_type)

/// What kind of element was selected. rawValue == GA4 `content_type` (shared with Android).
enum AnalyticsContentType: String, CaseIterable {
    case button
    case tab
    case listItem = "list_item"
    case toggle
    case menu
    case dateControl = "date_control"
}

enum AnalyticsParameter {
    static let schemaVersion = "analytics_schema_version"
    static let elementID = "element_id"
    static let elementType = "element_type"
    static let destinationID = "destination_id"
    static let kind = "kind"
    static let sourceScreen = "source_screen"
}

/// GA4 event name for a state view (empty, ended, suspended, error, permission denied) being shown.
let analyticsEventEmptyStateShown = "empty_state_shown"
/// A route between two buildings was worked out: a result, not a selection.
let analyticsEventMapRouteFound = "map_route_found"

let analyticsSchemaVersion = "2"

// MARK: - Items (GA4 `select_content` -> item_id)

/// Every tappable element. rawValue == GA4 `item_id` (shared with Android).
enum AnalyticsItem: String, CaseIterable {
    // Tab bar (RootVC)
    case tabShuttle = "tab_shuttle"
    case tabBus = "tab_bus"
    case tabSubway = "tab_subway"
    case tabCafeteria = "tab_cafeteria"
    case tabCampus = "tab_campus"
    case tabMap = "tab_map"
    case tabReadingRoom = "tab_reading_room"
    case tabContact = "tab_contact"
    case tabCalendar = "tab_calendar"
    case tabSetting = "tab_setting"
    case tabChat = "tab_chat"
    case tabDonate = "tab_donate"

    /// Campus
    case campusSelectTool = "campus_select_tool"

    // Shuttle - realtime
    case shuttleArrivalByTimeSwitch = "shuttle_arrival_by_time_switch"
    case shuttleDepartureSwitch = "shuttle_departure_switch"
    case shuttleOpenHelp = "shuttle_open_help"
    case shuttleShowStopModal = "shuttle_show_stop_modal"
    case shuttleShowEntireTimetable = "shuttle_show_entire_timetable"
    case shuttleRouteToggle = "shuttle_route_toggle"
    case shuttleRefresh = "shuttle_refresh"
    case shuttleSelectViaRow = "shuttle_select_via_row"

    // Shuttle - timetable
    case shuttleOpenFilter = "shuttle_open_filter"
    case shuttleFilterConfirm = "shuttle_filter_confirm"
    case shuttleFilterSelectStart = "shuttle_filter_select_start"
    case shuttleFilterSelectEnd = "shuttle_filter_select_end"
    case shuttleFilterSelectPeriod = "shuttle_filter_select_period"

    // Bus
    case busOpenHelp = "bus_open_help"
    case busStopButton = "bus_stop_button"
    case busShowEntireTimetable = "bus_show_entire_timetable"
    case busShowDepartureLog = "bus_show_departure_log"
    case busRefresh = "bus_refresh"

    // Subway
    case subwayShowEntireTimetable = "subway_show_entire_timetable"
    case subwayRefresh = "subway_refresh"

    // Cafeteria
    case cafeteriaPreviousDate = "cafeteria_previous_date"
    case cafeteriaNextDate = "cafeteria_next_date"
    case cafeteriaDateChanged = "cafeteria_date_changed"
    case cafeteriaInfoButton = "cafeteria_info_button"
    case cafeteriaShareButton = "cafeteria_share_button"
    case cafeteriaPhotoOpen = "cafeteria_photo_open"
    case cafeteriaReportOpen = "cafeteria_report_open"
    case cafeteriaReportSoldOut = "cafeteria_report_sold_out"
    case cafeteriaReportChanged = "cafeteria_report_changed"
    case cafeteriaReportWithdraw = "cafeteria_report_withdraw"

    // Reading room
    case readingRoomRefresh = "reading_room_refresh"
    case readingRoomAlarmToggle = "reading_room_alarm_toggle"

    /// Contact
    case contactSelectRow = "contact_select_row"

    // Commuter bus
    case commuterSelectRoute = "commuter_select_route"
    case commuterResetNearest = "commuter_reset_nearest"
    case commuterExpandStops = "commuter_expand_stops"
    case commuterSelectMapApp = "commuter_select_map_app"

    /// Map
    case mapSelectSearchResult = "map_select_search_result"
    case mapOpenIndoor = "map_open_indoor"
    case mapOpenRoute = "map_open_route"
    case mapIndoorRouteFrom = "map_indoor_route_from"
    case mapIndoorRouteTo = "map_indoor_route_to"
    case mapSelectRoom = "map_select_room"

    // Setting
    case settingSelectCampus = "setting_select_campus"
    case settingSelectTheme = "setting_select_theme"
    case settingSelectRow = "setting_select_row"

    // Birthday
    case birthdayDoNotShow = "birthday_do_not_show"
    case birthdayDismiss = "birthday_dismiss"
}

// MARK: - Manager

/// Thin wrapper over FirebaseAnalytics. The only place that calls `Analytics.logEvent`.
enum AnalyticsManager {
    private static let analyticsConsentKey = "analyticsConsent"

    static var isCollectionEnabled: Bool {
        if UserDefaults.standard.object(forKey: analyticsConsentKey) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: analyticsConsentKey)
    }

    static func applyCollectionSettings() {
        Analytics.setAnalyticsCollectionEnabled(isCollectionEnabled)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(isCollectionEnabled)
    }

    static func setCollectionEnabled(_ isEnabled: Bool) {
        UserDefaults.standard.set(isEnabled, forKey: analyticsConsentKey)
        applyCollectionSettings()
    }

    /// Logs a GA4 `screen_view` event.
    static func logScreen(_ screen: AnalyticsScreen, class screenClass: AnyObject) {
        guard isCollectionEnabled else { return }
        Analytics.logEvent(AnalyticsEventScreenView, parameters: [
            AnalyticsParameterScreenName: screen.rawValue,
            AnalyticsParameterScreenClass: String(describing: type(of: screenClass)),
            AnalyticsParameter.schemaVersion: analyticsSchemaVersion
        ])
    }

    /// Logs a GA4 `select_content` event for a tap/selection.
    /// - Parameters:
    ///   - item: the catalog identifier (becomes `item_id`).
    ///   - type: the kind of element (becomes `content_type`).
    ///   - name: optional human/contextual label (becomes `item_name`), e.g. the
    ///           selected stop, contact name, or building name.
    ///   - destinationID: optional low-cardinality destination identifier for
    ///                    funnel analysis. Unlike `name`, this is reportable.
    static func logSelect(
        _ item: AnalyticsItem,
        type: AnalyticsContentType = .button,
        name: String? = nil,
        destinationID: String? = nil
    ) {
        guard isCollectionEnabled else { return }
        let params = selectionParameters(
            item,
            type: type,
            name: name,
            destinationID: destinationID
        )
        Analytics.logEvent(AnalyticsEventSelectContent, parameters: params)
    }

    /// Logs `empty_state_shown` for a state view presentation.
    static func logEmptyStateShown(kind: StateKind, screen: AnalyticsScreen) {
        guard isCollectionEnabled else { return }
        Analytics.logEvent(
            analyticsEventEmptyStateShown,
            parameters: emptyStateParameters(kind: kind, screen: screen)
        )
    }

    /// Logs `map_route_found` for a route that was found. `destinationID` is the building it leads to.
    static func logRouteFound(destinationID: String) {
        guard isCollectionEnabled else { return }
        Analytics.logEvent(analyticsEventMapRouteFound, parameters: routeFoundParameters(destinationID: destinationID))
    }

    static func routeFoundParameters(destinationID: String) -> [String: Any] {
        [
            AnalyticsParameter.destinationID: destinationID,
            AnalyticsParameter.sourceScreen: AnalyticsScreen.mapRoute.rawValue,
            AnalyticsParameter.schemaVersion: analyticsSchemaVersion,
        ]
    }

    static func emptyStateParameters(kind: StateKind, screen: AnalyticsScreen) -> [String: Any] {
        [
            AnalyticsParameter.kind: kind.rawValue,
            AnalyticsParameter.sourceScreen: screen.rawValue,
            AnalyticsParameter.schemaVersion: analyticsSchemaVersion,
        ]
    }

    static func selectionParameters(
        _ item: AnalyticsItem,
        type: AnalyticsContentType,
        name: String?,
        destinationID: String?
    ) -> [String: Any] {
        var params: [String: Any] = [
            AnalyticsParameterContentType: type.rawValue,
            AnalyticsParameterItemID: item.rawValue,
            AnalyticsParameter.schemaVersion: analyticsSchemaVersion,
            AnalyticsParameter.elementID: item.rawValue,
            AnalyticsParameter.elementType: type.rawValue
        ]
        if let name {
            params[AnalyticsParameterItemName] = name
        }
        if let destinationID {
            params[AnalyticsParameter.destinationID] = destinationID
        }
        return params
    }
}

// MARK: - UIViewController convenience

extension UIViewController {
    /// Logs a `screen_view` for this controller. Call from `viewDidAppear`.
    func logScreenView(_ screen: AnalyticsScreen) {
        AnalyticsManager.logScreen(screen, class: self)
    }
}
