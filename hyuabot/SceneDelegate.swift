//
//  SceneDelegate.swift
//  hyuabot
//
//  Created by 이정인 on 1/3/25.
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }
        let window = UIWindow(windowScene: windowScene)
        let arguments = ProcessInfo.processInfo.arguments
        let theme: Int = if arguments.contains("-UITestDarkMode") {
            2
        } else if arguments.contains("-UITestLightMode") {
            1
        } else {
            UserDefaults.standard.integer(forKey: "themeID")
        }
        if theme == 0 {
            window.overrideUserInterfaceStyle = .unspecified
        } else if theme == 1 {
            window.overrideUserInterfaceStyle = .light
        } else {
            window.overrideUserInterfaceStyle = .dark
        }
        CoachMarkManager.shared.initialize()
        let vc = RootVC()
        window.rootViewController = DuoLayout.simulatedSize.map { DuoSimulationContainerVC(root: vc, size: $0) } ?? vc
        window.makeKeyAndVisible()
        self.window = window
        handleUITestInitialRouteIfNeeded()
        if !arguments.contains("-UITestsDisableReviewPrompt") {
            ReviewRequestManager.shared.trackLaunch()
        }
        showLanguageSuggestionIfNeeded()
        checkRequiredUpdate()

        let webURL = connectionOptions.userActivities.first(where: { $0.activityType == NSUserActivityTypeBrowsingWeb })?.webpageURL
        if let urlContext = connectionOptions.urlContexts.first {
            handleIncomingURL(urlContext.url)
        } else if let webURL {
            handleIncomingURL(webURL)
        } else if let shortcutItem = connectionOptions.shortcutItem {
            handleShortcut(shortcutItem)
        }
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(handleShortcut(shortcutItem))
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        if let url = URLContexts.first?.url {
            handleIncomingURL(url)
        }
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else { return }
        handleIncomingURL(url)
    }

    private func handleIncomingURL(_ url: URL) {
        #if DEBUG
            if handleDebugDeepLink(url) {
                return
            }
        #endif
        handleDeepLink(url)
    }

    #if DEBUG
        private func handleDebugDeepLink(_ url: URL) -> Bool {
            guard url.scheme == "hyuabot", url.host == "debug",
                  let route = url.pathComponents.dropFirst().first else { return false }

            let params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            if handleDebugPageRoute(route, params: params) {
                return true
            }

            guard let rootVC = window?.rootViewController as? RootVC else { return true }
            return handleDebugOverlayRoute(route, rootVC: rootVC, params: params)
        }

        private func handleDebugPageRoute(_ route: String, params: [URLQueryItem]?) -> Bool {
            let pageRoutes = [
                "home", "shuttle", "bus", "subway", "cafeteria", "reading-room",
                "map", "contact", "calendar", "setting", "campus", "inquiry"
            ]
            guard pageRoutes.contains(route) else { return false }

            var components = URLComponents()
            components.scheme = "hyuabot"
            components.host = route
            components.queryItems = params
            if let pageURL = components.url {
                handleDeepLink(pageURL)
            }
            return true
        }

        private func handleDebugOverlayRoute(
            _ route: String,
            rootVC: RootVC,
            params: [URLQueryItem]?
        ) -> Bool {
            let query = { (name: String) -> String? in
                params?.first(where: { $0.name == name })?.value
            }

            switch route {
            case "shuttle-quick-settings":
                rootVC.selectedViewController = rootVC.shuttleNC
                rootVC.shuttleNC.openShuttle(stopID: query("stop"), destinationID: query("to"))
                (rootVC.shuttleNC.topViewController as? ShuttleRealtimeVC)?.presentDebugQuickSettings()

            case "subway-timetable":
                // hyuabot://debug/subway-timetable?stationID=K449|K251&heading=up|down (Android DEBUG_DEEPLINKS).
                rootVC.selectedViewController = rootVC.subwayNC
                rootVC.subwayNC.popToRootViewController(animated: false)
                rootVC.subwayNC.moveToTimetableVC(
                    line: query("stationID") == "K251" ? .suin : .line4,
                    heading: query("heading") == "down" ? .down : .up
                )

            case "bus-quick-settings":
                rootVC.selectedViewController = rootVC.busNC
                (rootVC.busNC.topViewController as? BusRealtimeVC)?.presentDebugQuickSettings()

            case "shuttle-stop-sheet":
                rootVC.selectedViewController = rootVC.shuttleNC
                rootVC.shuttleNC.openShuttle(stopID: query("stop"), destinationID: query("to"))
                let stop = query("stop") == "station" ? ShuttleStopEnum.station : .dormiotryOut
                (rootVC.shuttleNC.topViewController as? ShuttleRealtimeVC)?.presentDebugStopSheet(stop)

            case "commuter":
                // hyuabot://debug/commuter?fixture=standard|five|from|loading|noLocation|vacation|weekend|off|departed|error
                CommuterDebugFixture.overrideMode = query("fixture").flatMap(CommuterDebugFixture.Mode.init(rawValue:))
                rootVC.openCampus(.commuterBus)

            default:
                return handleDebugSheetRoute(route, rootVC: rootVC, query: query)
            }
            return true
        }

        /// Debug routes that open a bottom sheet or modal page over a tab
        /// (hyuabot://debug/bus-departure-sheet, bus-stop-sheet, bus-approach-sheet, cafeteria-info-sheet, map-building-sheet,
        /// map-rooms-sheet, map-indoor, map-route, web-sheet).
        private func handleDebugSheetRoute(
            _ route: String,
            rootVC: RootVC,
            query: @escaping (String) -> String?
        ) -> Bool {
            let int = { (name: String, fallback: Int32) -> Int32 in
                query(name).flatMap(Int32.init) ?? fallback
            }
            switch route {
            case "bus-departure-sheet":
                rootVC.selectedViewController = rootVC.busNC
                (rootVC.busNC.topViewController as? BusRealtimeVC)?.presentDebugDepartureLog(
                    stopID: int("stopID", 216_000_383),
                    routes: [int("routeID", 216_000_068)]
                )

            case "bus-stop-sheet":
                rootVC.selectedViewController = rootVC.busNC
                (rootVC.busNC.topViewController as? BusRealtimeVC)?.presentDebugBusStop(
                    stopID: int("stopID", 216_000_383),
                    routes: [int("routeID", 216_000_068)]
                )

            case "bus-approach-sheet":
                // ?fixture=data|empty|error|loading shows fake data; without it the live sheet opens.
                rootVC.selectedViewController = rootVC.busNC
                (rootVC.busNC.topViewController as? BusRealtimeVC)?.presentDebugApproach(query: query)

            case "cafeteria-info-sheet":
                rootVC.selectedViewController = rootVC.cafeteriaNC
                (rootVC.cafeteriaNC.topViewController as? CafeteriaVC)?.presentDebugInfo(
                    cafeteriaID: Int(int("cafeteriaID", 1))
                )

            case "map-building-sheet":
                rootVC.openCampus(.map)
                guard let top = rootVC.campusNC.topViewController else { return true }
                let name = query("name") ?? "Debug Building"
                guard let url = URL(string: query("url") ?? "https://hyuabot.app") else { return true }
                let vc = BuildingVC(buildingName: name, url: url)
                top.present(vc, animated: false)

            case "map-rooms-sheet", "map-indoor", "map-route":
                // map-rooms-sheet?room=304 opens on that room's floor with its row marked. The other two read only the
                // bundled indoor data: map-indoor?building=303&room=301, map-route?from=303&fromRoom=301&to=305&toRoom=101.
                MapDebugRoute.present(route, in: rootVC, query: query)

            case "web-sheet":
                let topViewController = rootVC.selectedViewController?.presentedViewController
                    ?? (rootVC.selectedViewController as? UINavigationController)?.topViewController
                guard let top = topViewController else { return true }
                guard let url = URL(string: query("url") ?? "https://hyuabot.app") else { return true }
                let vc = WebViewVC(url: url)
                vc.modalPresentationStyle = .pageSheet
                top.present(vc, animated: false)

            default:
                return true
            }
            return true
        }
    #endif

    private func handleDeepLink(_ url: URL) {
        guard let rootVC = window?.rootViewController as? RootVC,
              let route = routePath(for: url) else { return }
        // A link can pop or replace the screen an open tour points at, even within the same tab.
        rootVC.dismissActiveCoachMarks()
        let params = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems

        switch route {
        case "bus":
            rootVC.busNC.popToRootViewController(animated: false)
            rootVC.selectedViewController = rootVC.busNC

        case "subway":
            rootVC.subwayNC.popToRootViewController(animated: false)
            rootVC.selectedViewController = rootVC.subwayNC

        case "cafeteria":
            rootVC.selectedViewController = rootVC.cafeteriaNC
            let tab = params?.first(where: { $0.name == "tab" })?.value
            let tabIndex: Int? = switch tab {
            case "breakfast": 0
            case "lunch": 1
            case "dinner": 2
            default: nil
            }
            if let index = tabIndex {
                let dateQuery = params?.first(where: { $0.name == "date" })?.value
                let date = dateQuery == "tomorrow" ? HyuabotSearchLogic.tomorrowDate(from: .now) : .now
                rootVC.cafeteriaNC.showMeal(date: date, mealIndex: index)
            } else {
                rootVC.cafeteriaNC.popToRootViewController(animated: false)
            }

        case "home", "shuttle":
            let stop = params?.first(where: { $0.name == "stop" })?.value
            let destination = params?.first(where: { $0.name == "to" })?.value
            rootVC.selectedViewController = rootVC.shuttleNC
            rootVC.shuttleNC.openShuttle(stopID: stop, destinationID: destination)

        case "reading-room":
            rootVC.openCampus(.readingRoom)

        case "map":
            rootVC.openCampus(.map)

        case "contact":
            rootVC.openCampus(.contact)

        case "calendar":
            rootVC.openCampus(.calendar)

        case "inquiry":
            rootVC.openCampus(.inquiry)

        case "setting":
            rootVC.openCampus(.setting)

        case "campus":
            rootVC.campusNC.popToRootViewController(animated: false)
            rootVC.selectedViewController = rootVC.campusNC
            #if DEBUG
                // hyuabot://debug/campus?state=commuter|departed|seoul|loading|failed|commuterOff|liveOff|live
                if let state = params?.first(where: { $0.name == "state" })?.value {
                    (rootVC.campusNC.viewControllers.first as? CampusVC)?.applyDebugState(state)
                }
            #endif

        default:
            break
        }
        rootVC.setNeedsStatusBarAppearanceUpdate()
    }

    private func handleUITestInitialRouteIfNeeded() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-UITestInitialRoute"),
              arguments.indices.contains(index + 1) else { return }
        let route = arguments[index + 1]
        guard let url = URL(string: "hyuabot://\(route)") else { return }
        DispatchQueue.main.async {
            self.handleDeepLink(url)
        }
    }

    @discardableResult
    private func handleShortcut(_ shortcutItem: UIApplicationShortcutItem) -> Bool {
        guard let urlString = shortcutItem.userInfo?["url"] as? String,
              let url = URL(string: urlString) else { return false }
        handleDeepLink(url)
        return true
    }

    private func routePath(for url: URL) -> String? {
        if url.scheme == "hyuabot" {
            return url.host
        }

        guard url.scheme == "https",
              url.host == "hyuabot.app" else { return nil }
        return url.pathComponents.dropFirst().first
    }

    private func showLanguageSuggestionIfNeeded() {
        guard LanguageManager.shared.shouldShowSuggestion else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.presentLanguageSuggestion()
        }
    }

    private func presentLanguageSuggestion() {
        guard let rootVC = window?.rootViewController else { return }
        LanguageManager.shared.markSuggestionShown()
        let title = String(localized: "language.suggestion.title")
        let message = String(localized: "language.suggestion.message")
        let alert = UIAlertController(
            title: title,
            message: message,
            preferredStyle: .alert
        )
        alert.applyGodoTypography(title: title, message: message)
        alert.addAction(UIAlertAction(title: String(localized: "language.open.settings"), style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        })
        alert.addAction(UIAlertAction(title: String(localized: "language.keep.current"), style: .cancel))
        rootVC.present(alert, animated: true)
    }

    func sceneDidDisconnect(_ scene: UIScene) {}
    func sceneWillResignActive(_ scene: UIScene) {}
    func sceneWillEnterForeground(_ scene: UIScene) {}
    func sceneDidEnterBackground(_ scene: UIScene) {}

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Renews the app session in the background when due; requests never wait for it.
        AppSessionManager.shared.refreshIfNeeded()
        if ProcessInfo.processInfo.arguments.contains("-UITestsDisableReviewPrompt") {
            return
        }
        CafeteriaMenuIndexer.scheduleRefresh()
        if let windowScene = scene as? UIWindowScene {
            ReviewRequestManager.shared.requestReviewIfAppropriate(in: windowScene)
        }
    }
}
