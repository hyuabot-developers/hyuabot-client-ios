//
//  ShuttleRealtimeVC.swift
//  hyuabot
//

import Api
import CoreLocation
import RxSwift
import RxRelay
import SnapKit
import UIKit

private struct ShuttleStopPoint {
    let name: String
    let latitude: Double
    let longitude: Double
}

private struct ShuttleBusRouteOption {
    let bus: ShuttleRealtimePageQuery.Data.AlternativeBus?
    let routeName: String
    let color: UIColor
}

/// What the arrival handler last drew: the stops from the poll, the halt flag and the minute it was drawn in.
struct ShuttleArrivalRenderKey: Equatable {
    let stops: [ShuttleRealtimePageQuery.Data.Shuttle.Stop]
    let isHalted: Bool
    let minute: Int
}

// swiftlint:disable:next type_body_length
class ShuttleRealtimeVC: UIViewController {
    private static let presenceStopIds = [
        "dormitory_o",
        "shuttlecock_o",
        "station",
        "terminal",
        "jungang_stn",
        "shuttlecock_i"
    ]

    private let initialStopID: String?
    private let initialDestinationID: String?
    private var appDelegate: AppDelegate? {
        UIApplication.shared.delegate as? AppDelegate
    }

    private let disposeBag = DisposeBag()
    private lazy var locationManager = CLLocationManager().then {
        $0.delegate = self
    }

    private let stopLocation = [
        CLLocation(latitude: 37.29339607529377, longitude: 126.83630604103446),
        CLLocation(latitude: 37.29875417910844, longitude: 126.83784054072336),
        CLLocation(latitude: 37.309700971618255, longitude: 126.85207173389148),
        CLLocation(latitude: 37.319338173415936, longitude: 126.8455263115596),
        CLLocation(latitude: 37.31487247528457, longitude: 126.83963540399434),
        CLLocation(latitude: 37.29869328231496, longitude: 126.8377767466817)
    ]
    private let stopTitleKeys: [String.LocalizationValue] = [
        "shuttle.stop.dormitory.out",
        "shuttle.stop.shuttlecock.out",
        "shuttle.stop.station",
        "shuttle.stop.terminal",
        "shuttle.stop.jungang.station",
        "shuttle.stop.shuttlecock.in"
    ]
    private lazy var stopTitles = stopTitleKeys.map { String(localized: $0) }
    /// Weather in the empty leading slot of the navigation bar, so it takes no height from the list.
    private let weatherToken = ShuttleWeatherTokenView()
    private let settingsButton = HYUHeaderButton(
        style: .capsule,
        symbolName: "slider.horizontal.3",
        title: String(localized: "tabbar.setting")
    )
    private lazy var listHeader = ShuttleRealtimeListHeaderView(stopTitles: stopTitles)
    private let containerView = UIView()
    private let headerHost = UIView()
    private var selectedIndex = 0
    private var installedTab: ShuttleRealtimeTabVC?
    private var appliedBottomInset: CGFloat = -1
    private static let tabBarClearance: CGFloat = 64
    private var tabVCs: [ShuttleRealtimeTabVC] {
        [dormitoryOutTabVC, shuttlecockOutTabVC, stationTabVC, terminalTabVC, jungangStationTabVC, shuttlecockInTabVC]
    }

    private var noticeView: NoticeCarouselView {
        listHeader.noticeBar.carousel
    }

    private lazy var dormitoryOutTabVC = ShuttleRealtimeTabVC(
        stopID: .dormiotryOut,
        refreshMethod: { [weak self] in self?.requestManualRefresh() },
        showEntireTimetable: { [weak self] stop, section in self?.moveToEntireTimetable(stop, section) },
        showViaVCByOrder: { [weak self] item in self?.openShuttleViaVCByOrder(item) },
        showViaVCByDestination: { [weak self] item in self?.openShuttleViaVCByDestination(item) },
        showStopVC: { [weak self] stop in self?.openShuttleStopVC(stop) },
        showBusAlternativeStop: { [weak self] stop, alternative in self?.openBusAlternativeStopVC(stop, alternative) },
        showAlarmVC: { [weak self] stop, context in self?.openShuttleAlarmVC(stop, context) }
    )
    private lazy var shuttlecockOutTabVC = ShuttleRealtimeTabVC(
        stopID: .shuttlecockOut,
        refreshMethod: { [weak self] in self?.requestManualRefresh() },
        showEntireTimetable: { [weak self] stop, section in self?.moveToEntireTimetable(stop, section) },
        showViaVCByOrder: { [weak self] item in self?.openShuttleViaVCByOrder(item) },
        showViaVCByDestination: { [weak self] item in self?.openShuttleViaVCByDestination(item) },
        showStopVC: { [weak self] stop in self?.openShuttleStopVC(stop) },
        showBusAlternativeStop: { [weak self] stop, alternative in self?.openBusAlternativeStopVC(stop, alternative) },
        showAlarmVC: { [weak self] stop, context in self?.openShuttleAlarmVC(stop, context) }
    )
    private lazy var stationTabVC = ShuttleRealtimeTabVC(
        stopID: .station,
        refreshMethod: { [weak self] in self?.requestManualRefresh() },
        showEntireTimetable: { [weak self] stop, section in self?.moveToEntireTimetable(stop, section) },
        showViaVCByOrder: { [weak self] item in self?.openShuttleViaVCByOrder(item) },
        showViaVCByDestination: { [weak self] item in self?.openShuttleViaVCByDestination(item) },
        showStopVC: { [weak self] stop in self?.openShuttleStopVC(stop) },
        showBusAlternativeStop: { [weak self] stop, alternative in self?.openBusAlternativeStopVC(stop, alternative) },
        showAlarmVC: { [weak self] stop, context in self?.openShuttleAlarmVC(stop, context) }
    )
    private lazy var terminalTabVC = ShuttleRealtimeTabVC(
        stopID: .terminal,
        refreshMethod: { [weak self] in self?.requestManualRefresh() },
        showEntireTimetable: { [weak self] stop, section in self?.moveToEntireTimetable(stop, section) },
        showViaVCByOrder: { [weak self] item in self?.openShuttleViaVCByOrder(item) },
        showViaVCByDestination: { [weak self] item in self?.openShuttleViaVCByDestination(item) },
        showStopVC: { [weak self] stop in self?.openShuttleStopVC(stop) },
        showBusAlternativeStop: { [weak self] stop, alternative in self?.openBusAlternativeStopVC(stop, alternative) },
        showAlarmVC: { [weak self] stop, context in self?.openShuttleAlarmVC(stop, context) }
    )
    private lazy var jungangStationTabVC = ShuttleRealtimeTabVC(
        stopID: .jungangStation,
        refreshMethod: { [weak self] in self?.requestManualRefresh() },
        showEntireTimetable: { [weak self] stop, section in self?.moveToEntireTimetable(stop, section) },
        showViaVCByOrder: { [weak self] item in self?.openShuttleViaVCByOrder(item) },
        showViaVCByDestination: { [weak self] item in self?.openShuttleViaVCByDestination(item) },
        showStopVC: { [weak self] stop in self?.openShuttleStopVC(stop) },
        showBusAlternativeStop: { [weak self] stop, alternative in self?.openBusAlternativeStopVC(stop, alternative) },
        showAlarmVC: { [weak self] stop, context in self?.openShuttleAlarmVC(stop, context) }
    )
    private lazy var shuttlecockInTabVC = ShuttleRealtimeTabVC(
        stopID: .shuttlecockIn,
        refreshMethod: { [weak self] in self?.requestManualRefresh() },
        showEntireTimetable: { [weak self] stop, section in self?.moveToEntireTimetable(stop, section) },
        showViaVCByOrder: { [weak self] item in self?.openShuttleViaVCByOrder(item) },
        showViaVCByDestination: { [weak self] item in self?.openShuttleViaVCByDestination(item) },
        showStopVC: { [weak self] stop in self?.openShuttleStopVC(stop) },
        showBusAlternativeStop: { [weak self] stop, alternative in self?.openBusAlternativeStopVC(stop, alternative) },
        showAlarmVC: { [weak self] stop, context in self?.openShuttleAlarmVC(stop, context) }
    )
    private lazy var favoritesTabVC = ShuttleRealtimeTabVC(
        stopID: .dormiotryOut,
        refreshMethod: { [weak self] in self?.requestManualRefresh() },
        showEntireTimetable: { [weak self] stop, section in self?.moveToEntireTimetable(stop, section) },
        showViaVCByOrder: { [weak self] item in self?.openShuttleViaVCByOrder(item) },
        showViaVCByDestination: { [weak self] item in self?.openShuttleViaVCByDestination(item) },
        showStopVC: { [weak self] stop in self?.openShuttleStopVC(stop) },
        showBusAlternativeStop: { [weak self] stop, alternative in self?.openBusAlternativeStopVC(stop, alternative) },
        showAlarmVC: { [weak self] stop, context in self?.openShuttleAlarmVC(stop, context) },
        isFavorites: true
    )
    private var allTabVCs: [ShuttleRealtimeTabVC] {
        tabVCs + [favoritesTabVC]
    }

    /// Whether the favourites tab is on screen. `selectedIndex` / `selectedPresenceIndex` keep the last stop.
    private var isShowingFavorites = false
    /// Per process, like Android: the first shuttle screen opens on favourites when there are any,
    /// later ones reopen whichever of favourites or a stop was last chosen.
    private static var lastFavoritesMode: Bool?
    private var isShowingCoachMarks = false
    private var stopBeforeCoachMarks: Int?
    private var coachMarkRetryWorkItem: DispatchWorkItem?
    private var pendingGPSTabIndex: Int?
    private var lastAppliedPayloadSelection: ShuttlePayloadSelection?
    private var lastArrivalRenderKey: ShuttleArrivalRenderKey?
    private var lastAppliedNoticeLanguage: String?
    private var lastAppliedSubwayLanguage: String?
    private var pendingInitialStopLocation: CLLocation?
    private var initialStopRules: [ShuttleInitialStopRuleCandidate]?
    private var hasCompletedInitialLocationSelection = false
    private var hasManualStopSelection = false
    private var hasLoadedInitialShuttlePageData = false
    private var hasLoadedInitialBusAlternativeData = false
    /// The 10 s poll also drives the minute countdowns, so it keeps going after failures.
    private lazy var refreshScheduler = AutoRefreshScheduler(interval: 10) { [weak self] completion in
        guard let self else { return completion() }
        fetchShuttleRealtimeData(completion: completion)
    }
    private let refreshButton = RefreshFAB(tone: SettingsStyle.Android.brandTone)
    private var presenceSubscription: Disposable?
    private var latestPresenceViewerCounts: [String: Int]?
    private var selectedPresenceIndex = 0
    private var latestDataRequest = 0
    private var lastAppliedDataRequest = 0
    private var nextDayTimetableLoader: ShuttleNextDayTimetableLoader!
    init(
        initialStopID: String? = nil,
        initialDestinationID: String? = nil
    ) {
        self.initialStopID = initialStopID
        self.initialDestinationID = initialDestinationID
        hasManualStopSelection = initialStopID != nil
        selectedPresenceIndex = Self.presenceStopIds.firstIndex(of: initialStopID ?? "") ?? 0
        super.init(nibName: nil, bundle: nil)
        nextDayTimetableLoader = ShuttleNextDayTimetableLoader(
            current: { ShuttleRealtimeData.shared.nextDayTimetable.value },
            publish: { ShuttleRealtimeData.shared.nextDayTimetable.accept($0) },
            fetch: { date, completion in
                Task { @MainActor in
                    var departures: ShuttleNextDayTimetableLoader.Departures = [:]
                    for stopKey in ShuttleRealtimeVC.presenceStopIds {
                        let response = try? await Network.shared.client.fetch(query: ShuttleStopDialogQuery(date: date, stopID: stopKey))
                        guard let data = response?.data else {
                            completion(nil)
                            return
                        }
                        let groups = data.shuttle.stops.first?.timetable.destination ?? []
                        departures[stopKey] = Dictionary(groups.map { ($0.destination, $0.entries.map(\.time)) }, uniquingKeysWith: +)
                    }
                    completion(departures)
                }
            }
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let initialStopID {
            scrollToStop(initialStopID)
        }
        if let initialDestinationID {
            selectedStopTabVC.scrollToDestination(initialDestinationID)
        }
        logScreenView(.shuttleRealtime)
        scheduleCoachMarksIfNeeded()
        // `viewWillAppear`'s presence report is skipped because `view.window` is
        // still nil at that point, so trigger the first heartbeat here once the
        // view is attached to a window and the count can render immediately.
        reportPresence()
    }

    func retryCoachMarksIfNeeded() {
        scheduleCoachMarksIfNeeded()
    }

    private func scheduleCoachMarksIfNeeded(attempt: Int = 0) {
        guard hasLoadedInitialCoachMarkData else { return }
        // The tour points at a stop's sections; it waits until the user leaves favourites.
        guard !isShowingFavorites else { return }
        guard CoachMarkManager.shared.shouldShowPage("shuttle.realtime") else { return }
        coachMarkRetryWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            guard !isShowingFavorites, coachMarkOverlayIsAbsent else { return }
            if !showCoachMarksIfNeeded(), attempt < 8 {
                scheduleCoachMarksIfNeeded(attempt: attempt + 1)
            }
        }
        coachMarkRetryWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + (attempt == 0 ? 0.1 : 0.25), execute: workItem)
    }

    private var hasLoadedInitialCoachMarkData: Bool {
        hasLoadedInitialShuttlePageData && hasLoadedInitialBusAlternativeData
    }

    @MainActor
    private func markInitialShuttlePageDataLoaded() {
        hasLoadedInitialShuttlePageData = true
        ShuttleRealtimeData.shared.isLoading.accept(false)
        scheduleCoachMarksIfNeeded()
    }

    @MainActor
    private func markInitialBusAlternativeDataLoaded() {
        hasLoadedInitialBusAlternativeData = true
        scheduleCoachMarksIfNeeded()
    }

    private var coachMarkOverlayIsAbsent: Bool {
        guard let window = view.window else { return true }
        return !window.subviews.contains(where: { $0 is CoachMarkView })
    }

    @discardableResult
    private func showCoachMarksIfNeeded() -> Bool { // swiftlint:disable:this function_body_length
        guard !isShowingFavorites else { return false }
        guard CoachMarkManager.shared.shouldShowPage("shuttle.realtime") else { return false }
        guard view.window != nil else { return false }
        view.layoutIfNeeded()

        isShowingCoachMarks = true
        dormitoryOutTabVC.forceShowBusAlternative = true
        dormitoryOutTabVC.reloadSection0()
        // The tour runs on 기숙사; a stop the user picked (e.g. the chip that left favourites) comes back afterwards.
        stopBeforeCoachMarks = hasManualStopSelection ? selectedPresenceIndex : nil
        selectStop(at: 0)

        var items: [CoachMarkItem] = [
            CoachMarkItem(
                id: "shuttle.tabs",
                targetView: listHeader.segmentView,
                title: String(localized: "coach.shuttle.tabs.title"),
                message: String(localized: "coach.shuttle.tabs.message")
            ),
            CoachMarkItem(
                id: "shuttle.quickSettings",
                targetView: settingsButton,
                title: String(localized: "shuttle.quick_settings.button"),
                message: String(localized: "coach.shuttle.quick_settings.message")
            ),
            CoachMarkItem(
                id: "shuttle.sectionHelp",
                targetViewProvider: { [weak self] in self?.dormitoryOutTabVC.firstSectionHeaderHelpView },
                title: String(localized: "coach.shuttle.help.title"),
                message: String(localized: "coach.shuttle.help.message")
            ),
            CoachMarkItem(
                id: "shuttle.row",
                targetViewProvider: { [weak self] in
                    self?.dormitoryOutTabVC.firstRowView ?? self?.dormitoryOutTabVC.visibleTableView
                },
                title: String(localized: "coach.shuttle.row.title"),
                message: String(localized: "coach.shuttle.row.message")
            ),
            CoachMarkItem(
                id: "shuttle.busAlternative",
                targetViewProvider: { [weak self] in
                    guard let self else { return nil }
                    dormitoryOutTabVC.reloadSection0()
                    dormitoryOutTabVC.scrollToTop()
                    return dormitoryOutTabVC.busAlternativeView
                },
                title: String(localized: "coach.shuttle.busAlternative.title"),
                message: String(localized: "coach.shuttle.busAlternative.message")
            )
        ]

        if !listHeader.noticeBar.isHidden {
            items.append(CoachMarkItem(
                id: "shuttle.notice",
                targetView: listHeader.noticeBar,
                title: String(localized: "coach.shuttle.notice.title"),
                message: String(localized: "coach.shuttle.notice.message")
            ))
        }

        let didPresent = presentCoachMarks(
            pageId: "shuttle.realtime",
            items: items,
            shouldMarkAsShown: false,
            onSkip: { [weak self] in self?.finishCoachMarks() },
            onComplete: { [weak self] in self?.showFooterCoachMarksWhenReady() }
        )
        if !didPresent {
            isShowingCoachMarks = false
            dormitoryOutTabVC.forceShowBusAlternative = false
            dormitoryOutTabVC.reloadSection0()
        }
        return didPresent
    }

    private func showFooterCoachMarksWhenReady() {
        dormitoryOutTabVC.forceShowBusAlternative = false
        dormitoryOutTabVC.reloadSection0()
        let scroll: () -> Void = { [weak self] in
            guard let self else { return }
            dormitoryOutTabVC.scrollToFooter()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.presentFooterCoachMarks()
            }
        }
        let isLoaded = ShuttleRealtimeData.shared.arrival.value.isEmpty == false
        if isLoaded {
            scroll()
        } else {
            ShuttleRealtimeData.shared.arrival
                .filter { !$0.isEmpty }
                .take(1)
                .observe(on: MainScheduler.instance)
                .subscribe(onNext: { _ in
                    DispatchQueue.main.async { scroll() }
                })
                .disposed(by: disposeBag)
        }
    }

    private func presentFooterCoachMarks() {
        var items: [CoachMarkItem] = []
        if let transferView = dormitoryOutTabVC.transferInfoView {
            items.append(CoachMarkItem(
                id: "shuttle.transfer",
                targetView: transferView,
                title: String(localized: "coach.shuttle.transfer.title"),
                message: String(localized: "coach.shuttle.transfer.message")
            ))
        }
        items.append(contentsOf: [
            CoachMarkItem(
                id: "shuttle.footer.timetable",
                targetViewProvider: { [weak self] in self?.dormitoryOutTabVC.lastSectionFooterTimetableButton },
                title: String(localized: "coach.shuttle.footer.timetable.title"),
                message: String(localized: "coach.shuttle.footer.timetable.message")
            )
        ])
        var validItems = items.filter { item in
            guard let targetView = item.targetView else { return false }
            return targetView.window != nil && !targetView.isHidden
        }
        // Appended after the filter: its provider scrolls, which must not run while the footer steps are checked.
        let stopInfoButton = listHeader.stopInfoButton
        if stopInfoButton.window != nil, !stopInfoButton.isHidden {
            validItems.append(CoachMarkItem(
                id: "shuttle.footer.stopModal",
                // The footer steps leave the list scrolled down, so bring the header button back on screen first.
                targetViewProvider: { [weak self] in
                    self?.dormitoryOutTabVC.scrollToTop()
                    return stopInfoButton
                },
                title: String(localized: "coach.shuttle.footer.title"),
                message: String(localized: "coach.shuttle.footer.message")
            ))
        }
        guard !validItems.isEmpty,
              let window = view.window,
              !window.subviews.contains(where: { $0 is CoachMarkView })
        else {
            return
        }
        let overlay = CoachMarkView()
        overlay.frame = window.bounds
        window.addSubview(overlay)
        overlay.onComplete = { [weak self] in self?.finishCoachMarks() }
        overlay.present(items: validItems)
    }

    private func finishCoachMarks() {
        CoachMarkManager.shared.markPageShown("shuttle.realtime")
        dormitoryOutTabVC.forceShowBusAlternative = false
        dormitoryOutTabVC.reloadSection0()
        isShowingCoachMarks = false
        if let index = stopBeforeCoachMarks, hasManualStopSelection, index != selectedPresenceIndex {
            selectStop(at: index)
        }
        stopBeforeCoachMarks = nil
        if let pendingIndex = pendingGPSTabIndex, !hasManualStopSelection {
            pendingGPSTabIndex = nil
            selectStop(at: pendingIndex)
            showToastMessage(
                image: UIImage(systemName: "checkmark.circle.fill"),
                message: String(
                    format: String(localized: "toast.success.shuttle.realtime.location.%@"),
                    stopTitles[pendingIndex]
                )
            )
        }
        checkUserDeviceLocationServiceAuthorization()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateBottomInset()
        installedTab?.layoutHeader()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Cell text sets its line height when built; a text size change redraws the lists at once.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self], action: #selector(textSizeChanged))
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        navigationItem.title = String(localized: "tabbar.shuttle")
        setupUI()
        observeSubjects()
        checkBirthdayDialog()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startPolling()
        startPresenceUpdates()
        noticeView.resumeAutoScroll()
        navigationController?.setNavigationBarHidden(false, animated: animated)
        SettingsNavigationStyle.screenWillAppear(self)
        // Detect if the app is in the background
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(self, selector: #selector(coachMarksDidReset), name: .coachMarkReset, object: nil)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        NotificationCenter.default.removeObserver(self, name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: .coachMarkReset, object: nil)
        stopPolling()
        stopPresenceUpdates()
        noticeView.stopAutoScroll()
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    @objc
    private func textSizeChanged() {
        lastArrivalRenderKey = nil
        allTabVCs.forEach { $0.setNeedsReload() }
    }

    @objc
    func appDidEnterBackground() {
        stopPolling()
        stopPresenceUpdates()
    }

    @objc
    func appWillEnterForeground() {
        startPolling()
        startPresenceUpdates()
    }

    private func startPresenceUpdates() {
        stopPresenceUpdates()
        guard showsPresenceStatus else { return }
        #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            let previewCount = arguments.firstIndex(of: "-shuttlePresencePreview").flatMap { index in
                arguments.indices.contains(index + 1) ? Int(arguments[index + 1]) : nil
            }
            if let count = previewCount {
                updatePresenceStatus(viewerCount: count)
                return
            }
        #endif
        reportPresence()
        presenceSubscription = Observable<Int>.interval(.seconds(30), scheduler: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in self?.reportPresence() })
    }

    private func stopPresenceUpdates() {
        presenceSubscription?.dispose()
        presenceSubscription = nil
        updatePresenceStatus(viewerCount: nil)
    }

    private func reportPresence() {
        guard showsPresenceStatus,
              !isShowingFavorites,
              view.window != nil,
              Self.presenceStopIds.indices.contains(selectedPresenceIndex)
        else { return }
        let requestedIndex = selectedPresenceIndex
        let stopId = Self.presenceStopIds[requestedIndex]
        Task { [weak self] in
            async let count = ShuttlePresenceService.shared.heartbeat(stopId: stopId)
            async let counts = ShuttlePresenceService.shared.viewerCounts()
            let (viewerCount, viewerCounts) = await (count, counts)
            await MainActor.run {
                guard let self, self.selectedPresenceIndex == requestedIndex else { return }
                self.updatePresenceStatus(viewerCount: viewerCount, viewerCounts: viewerCounts)
            }
        }
    }

    private func updatePresenceStatus(viewerCount: Int?, viewerCounts: [String: Int]? = nil) {
        if let viewerCounts {
            latestPresenceViewerCounts = viewerCounts
        }
        guard showsPresenceStatus, !isShowingFavorites, stopTitles.indices.contains(selectedPresenceIndex), let viewerCount else {
            listHeader.setPresence(text: nil, accessibilityLabel: nil, dotColor: nil)
            return
        }
        let visualStyle = ShuttlePresenceVisualStyle(
            viewerCount: viewerCount,
            availableSeats: estimatedAvailableSeats(
                for: Self.presenceStopIds[selectedPresenceIndex],
                viewerCounts: viewerCounts ?? latestPresenceViewerCounts
            )
        )
        let accessibilityLabel = String(
            format: String(localized: "shuttle.presence.viewer.count"),
            locale: Locale.current,
            viewerCount
        )
        let dotColor: UIColor = switch visualStyle {
        case .low: SettingsStyle.Color.levelGood
        case .medium: SettingsStyle.Color.levelMid
        case .high: SettingsStyle.Color.levelFull
        }
        listHeader.setPresence(
            text: String(format: String(localized: "shuttle.presence.pill.%lld"), locale: Locale.current, viewerCount),
            accessibilityLabel: accessibilityLabel,
            dotColor: dotColor
        )
    }

    private func estimatedAvailableSeats(for stopID: String, viewerCounts: [String: Int]?) -> Int? {
        guard let viewerCounts,
              let routeStops = nextRouteStopIDs(for: stopID),
              let stopIndex = routeStops.firstIndex(of: stopID)
        else { return nil }
        let onboard = routeStops.prefix(stopIndex).reduce(into: 0) { onboard, previousStopID in
            if previousStopID == "station" {
                onboard = 0
            }
            onboard += viewerCounts[previousStopID, default: 0]
        }
        return max(45 - onboard, 0)
    }

    private func nextRouteStopIDs(for stopID: String) -> [String]? {
        guard let stop = ShuttleRealtimeData.shared.arrival.value.first(where: { $0.name == stopID }) else { return nil }
        return ShuttleDisplayLogic.upcoming(stop.timetable.order, now: ShuttleDisplayLogic.now, time: \.time).first?.stops.map(\.stop)
    }

    @objc
    private func coachMarksDidReset() {
        guard view.window != nil else { return }
        isShowingCoachMarks = false
        scheduleCoachMarksIfNeeded()
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.background
        view.addSubview(containerView)
        containerView.snp.makeConstraints { $0.edges.equalToSuperview() }
        setupRefreshButton()
        headerHost.addSubview(listHeader)
        listHeader.snp.makeConstraints { $0.edges.equalToSuperview() }
        for tab in allTabVCs {
            // Load every stop up front so each keeps receiving data while it is off screen.
            _ = tab.view
            tab.onActiveTableChanged = { [weak self, weak tab] in
                guard let self, tab === installedTab else { return }
                resetScrollToTop()
            }
            tab.onHeroChanged = { [weak self, weak tab] in
                guard let self, tab === installedTab else { return }
                updateHero()
            }
        }
        listHeader.setLocationSource(isManual: initialStopID != nil)
        installBarItems()
        listHeader.onSelectStop = { [weak self] index in
            self?.handleUserStopSelection(index)
        }
        listHeader.onReturnToNearestTap = { [weak self] in self?.returnToNearestStop() }
        listHeader.onStopInfoTap = { [weak self] in
            guard let self, tabVCs.indices.contains(selectedIndex) else { return }
            openShuttleStopVC(tabVCs[selectedIndex].stopID)
        }
        showTab(at: 0)
        listHeader.onSelectFavorites = { [weak self] in self?.showFavorites() }
        listHeader.setFavoritesAvailable(!ShuttleFavoriteStore.shared.favorites.isEmpty)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(favoritesDidChange),
            name: ShuttleFavoriteStore.didChange,
            object: nil
        )
        if initialStopID == nil, Self.lastFavoritesMode ?? true, !ShuttleFavoriteStore.shared.favorites.isEmpty {
            showFavorites()
        } else {
            Self.lastFavoritesMode = false
        }
        noticeView.onNoticeTapped = { [weak self] url in
            guard let url = URL(string: url) else { return }
            let vc = NoticeWebVC(url: url)
            if let sheet = vc.sheetPresentationController {
                sheet.detents = [.large()]
                sheet.prefersGrabberVisible = true
            }
            self?.presentOrShowDuoDetail(vc)
        }
        updatePresenceStatus(viewerCount: nil)
        let showRemainingTime = UserDefaults.standard.bool(forKey: "showRemainingTime")
        ShuttleRealtimeData.shared.showRemainingTime.accept(showRemainingTime)
        let showArrivalByTime = UserDefaults.standard.bool(forKey: "showArrivalByTime")
        ShuttleRealtimeData.shared.showArrivalByTime.accept(showArrivalByTime)
    }

    /// Android ShuttleHero: re-read from the visible stop's rows whenever they, the stop or the display settings change.
    func updateHero() {
        guard let tab = installedTab else { return }
        listHeader.setHero(tab.heroState(), showsDepartureTime: !ShuttleRealtimeData.shared.showRemainingTime.value)
        tab.layoutHeader()
    }

    // swiftlint:disable:next function_body_length
    private func observeSubjects() {
        ShuttleRealtimeData.shared.showRemainingTime.skip(1).subscribe(onNext: { [weak self] _ in
            self?.updateHero()
        }).disposed(by: disposeBag)
        ShuttleRealtimeData.shared.arrival.subscribe(onNext: { [weak self] data in
            guard let self else { return }
            let now = ShuttleDisplayLogic.now
            let shared = ShuttleRealtimeData.shared
            // On a halt day (holiday.type == "halt") no stop has service even if runs are returned.
            let isHalted = shared.isHalted.value
            // Pull to refresh used to end with the reload every arrival triggered; end it here even when the
            // screen is left as it is.
            allTabVCs.forEach { $0.endRefreshing() }
            // The 10 s poll is also the countdown clock. Remaining minutes and the "already left" filter only
            // change when the minute does, so the same stops in the same minute leave the screen as it is.
            let renderKey = ShuttleArrivalRenderKey(stops: data, isHalted: isHalted, minute: ShuttleDisplayLogic.renderMinute(now))
            guard renderKey != lastArrivalRenderKey else { return }
            lastArrivalRenderKey = renderKey
            typealias Entry = ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry
            typealias Order = ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order
            // Publish every stop from the shared response and omit destination departures that have already passed.
            func publish(
                _ stopName: String,
                order: BehaviorRelay<[Order]>,
                destinations: [(String, BehaviorRelay<[Entry]>)]
            ) {
                func boardable(_ stops: [String]) -> Bool {
                    ShuttleDisplayLogic.isBoardable(stopID: stopName, routeStops: stops)
                }
                let stop = isHalted ? nil : data.first(where: { $0.name == stopName })
                // The query fetches the whole service day; hide departures that already left, comparing
                // with the 04:00 rule so runs after midnight stay after 23:59.
                let orders = stop?.timetable.order.filter { boardable($0.stops.map(\.stop)) } ?? []
                order.accept(ShuttleDisplayLogic.upcoming(orders, now: now, includesCurrentMinute: true, time: \.time))
                for (destination, subject) in destinations {
                    let entries = stop?.timetable.destination.first(where: { $0.destination == destination })?.entries
                        .filter { boardable($0.stops.map(\.stop)) } ?? []
                    subject.accept(ShuttleDisplayLogic.upcoming(entries, now: now, time: \.time))
                }
            }
            publish("dormitory_o", order: shared.shuttleDormitoryData, destinations: [
                ("STATION", shared.shuttleDormitoryToStationData),
                ("TERMINAL", shared.shuttleDormitoryToTerminalData),
                ("JUNGANG", shared.shuttleDormitoryToJungangStationData),
            ])
            publish("shuttlecock_o", order: shared.shuttleShuttlecockData, destinations: [
                ("STATION", shared.shuttleShuttlecockToStationData),
                ("TERMINAL", shared.shuttleShuttlecockToTerminalData),
                ("JUNGANG", shared.shuttleShuttlecockToJungangStationData),
            ])
            publish("station", order: shared.shuttleStationData, destinations: [
                ("CAMPUS", shared.shuttleStationToCampusData),
                ("TERMINAL", shared.shuttleStationToTerminalData),
                ("JUNGANG", shared.shuttleStationToJungangStationData),
            ])
            publish("terminal", order: shared.shuttleTerminalData, destinations: [
                ("CAMPUS", shared.shuttleTerminalToCampusData),
            ])
            publish("jungang_stn", order: shared.shuttleJungangStationData, destinations: [
                ("CAMPUS", shared.shuttleJungangStationToCampusData),
            ])
            publish("shuttlecock_i", order: shared.shuttleShuttlecockInData, destinations: [
                ("CAMPUS", shared.shuttleShuttlecockInToDormitoryData),
            ])
            // Only the tab on screen reloads now; the others reload when they are shown.
            allTabVCs.forEach { $0.setNeedsReload() }
        }).disposed(by: disposeBag)
        ShuttleRealtimeData.shared.notices.subscribe(onNext: { [weak self] notices in
            guard let self else { return }
            // Weather no longer rides in the notices, so most launches have none: no loading placeholder that
            // would show and then collapse. The bar appears only once a shuttle notice arrives.
            if notices.isEmpty {
                self.listHeader.setNoticeHidden(true)
                self.noticeView.stopAutoScroll()
            } else {
                self.listHeader.setNoticeHidden(false)
                self.noticeView.setupUI(with: notices.map { Notice(title: $0.title, url: $0.url) })
            }
            self.installedTab?.layoutHeader()
        }).disposed(by: disposeBag)
        ShuttleRealtimeData.shared.weather
            .distinctUntilChanged()
            .subscribe(onNext: { [weak self] weather in
                guard let self else { return }
                self.weatherToken.configure(weather)
                // Hide the bar item, not just its view, so an empty token leaves no gap in the bar.
                self.navigationItem.leftBarButtonItem?.isHidden = weather == nil
            }).disposed(by: disposeBag)
    }

    /// Quick settings on the right; the weather token takes the otherwise empty left slot.
    private func installBarItems() {
        settingsButton.accessibilityLabel = String(localized: "shuttle.quick_settings.title")
        settingsButton.accessibilityIdentifier = "shuttle.quick_settings"
        settingsButton.addAction(UIAction { [weak self] _ in self?.openQuickSettings() }, for: .touchUpInside)
        let settingsItem = UIBarButtonItem(customView: settingsButton)
        if #available(iOS 26.0, *) { settingsItem.hidesSharedBackground = true }
        navigationItem.rightBarButtonItem = settingsItem
        let weatherItem = UIBarButtonItem(customView: weatherToken)
        if #available(iOS 26.0, *) { weatherItem.hidesSharedBackground = true }
        weatherItem.isHidden = true
        navigationItem.leftBarButtonItem = weatherItem
    }

    /// Fetches now, then every 10 s counted from the end of the previous fetch.
    private func startPolling() {
        refreshScheduler.start()
    }

    private func stopPolling() {
        refreshScheduler.stop()
    }

    private func setupRefreshButton() {
        // On the screen rather than inside a stop's page, so it stays put while the stop tabs swap.
        view.addSubview(refreshButton)
        refreshButton.snp.makeConstraints {
            $0.trailing.equalTo(view.safeAreaLayoutGuide).inset(RefreshFAB.margin)
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(RefreshFAB.margin)
        }
        refreshButton.onTap = { [weak self] in
            AnalyticsManager.logSelect(.shuttleRefresh)
            self?.requestManualRefresh()
        }
        refreshScheduler.onStateChange = { [weak self] in self?.refreshButton.apply($0) }
    }

    /// Pull to refresh (the tab logs it) and the refresh button. An ignored or failed request still ends the
    /// pull indicator, which otherwise only ends when new arrivals are published.
    private func requestManualRefresh() {
        refreshScheduler.requestRefresh { [weak self] in
            self?.allTabVCs.forEach { $0.endRefreshing() }
        }
    }

    private func currentPayloadSelection() -> ShuttlePayloadSelection {
        ShuttlePayloadSelection(
            byDestination: !UserDefaults.standard.bool(forKey: "showArrivalByTime"),
            showBus: ShuttleTransferDisplaySettings.showsBusTransfer,
            showSubway: ShuttleTransferDisplaySettings.showsSubwayTransfer,
            subwayDestination: ShuttleTransferDisplaySettings.subwayDestination,
            alternatives: ShuttleTransferDisplaySettings.alternativeDisplayMode
        )
    }

    // swiftlint:disable:next function_body_length
    private func fetchShuttleRealtimeData(completion: (@MainActor () -> Void)? = nil) {
        // `completion` runs once on the main actor when this request ends: applied, failed, or dropped as stale.
        fetchNextDayTimetableIfNeeded()
        latestDataRequest += 1
        let request = latestDataRequest
        let selection = currentPayloadSelection()
        let now = Date.now
        let dataDelegate = ShuttleRealtimeData.shared
        // Coming back to the screen after expiry must not show old weather while this request is in flight.
        dataDelegate.clearExpiredWeather(now: now)
        let currentLanguage = LanguageManager.shared.apiLanguageTag
        let noticeLanguage = currentLanguage.starts(with: "ko") ? "KOREAN" : "ENGLISH"
        dataDelegate.prepareForSubwayLanguage(currentLanguage)
        let selectionChanged = lastAppliedPayloadSelection != selection
        let noticeLanguageChanged = lastAppliedNoticeLanguage != noticeLanguage
        let subwayLanguageChanged = lastAppliedSubwayLanguage != currentLanguage
        if selectionChanged || noticeLanguageChanged || subwayLanguageChanged {
            dataDelegate.isLoading.accept(true)
        }
        Task {
            let response = try? await Network.shared.client.fetch(
                query: ShuttleRealtimePageQuery(
                    language: noticeLanguage,
                    subwayLanguage: currentLanguage,
                    after: nil,
                    date: .some(ShuttleDisplayLogic.timetableQueryDateString(ShuttleDisplayLogic.serviceDate(now: now))),
                    shuttleStops: Self.presenceStopIds.map {
                        ShuttleStopInput(name: $0, limit: ShuttleLimitInput(order: 1000, destination: 1000))
                    },
                    subwayKeys: selection.subwayPairs.filter { $0.0 != "S26" }.map {
                        SubwayStationInput(stationID: $0.0, direction: [$0.1], weekdays: [currentWeekdayString()], limit: 12)
                    },
                    subwayTimetableKeys: selection.subwayPairs.filter { $0.0 == "S26" }.map {
                        SubwayStationInput(stationID: $0.0, direction: [$0.1], weekdays: [currentWeekdayString()])
                    },
                    transferBusInput: selection.needsBus ? [BusRouteStopInput(
                        route: 216_000_075, stop: 216_000_759, limit: 12, dates: .some(busLogReferenceDates())
                    )] : [],
                    alternativeInput: selection.alternativePairs.map { BusRouteStopInput(route: $0.0, stop: $0.1, limit: 3) }
                ),
                cachePolicy: .networkOnly,
                requestConfiguration: Network.pollingConfiguration
            )
            await MainActor.run {
                defer { completion?() }
                // A failed or dropped poll must not keep showing weather past its expiry.
                dataDelegate.clearExpiredWeather(now: .now)
                // Timer ticks create newer requests with the same selection, so a slow response is still applied
                // unless the selection changed or a newer response has already been rendered.
                guard request > lastAppliedDataRequest, selection == currentPayloadSelection() else { return }
                initialStopRules =
                    response?.data?.shuttle.initialStopRules.map { rule in
                        ShuttleInitialStopRuleCandidate(
                            sequence: rule.seq,
                            stopName: rule.stopName,
                            priority: rule.priority,
                            polygon: rule.polygon.map {
                                ShuttleGeoCoordinate(latitude: $0.latitude, longitude: $0.longitude)
                            }
                        )
                    } ?? []
                if let pendingInitialStopLocation {
                    self.pendingInitialStopLocation = nil
                    applyInitialStop(for: pendingInitialStopLocation)
                }
                guard selection == currentPayloadSelection() else { return }
                if let data = response?.data {
                    lastAppliedDataRequest = request
                    lastAppliedPayloadSelection = selection
                    lastAppliedNoticeLanguage = noticeLanguage
                    lastAppliedSubwayLanguage = currentLanguage
                    dataDelegate.publishTransferData(data)
                    dataDelegate.notices.accept(data.notices.flatMap(\.notices))
                    dataDelegate.weather.accept(data.homeWeather.flatMap { weather in
                        ShuttleWeatherLogic.make(
                            expiresAt: weather.expiresAt,
                            currentTemperature: weather.currentTemperature,
                            currentPrecipitationType: weather.currentPrecipitationType,
                            primaryCondition: weather.primaryCondition,
                            precipitationStartAt: weather.precipitationStartAt,
                            precipitationType: weather.precipitationType,
                            now: now
                        )
                    })
                    dataDelegate.isHalted.accept(ShuttleDisplayLogic.isHalted(holidayType: data.shuttle.holiday?.type))
                    dataDelegate.arrival.accept(data.shuttle.stops)
                    dataDelegate.busAlternatives.accept(Self.buildBusAlternatives(data.alternativeBus))
                }
                markInitialShuttlePageDataLoaded()
                markInitialBusAlternativeDataLoaded()
            }
        }
    }

    private func fetchNextDayTimetableIfNeeded(now: Foundation.Date = .now) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        let nextDate = ShuttleDisplayLogic.nextServiceDate(after: now, calendar: calendar)
        nextDayTimetableLoader.load(
            date: ShuttleDisplayLogic.serviceDateString(nextDate, calendar: calendar),
            isWeekend: calendar.isDateInWeekend(nextDate)
        )
    }

    // swiftlint:disable:next function_body_length
    private static func buildBusAlternatives(
        _ busList: [ShuttleRealtimePageQuery.Data.AlternativeBus]
    ) -> [String: [ShuttleBusAlternativeDisplayData]] {
        func item(routeSeq: Int, stopSeq: Int) -> ShuttleRealtimePageQuery.Data.AlternativeBus? {
            busList.first { $0.route.seq == routeSeq && $0.stop.seq == stopSeq }
        }

        func display(
            _ bus: ShuttleRealtimePageQuery.Data.AlternativeBus?,
            routeName: String,
            color: UIColor
        ) -> ShuttleBusAlternativeDisplayData? {
            guard let bus else { return nil }
            let now = Date.now
            let candidate = bus.arrival.compactMap { arrival -> (minutes: Int, isRealtime: Bool)? in
                if let minutes = arrival.minutes {
                    return (minutes, arrival.isRealtime)
                }
                guard let departure = arrival.time?.toLocalTimeOrNil(on: now),
                      let arrivalDate = ShuttleDisplayLogic.logArrivalDate(
                          startDeparture: departure,
                          minutesFromStart: bus.minutes,
                          now: now
                      ) else { return nil }
                return (ShuttleDisplayLogic.minutesUntil(arrivalDate, now: now), arrival.isRealtime)
            }.min { $0.minutes < $1.minutes }
            guard let candidate else { return nil }
            return ShuttleBusAlternativeDisplayData(
                routeName: routeName,
                minutes: candidate.minutes,
                color: color,
                busStopName: bus.stop.name,
                busStopLatitude: bus.stop.latitude,
                busStopLongitude: bus.stop.longitude,
                isRealtime: candidate.isRealtime
            )
        }

        func bestRoute(_ options: [ShuttleBusRouteOption]) -> ShuttleBusAlternativeDisplayData? {
            options.compactMap { option in
                display(option.bus, routeName: option.routeName, color: option.color)
            }.min { lhs, rhs in
                (lhs.minutes ?? Int.max) < (rhs.minutes ?? Int.max)
            }
        }

        let green = UIColor(named: "busGreen") ?? .systemGreen
        let blue = UIColor(named: "busBlue") ?? .systemBlue

        let route10ToSangnoksu = String(localized: "shuttle.bus.alternative.route")
        let route10FromSangnoksu = String(localized: "shuttle.bus.alternative.route.campus")
        let route41Campus = String(localized: "shuttle.bus.alternative.route.4-1.campus")
        let route62Terminal = String(localized: "shuttle.bus.alternative.route.62.terminal")
        let route62Dormitory = String(localized: "shuttle.bus.alternative.route.62.dormitory")
        let route62Jungang = String(localized: "shuttle.bus.alternative.route.62.jungang")
        let route80A = String(localized: "shuttle.bus.alternative.route.80a")
        let routeN80A = String(localized: "shuttle.bus.alternative.route.n80a")
        let route80AJungang = String(localized: "shuttle.bus.alternative.route.80a.jungang")
        let routeN80AJungang = String(localized: "shuttle.bus.alternative.route.n80a.jungang")
        let route80B = String(localized: "shuttle.bus.alternative.route.80b")
        let routeN80B = String(localized: "shuttle.bus.alternative.route.n80b")

        let dormitory10 = display(item(routeSeq: 216_000_068, stopSeq: 216_000_383), routeName: route10ToSangnoksu, color: green)
        let shuttlecock10 = display(item(routeSeq: 216_000_068, stopSeq: 216_000_379), routeName: route10ToSangnoksu, color: green)
        let station10 = display(item(routeSeq: 216_000_068, stopSeq: 216_000_138), routeName: route10FromSangnoksu, color: green)
        let station41 = display(item(routeSeq: 216_000_049, stopSeq: 216_000_722), routeName: route41Campus, color: green)
        let dormitory80 = bestRoute([
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_081, stopSeq: 216_000_028), routeName: route80A, color: blue),
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_101, stopSeq: 216_000_028), routeName: routeN80A, color: blue)
        ])
        let dormitory80Jungang = bestRoute([
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_081, stopSeq: 216_000_028), routeName: route80AJungang, color: blue),
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_101, stopSeq: 216_000_028), routeName: routeN80AJungang, color: blue)
        ])
        let shuttlecock62 = display(item(routeSeq: 216_000_016, stopSeq: 216_000_152), routeName: route62Terminal, color: green)
        let shuttlecock62Jungang = display(item(routeSeq: 216_000_016, stopSeq: 216_000_152), routeName: route62Jungang, color: green)
        let terminal80 = bestRoute([
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_082, stopSeq: 216_000_077), routeName: route80B, color: blue),
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_102, stopSeq: 216_000_077), routeName: routeN80B, color: blue)
        ])
        let terminal62 = display(item(routeSeq: 216_000_016, stopSeq: 216_000_074), routeName: route62Dormitory, color: green)
        let jungang80 = bestRoute([
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_082, stopSeq: 217_000_140), routeName: route80B, color: blue),
            ShuttleBusRouteOption(bus: item(routeSeq: 216_000_102, stopSeq: 217_000_140), routeName: routeN80B, color: blue)
        ])
        let jungang62 = display(item(routeSeq: 216_000_016, stopSeq: 217_000_264), routeName: route62Dormitory, color: green)

        return [
            "dormitory_station": [dormitory10].compactMap { $0 },
            "dormitory_terminal": [dormitory80].compactMap { $0 },
            "dormitory_jungang": [dormitory80Jungang].compactMap { $0 },
            "shuttlecock_station": [shuttlecock10].compactMap { $0 },
            "shuttlecock_terminal": [shuttlecock62].compactMap { $0 },
            "shuttlecock_jungang": [shuttlecock62Jungang].compactMap { $0 },
            "station_dormitory": [station41, station10].compactMap { $0 },
            "terminal_dormitory": [terminal80, terminal62].compactMap { $0 },
            "jungang_dormitory": [jungang80, jungang62].compactMap { $0 }
        ]
    }

    private func moveToEntireTimetable(_ stop: ShuttleStopEnum, _ section: Int) {
        guard let nc = navigationController as? ShuttleNC else { return }
        nc.moveToTimetableVC(stop: stop, section: section)
    }

    private func openShuttleViaVCByOrder(_ item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order) {
        let vc = ShuttleViaVC(item: item)
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom(resolver: { context in
                min(vc.sheetHeight, context.maximumDetentValue)
            })]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    private func openShuttleViaVCByDestination(_ item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry) {
        let vc = ShuttleViaVC(item: item)
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom(resolver: { context in
                min(vc.sheetHeight, context.maximumDetentValue)
            })]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    private func openShuttleAlarmVC(_ stop: ShuttleStopEnum, _ context: ShuttleAlarmContext) {
        let vc = ShuttleAlarmVC(context: context)
        vc.shareJourney = { [weak self, weak vc] text in
            self?.presentJourneyShare(text, dismissing: vc)
        }
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom(resolver: { resolverContext in
                min(vc.sheetHeight, resolverContext.maximumDetentValue)
            })]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    private func presentJourneyShare(_ text: String, dismissing vc: UIViewController?) {
        let activityVC = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        activityVC.modalPresentationStyle = .pageSheet
        activityVC.popoverPresentationController?.sourceView = view
        activityVC.popoverPresentationController?.sourceRect = CGRect(
            x: view.bounds.midX,
            y: view.bounds.maxY,
            width: 1,
            height: 1
        )

        let presentShare: () -> Void = { [weak self] in
            guard let self else { return }
            present(activityVC, animated: true)
        }

        guard let vc, vc.presentingViewController != nil else {
            presentShare()
            return
        }

        vc.dismiss(animated: false) {
            DispatchQueue.main.async {
                presentShare()
            }
        }
    }

    private func openShuttleStopVC(_ stop: ShuttleStopEnum) {
        let vc = ShuttleStopInfoVC(stop: stop)
        vc.onOpenTimetable = { [weak self, weak vc] section in
            guard let self else { return }
            // Android: "시간표 ›" closes the sheet and opens that direction's full timetable.
            guard let vc else { return }
            vc.dismissOrClearDuoDetail { [weak self] in self?.moveToEntireTimetable(stop, section) }
        }
        HYUSheet.configure(vc, detents: [.custom(resolver: { context in
            min(vc.sheetHeight, context.maximumDetentValue)
        })])
        presentOrShowDuoDetail(vc)
    }

    private func openBusAlternativeStopVC(_ stop: ShuttleStopEnum, _ alternative: ShuttleBusAlternativeDisplayData) {
        guard let shuttleStop = shuttleStopPoint(stop) else { return }
        let vc = BusAlternativeStopVC(
            shuttleStopName: shuttleStop.name,
            shuttleStopLatitude: shuttleStop.latitude,
            shuttleStopLongitude: shuttleStop.longitude,
            busStopName: alternative.busStopName,
            busStopLatitude: alternative.busStopLatitude,
            busStopLongitude: alternative.busStopLongitude
        )
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom(resolver: { context in
                min(vc.sheetHeight, context.maximumDetentValue)
            })]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    private func shuttleStopPoint(_ stop: ShuttleStopEnum) -> ShuttleStopPoint? {
        let name = String(localized: String.LocalizationValue(shuttleStopLocalizationKey(stop)))
        let stops = ShuttleRealtimeData.shared.arrival.value
        if let shuttleStop = stops.first(where: { $0.name == shuttleStopAPIName(stop) }) {
            return ShuttleStopPoint(name: name, latitude: shuttleStop.latitude, longitude: shuttleStop.longitude)
        }

        guard let fallbackIndex = shuttleStopFallbackIndex(stop), stopLocation.indices.contains(fallbackIndex) else {
            return nil
        }
        let fallback = stopLocation[fallbackIndex]
        return ShuttleStopPoint(name: name, latitude: fallback.coordinate.latitude, longitude: fallback.coordinate.longitude)
    }

    private func shuttleStopAPIName(_ stop: ShuttleStopEnum) -> String {
        switch stop {
        case .dormiotryOut:
            "dormitory_o"
        case .shuttlecockOut:
            "shuttlecock_o"
        case .station:
            "station"
        case .terminal:
            "terminal"
        case .jungangStation:
            "jungang_stn"
        case .shuttlecockIn:
            "shuttlecock_i"
        }
    }

    private func shuttleStopLocalizationKey(_ stop: ShuttleStopEnum) -> String {
        switch stop {
        case .dormiotryOut:
            "shuttle.stop.dormitory.out"
        case .shuttlecockOut:
            "shuttle.stop.shuttlecock.out"
        case .station:
            "shuttle.stop.station"
        case .terminal:
            "shuttle.stop.terminal"
        case .jungangStation:
            "shuttle.stop.jungang.station"
        case .shuttlecockIn:
            "shuttle.stop.shuttlecock.in"
        }
    }

    private func shuttleStopFallbackIndex(_ stop: ShuttleStopEnum) -> Int? {
        switch stop {
        case .dormiotryOut:
            0
        case .shuttlecockOut:
            1
        case .station:
            2
        case .terminal:
            3
        case .jungangStation:
            4
        case .shuttlecockIn:
            5
        }
    }

    private func checkUserDeviceLocationServiceAuthorization() {
        guard !hasCompletedInitialLocationSelection, !hasManualStopSelection else { return }
        let isAuthorized = locationManager.authorizationStatus == .authorizedWhenInUse ||
            locationManager.authorizationStatus == .authorizedAlways
        if isAuthorized {
            locationManager.startUpdatingLocation()
        } else if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
            showToastMessage(
                image: UIImage(systemName: "exclamationmark.triangle.fill"),
                message: String(localized: "toast.error.shuttle.realtime.location")
            )
        } else if locationManager.authorizationStatus == .notDetermined {
            locationManager.desiredAccuracy = kCLLocationAccuracyBest
            locationManager.requestWhenInUseAuthorization()
        }
    }

    private func checkBirthdayDialog() {
        // Open Birthday Dialog on Dec 12
        // Compare Gregorian components in Seoul; a formatter would follow the device calendar.
        let today = BusDisplayLogic.serviceCalendar.dateComponents([.month, .day], from: .now)
        if today.month == 12, today.day == 12 {
            guard let nc = navigationController as? ShuttleNC else { return }
            nc.openBirthdayDialog()
        }
    }

    @objc
    private func openHelpVC() {
        AnalyticsManager.logSelect(.shuttleOpenHelp)
        let vc = ShuttleHelpVC()
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    @objc
    private func openQuickSettings() {
        let showRemainingTime = UserDefaults.standard.bool(forKey: "showRemainingTime")
        let showArrivalByTime = UserDefaults.standard.bool(forKey: "showArrivalByTime")
        let vc = ShuttleQuickSettingsVC(
            showArrivalByTime: showArrivalByTime,
            showDepartureTime: !showRemainingTime,
            showPresenceStatus: showsPresenceStatus,
            showBusTransfer: ShuttleTransferDisplaySettings.showsBusTransfer,
            showSubwayTransfer: ShuttleTransferDisplaySettings.showsSubwayTransfer,
            subwayDestination: ShuttleTransferDisplaySettings.subwayDestination,
            alternativeDisplayMode: ShuttleTransferDisplaySettings.alternativeDisplayMode
        )
        vc.openHelp = { [weak self] in self?.openHelpVC() }
        vc.openInquiry = { [weak self] in
            self?.openInquiry()
        }
        vc.updateShowDepartureTime = { [weak self] isOn in
            self?.applyShowDepartureTime(isOn)
        }
        vc.updateShowArrivalByTime = { [weak self] isOn in
            self?.applyShowArrivalByTime(isOn)
        }
        vc.updateShowPresenceStatus = { [weak self] isOn in
            self?.applyShowPresenceStatus(isOn)
        }
        vc.updateShowBusTransfer = { [weak self] isOn in
            ShuttleTransferDisplaySettings.showsBusTransfer = isOn
            self?.reloadTransferDisplaySettings()
        }
        vc.updateShowSubwayTransfer = { [weak self] isOn in
            ShuttleTransferDisplaySettings.showsSubwayTransfer = isOn
            self?.reloadTransferDisplaySettings()
        }
        vc.updateSubwayDestination = { [weak self] destination in
            ShuttleTransferDisplaySettings.subwayDestination = destination
            self?.reloadTransferDisplaySettings()
        }
        vc.updateAlternativeDisplayMode = { [weak self] mode in
            ShuttleTransferDisplaySettings.alternativeDisplayMode = mode
            self?.reloadTransferDisplaySettings()
        }
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom { context in
                min(vc.preferredSheetHeight, context.maximumDetentValue)
            }]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    @objc
    private func openInquiry() {
        navigationController?.pushOrShowDuoDetail(
            InquiryChatVC(entryScreen: "shuttle", entryScreenName: "셔틀")
        )
    }

    private func reloadTransferDisplaySettings() {
        fetchShuttleRealtimeData()
        [
            dormitoryOutTabVC,
            shuttlecockOutTabVC,
            stationTabVC,
            terminalTabVC,
            jungangStationTabVC,
            shuttlecockInTabVC,
            favoritesTabVC
        ].forEach { $0.reloadTransferDisplaySettings() }
    }

    private func applyShowDepartureTime(_ isOn: Bool) {
        AnalyticsManager.logSelect(.shuttleDepartureSwitch, type: .toggle)
        ShuttleRealtimeData.shared.showRemainingTime.accept(!isOn)
        UserDefaults.standard.set(!isOn, forKey: "showRemainingTime")
    }

    private func applyShowArrivalByTime(_ isOn: Bool) {
        AnalyticsManager.logSelect(.shuttleArrivalByTimeSwitch, type: .toggle)
        ShuttleRealtimeData.shared.showArrivalByTime.accept(isOn)
        UserDefaults.standard.set(isOn, forKey: "showArrivalByTime")
        fetchShuttleRealtimeData()
    }

    private var showsPresenceStatus: Bool {
        ShuttlePresenceSettings.showsStatus
    }

    private func applyShowPresenceStatus(_ isOn: Bool) {
        ShuttlePresenceSettings.showsStatus = isOn
        if isOn {
            startPresenceUpdates()
        } else {
            stopPresenceUpdates()
        }
    }
}

private func currentWeekdayString() -> String {
    var calendar = Calendar.current
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? calendar.timeZone
    let weekday = calendar.component(.weekday, from: Foundation.Date.now)
    return weekday == 1 || weekday == 7 ? "weekends" : "weekdays"
}

private func busLogReferenceDates() -> [Api.Date] {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .iso8601)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
    formatter.dateFormat = "yyyy-MM-dd"
    return [
        Foundation.Date.now.addingTimeInterval(-60 * 60 * 24 * 7),
        Foundation.Date.now.addingTimeInterval(-60 * 60 * 24 * 2),
        Foundation.Date.now.addingTimeInterval(-60 * 60 * 24)
    ].map(formatter.string)
}

extension ShuttleRealtimeVC {
    private var selectedStopTabVC: ShuttleRealtimeTabVC {
        switch selectedPresenceIndex {
        case 1: shuttlecockOutTabVC
        case 2: stationTabVC
        case 3: terminalTabVC
        case 4: jungangStationTabVC
        case 5: shuttlecockInTabVC
        default: dormitoryOutTabVC
        }
    }

    func scrollToStop(_ stopID: String) {
        let index: Int
        switch stopID {
        case "dormitory_o": index = 0
        case "shuttlecock_o": index = 1
        case "station": index = 2
        case "terminal": index = 3
        case "jungang_stn": index = 4
        case "shuttlecock_i": index = 5
        default: return
        }
        leaveFavorites()
        hasManualStopSelection = true
        hasCompletedInitialLocationSelection = true
        pendingGPSTabIndex = nil
        pendingInitialStopLocation = nil
        locationManager.stopUpdatingLocation()
        listHeader.setLocationSource(isManual: true)
        selectStop(at: index)
    }

    /// Drops a manual stop choice and runs the nearest-stop lookup again.
    private func returnToNearestStop() {
        if isShowingFavorites {
            leaveFavorites()
            selectStop(at: selectedPresenceIndex)
        }
        hasManualStopSelection = false
        hasCompletedInitialLocationSelection = false
        pendingInitialStopLocation = nil
        // Reuse a fresh (<60s) last fix right away; startUpdatingLocation alone may not emit again for an unchanged position.
        if initialStopRules != nil, let lastFix = locationManager.location, -lastFix.timestamp.timeIntervalSinceNow < 60 {
            applyInitialStop(for: lastFix)
            if hasCompletedInitialLocationSelection { return }
        }
        checkUserDeviceLocationServiceAuthorization()
    }

    private func selectStop(at index: Int) {
        guard stopTitles.indices.contains(index) else { return }
        selectedPresenceIndex = index
        listHeader.setSelectedStop(index)
        showTab(at: index)
        updatePresenceStatus(viewerCount: nil)
        reportPresence()
    }

    private func applyInitialStop(for location: CLLocation) {
        guard !hasCompletedInitialLocationSelection,
              !hasManualStopSelection,
              let initialStopRules
        else { return }
        let configuredStopID = ShuttleInitialStopResolver.resolve(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            rules: initialStopRules
        )
        let configuredIndex = configuredStopID.flatMap(Self.presenceStopIds.firstIndex)
        let nearestIndex = stopLocation.indices.dropLast().min {
            location.distance(from: stopLocation[$0]) < location.distance(from: stopLocation[$1])
        }
        guard let position = configuredIndex ?? nearestIndex else { return }

        hasCompletedInitialLocationSelection = true
        listHeader.setLocationSource(isManual: false)
        if isShowingFavorites {
            // Keep the favourites on screen; the nearest stop is what returns when favourites are left.
            selectedPresenceIndex = position
            locationManager.stopUpdatingLocation()
            return
        }
        if isShowingCoachMarks {
            pendingGPSTabIndex = position
            locationManager.stopUpdatingLocation()
            return
        }
        showToastMessage(
            image: UIImage(systemName: "checkmark.circle.fill"),
            message: String(
                format: String(localized: "toast.success.shuttle.realtime.location.%@"),
                stopTitles[position]
            )
        )
        selectStop(at: position)
        locationManager.stopUpdatingLocation()
    }
}

extension ShuttleRealtimeVC: @preconcurrency CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !hasCompletedInitialLocationSelection,
              !hasManualStopSelection,
              let currentLocation = locations.last
        else {
            locationManager.stopUpdatingLocation()
            return
        }
        guard initialStopRules != nil else {
            pendingInitialStopLocation = currentLocation
            locationManager.stopUpdatingLocation()
            return
        }
        applyInitialStop(for: currentLocation)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        hasCompletedInitialLocationSelection = true
        pendingInitialStopLocation = nil
        locationManager.stopUpdatingLocation()
        showToastMessage(
            image: UIImage(systemName: "exclamationmark.triangle.fill"),
            message: String(localized: "toast.error.shuttle.realtime.location")
        )
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        checkUserDeviceLocationServiceAuthorization()
    }

    #if DEBUG
        func presentDebugQuickSettings() {
            openQuickSettings()
        }

        func presentDebugStopSheet(_ stop: ShuttleStopEnum) {
            openShuttleStopVC(stop)
        }
    #endif
}

extension ShuttleRealtimeVC {
    func updateBottomInset() {
        // The floating tab bar overlaps the bottom of the list. The table adds the safe area itself, so only the rest goes here.
        let safeBottom = view.safeAreaInsets.bottom
        // At least enough for the last rows to scroll clear of the refresh button.
        // The last card already carries its own gap below it, so that part is not added twice (same end as bus and subway).
        let fabClearance = RefreshFAB.contentClearance - ShuttleRealtimeFooterView.cardGap
        let extra = max(max(safeBottom, 34) - safeBottom + Self.tabBarClearance, fabClearance)
        guard abs(extra - appliedBottomInset) > 0.5 else { return }
        appliedBottomInset = extra
        allTabVCs.forEach { $0.setBottomInset(extra) }
    }

    func showTab(at index: Int) {
        guard tabVCs.indices.contains(index) else { return }
        selectedIndex = index
        install(tabVCs[index])
    }

    private func install(_ next: ShuttleRealtimeTabVC) {
        guard next !== installedTab else { return }
        do {
            if let old = installedTab {
                old.detachHeader()
                old.willMove(toParent: nil)
                old.view.removeFromSuperview()
                old.removeFromParent()
            }
            addChild(next)
            containerView.addSubview(next.view)
            next.view.snp.makeConstraints { $0.edges.equalToSuperview() }
            next.didMove(toParent: self)
            installedTab = next
            // Catch up before anything lays the table out against the data that moved on while it was hidden.
            next.reloadIfNeeded()
            next.setBottomInset(max(appliedBottomInset, 0))
            next.attachHeader(headerHost)
            listHeader.setHero(next.heroState(), showsDepartureTime: !ShuttleRealtimeData.shared.showRemainingTime.value)
            containerView.layoutIfNeeded()
            next.layoutHeader()
            resetScrollToTop()
        }
    }

    /// Re-points the large title at the visible table and returns it to the top so the bar re-expands.
    func resetScrollToTop() {
        updateContentScrollView()
        installedTab?.scrollToTop()
        // The bar only re-expands once it sees the table move, so repeat after the pending layout pass.
        DispatchQueue.main.async { [weak self] in
            guard let self, installedTab?.isPinnedToTop == true else { return }
            installedTab?.scrollToTop()
            navigationController?.navigationBar.sizeToFit()
        }
    }

    /// Lets the large title follow the table that is actually on screen.
    func updateContentScrollView() {
        guard let table = installedTab?.visibleTableView else { return }
        if contentScrollView(for: .top) !== table {
            setContentScrollView(nil, for: .top)
            setContentScrollView(table, for: .top)
        }
    }
}

extension ShuttleRealtimeVC {
    private func handleUserStopSelection(_ index: Int) {
        guard stopTitles.indices.contains(index) else { return }
        leaveFavorites()
        listHeader.setSelectedStop(index)
        showTab(at: index)
        hasManualStopSelection = true
        hasCompletedInitialLocationSelection = true
        pendingGPSTabIndex = nil
        locationManager.stopUpdatingLocation()
        selectedPresenceIndex = index
        updatePresenceStatus(viewerCount: nil)
        reportPresence()
        listHeader.setLocationSource(isManual: true)
    }

    private func showFavorites() {
        guard !isShowingFavorites, !ShuttleFavoriteStore.shared.favorites.isEmpty else { return }
        isShowingFavorites = true
        // A pending tour would select a stop under favourites; it is rescheduled on leaving.
        coachMarkRetryWorkItem?.cancel()
        coachMarkRetryWorkItem = nil
        Self.lastFavoritesMode = true
        listHeader.setFavoritesMode(true)
        install(favoritesTabVC)
        updatePresenceStatus(viewerCount: nil)
    }

    /// Callers select a stop right after this.
    private func leaveFavorites() {
        Self.lastFavoritesMode = false
        guard isShowingFavorites else { return }
        isShowingFavorites = false
        listHeader.setFavoritesMode(false)
        scheduleCoachMarksIfNeeded()
    }

    @objc
    private func favoritesDidChange() {
        let isEmpty = ShuttleFavoriteStore.shared.favorites.isEmpty
        listHeader.setFavoritesAvailable(!isEmpty)
        installedTab?.layoutHeader()
        // Removing the last favourite returns to the stop (the nearest one, if a fix arrived meanwhile).
        guard isEmpty, isShowingFavorites else { return }
        leaveFavorites()
        selectStop(at: selectedPresenceIndex)
    }
} // swiftlint:disable:this file_length
