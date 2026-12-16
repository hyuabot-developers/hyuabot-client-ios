//
//  BusRealtimeVC.swift
//  hyuabot
//

import Api
import CoreLocation
import RxRelay
import RxSwift
import UIKit

// swiftlint:disable:next type_body_length
class BusRealtimeVC: UIViewController, @preconcurrency CLLocationManagerDelegate {
    private let disposeBag = DisposeBag()
    private let locationManager = CLLocationManager()
    private var lastAppliedRequestGeneration = 0
    private var hasLoadedInitialNotices = false
    private var latestRequestGeneration = 0
    private var lastAppliedBusInput: [BusRouteStopInput]?
    private var lastAppliedNoticeLanguage: String?
    /// False once the backend rejected logLimit/logAfter as unknown input fields; never reset for this controller.
    private var serverSupportsLogWindow = true
    /// Whether the latest finished request failed. The error block shows only while nothing loaded covers the
    /// current cards (BusRealtimeTopState.resolve); otherwise the last arrivals stay on screen.
    private var lastRequestFailed = false
    /// The (route, stop) pairs of the last successful response, to tell whether the current cards have data.
    private var loadedRouteStops: Set<BusRouteStop> = []
    private var lastRequestedBusInput: [BusRouteStopInput]?
    private var lastRequestedNoticeLanguage: String?
    private var selectedTab: BusRealtimeType = .city
    private var alternativeScenario: BusAlternativeScenario?
    private var alternativeOptions: [BusAlternativeOption] = []
    /// When the shown options were fetched; their minutes count from this instant, so they are always drawn against it.
    private var alternativeBase: Foundation.Date = .now
    /// Last fetch attempt, for the 30 s throttle; cleared on failure so the next render retries.
    private var alternativeAttemptAt: Foundation.Date?
    private var alternativeGeneration = 0
    private var layout: BusRealtimeLayout {
        BusRealtimeLayout.layout(
            for: BusRealtimeData.shared.busLocationGroup.value,
            seoulTarget: BusRealtimeData.shared.seoulTargetStop.value
        )
    }
    private let contentView = BusRealtimeContentView()
    private lazy var refreshScheduler = AutoRefreshScheduler(interval: 15) { [weak self] completion in
        guard let self else { return completion() }
        fetchBusRealtimeData(completion: completion)
    }
    private var noticeView: NoticeCarouselView { contentView.noticeBar.carousel }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.busRealtime)
        showCoachMarksIfNeeded()
    }

    private func showCoachMarksIfNeeded() {
        guard CoachMarkManager.shared.shouldShowPage("bus.realtime") else { return }
        let isLoaded = BusRealtimeData.shared.isLoading.value == false
        if isLoaded {
            presentBusRealtimeCoachMarks()
        } else {
            BusRealtimeData.shared.isLoading
                .filter { !$0 }
                .take(1)
                .observe(on: MainScheduler.instance)
                .subscribe(onNext: { [weak self] _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        self?.presentBusRealtimeCoachMarks()
                    }
                })
                .disposed(by: disposeBag)
        }
    }

    private func presentBusRealtimeCoachMarks() {
        var items: [CoachMarkItem] = [
            CoachMarkItem(
                id: "bus.tabs",
                targetView: contentView.segmentView,
                title: String(localized: "coach.bus.tabs.title"),
                message: String(localized: "coach.bus.tabs.message")
            )
        ]
        if !contentView.noticeBar.isHidden {
            items.append(CoachMarkItem(
                id: "bus.notice",
                targetView: contentView.noticeBar,
                title: String(localized: "coach.bus.notice.title"),
                message: String(localized: "coach.bus.notice.message")
            ))
        }
        items.append(CoachMarkItem(
            id: "bus.header.location",
            targetViewProvider: { [weak self] in self?.contentView.firstCard?.stopInfoButton },
            title: String(localized: "coach.bus.header.location.title"),
            message: String(localized: "coach.bus.header.location.message")
        ))
        items.append(CoachMarkItem(
            id: "bus.footer.timetable",
            targetViewProvider: { [weak self] in self?.contentView.firstCard?.timetableButton },
            title: String(localized: "coach.bus.footer.timetable.title"),
            message: String(localized: "coach.bus.footer.timetable.message")
        ))
        items.append(CoachMarkItem(
            id: "bus.footer.log",
            targetViewProvider: { [weak self] in self?.contentView.firstCard?.logButton },
            title: String(localized: "coach.bus.footer.log.title"),
            message: String(localized: "coach.bus.footer.log.message")
        ))
        presentCoachMarks(pageId: "bus.realtime", items: items)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        navigationItem.title = String(localized: "tabbar.bus")
        let settingsItem = UIBarButtonItem(customView: contentView.settingsButton)
        if #available(iOS 26.0, *) { settingsItem.hidesSharedBackground = true }
        navigationItem.rightBarButtonItem = settingsItem
        setupUI()
        setContentScrollView(contentView.scrollView, for: .top)
        observeSubjects()
        BusRealtimeData.shared.isLoading.distinctUntilChanged().observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in self?.render() })
            .disposed(by: disposeBag)
        selectedTab = layout.defaultTab
        render()
        navigationItem.backButtonTitle = String(localized: "tabbar.bus")
        // Pushed screens (e.g. the timetable) show only the back chevron.
        navigationItem.backButtonDisplayMode = .minimal
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startPolling()

        selectNearestBusStop()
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
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        NotificationCenter.default.removeObserver(self, name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: UIApplication.willEnterForegroundNotification, object: nil)
        locationManager.stopUpdatingLocation()
        stopPolling()
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.background
        view.addSubview(contentView)
        contentView.snp.makeConstraints { $0.edges.equalToSuperview() }
        contentView.onSelectTab = { [weak self] in self?.selectedTab = $0; self?.render() }
        contentView.onRefresh = { [weak self] in
            AnalyticsManager.logSelect(.busRefresh)
            self?.refreshScheduler.requestRefresh { [weak self] in self?.contentView.endRefreshing() }
        }
        contentView.refreshButton.onTap = { [weak self] in
            AnalyticsManager.logSelect(.busRefresh)
            self?.refreshScheduler.requestRefresh()
        }
        refreshScheduler.onStateChange = { [weak self] in self?.contentView.refreshButton.apply($0) }
        #if DEBUG
            // UI-test fixtures pin a state; the button would only add a moving part to their screenshots.
            contentView.refreshButton.isHidden = ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-UIDebugBus") }
        #endif
        contentView.onRetry = { [weak self] in
            // A retry right after a failure must not wait out the 2 s gap (same as Android).
            guard let self, refreshScheduler.acceptsManualRequest(ignoringGap: true) else { return }
            lastRequestFailed = false
            BusRealtimeData.shared.isLoading.accept(true)
            render()
            refreshScheduler.requestRefresh(ignoringGap: true)
        }
        contentView.onSettingsTap = { [weak self] in self?.openQuickSettings() }
        contentView.onStopInfoTap = { [weak self] in self?.openBusStopVC($0.stopID, $0.routes) }
        contentView.onLogTap = { [weak self] in self?.openDepartureLogSheet($0.stopID, $0.routes) }
        contentView.onArrivalTap = { [weak self] in self?.openApproachSheet(spec: $0, row: $1) }
        contentView.onTimetableTap = { [weak self] spec in
            self?.moveToEntireTimetable(spec)
        }
        contentView.noticeBar.carousel.onNoticeTapped = { [weak self] url in
            guard let url = URL(string: url) else { return }
            let vc = BusNoticeVC(url: url)
            if let sheet = vc.sheetPresentationController {
                sheet.detents = [.large()]
                sheet.prefersGrabberVisible = true
            }
            self?.presentOrShowDuoDetail(vc)
        }
    }

    private func render() {
        let isLoading = BusRealtimeData.shared.isLoading.value
        let specs = layout.sections(for: selectedTab)
        let showSecondary = BusRealtimeDisplaySettings.showsSecondaryEta
        let contents = specs.map { spec in
            BusSectionContent(
                routeNames: spec.routeNames,
                stopName: spec.stopName,
                rows: isLoading ? [] : Array((BusRealtimeData.shared.busRealtimeSectionItems.value[spec] ?? [])
                    .compactMap { $0.rowModel(showSecondary: showSecondary) }
                    .prefix(BusRealtimeSections.rowLimit(for: selectedTab))),
                isLoading: isLoading,
                direction: BusRealtimeSections.directionName(for: spec)
            )
        }
        let top = BusRealtimeTopState.resolve(
            lastRequestFailed: lastRequestFailed,
            hasData: BusRealtimeTopState.hasData(for: specs, loaded: loadedRouteStops),
            isLoading: isLoading,
            hero: BusDisplayLogic.heroEntries(cards: zip(specs, contents).map { ($0.stopID, $1.rows) })
        )
        contentView.render(tab: selectedTab, specs: specs, contents: contents, top: top)
        refreshAlternatives()
    }

    /// Fetches the alternative-route card for the current GPS group and tab, at most every 30 s.
    private func refreshAlternatives() {
        let scenario = BusAlternativeScenario.resolve(
            group: BusRealtimeData.shared.busLocationGroup.value,
            tab: selectedTab,
            seoulTarget: BusRealtimeData.shared.seoulTargetStop.value
        )
        if scenario != alternativeScenario {
            alternativeScenario = scenario
            alternativeOptions = []
            alternativeAttemptAt = nil
            alternativeGeneration += 1
        }
        contentView.renderAlternatives(scenario: scenario, options: alternativeOptions, now: alternativeBase)
        // UI-test fixtures pin the page; a live fetch would make the card appear or not depending on the network.
        guard let scenario, !ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-UIDebugBus") }) else { return }
        let now = Foundation.Date.now
        if let attemptAt = alternativeAttemptAt, now.timeIntervalSince(attemptAt) < 30 { return }
        alternativeAttemptAt = now
        alternativeGeneration += 1
        let generation = alternativeGeneration
        let language = LanguageManager.shared.apiLanguageTag
        Task {
            let options = await BusAlternativeRouteLoader.fetch(scenario, language: language, now: now)
            guard generation == alternativeGeneration, scenario == alternativeScenario else { return }
            guard let options else {
                // Retry on the next render rather than waiting out the throttle.
                alternativeAttemptAt = nil
                return
            }
            alternativeOptions = options
            alternativeBase = now
            contentView.renderAlternatives(scenario: scenario, options: options, now: now)
        }
    }

    private func selectNearestBusStop() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        let status = locationManager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            locationManager.startUpdatingLocation()
            locationManager.requestLocation()
        } else if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if status == .denied || status == .restricted {
            handleLocationEvent(.authorizationUnavailable)
        }
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            locationManager.startUpdatingLocation()
            locationManager.requestLocation()
        } else if status == .denied || status == .restricted {
            handleLocationEvent(.authorizationUnavailable)
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        handleLocationEvent(.located(BusLocationGroup.resolve(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // locationUnknown is transient (Core Location keeps trying), so keep the last group; other errors use the default layout.
        let isTransient = (error as? CLError)?.code == .locationUnknown
        handleLocationEvent(.locationFailed(isTransient: isTransient))
    }

    private func applyLocationGroup(_ group: BusLocationGroup?) {
        guard group != BusRealtimeData.shared.busLocationGroup.value else { return }
        BusRealtimeData.shared.busLocationGroup.accept(group)
        selectedTab = layout.defaultTab
        render()
        fetchBusRealtimeData()
    }

#if DEBUG
    private var debugGroupOverride: BusLocationGroup?
#endif

    private func handleLocationEvent(_ event: BusLocationGroupEvent) {
#if DEBUG
        if debugGroupOverride != nil { return }
#endif
        applyLocationGroup(event.nextGroup(current: BusRealtimeData.shared.busLocationGroup.value))
    }

    private func observeSubjects() {
        BusRealtimeData.shared.busRealtimeData.subscribe(onNext: { [weak self] result in
            guard let self else { return }
            let isLoading = BusRealtimeData.shared.isLoading.value
            if isLoading, result.isEmpty {
                return
            }
            let showSecondary = BusRealtimeData.shared.showSecondaryEta.value
            var sectionItems: [BusRealtimeSectionSpec: [BusArrivalItem]] = [:]
            for spec in layout.allSections {
                let items = result.filter { bus in
                    bus.stop.seq == spec.stopID && spec.routes.contains(Int32(bus.route.seq))
                }.flatMap {
                    arrivalItems(for: $0, destinationStop: spec.destinationStopID, showSecondary: showSecondary)
                }
                sectionItems[spec] = spec.routes.count > 1 ? BusArrivalDeduplication.uniqueItems(items).sorted() : items
            }
            BusRealtimeData.shared.busRealtimeSectionItems.accept(sectionItems)
            render()
            // Set the loading state to false
            BusRealtimeData.shared.isLoading.accept(false)
            render()
            contentView.endRefreshing()
        }).disposed(by: disposeBag)
        BusRealtimeData.shared.notices.subscribe(onNext: { [weak self] notices in
            guard let self else { return }
            let isLoading = !self.hasLoadedInitialNotices && notices.isEmpty
            self.contentView.noticeBar.isHidden = notices.isEmpty && !isLoading
            if isLoading {
                self.contentView.noticeBar.carousel.setLoading(true)
            } else {
                self.contentView.noticeBar.carousel.setupUI(with: notices.map { Notice(title: $0.title, url: $0.url) })
            }
        }).disposed(by: disposeBag)
    }

    private func estimatedArrivalTime(for arrival: BusRealtimePageQuery.Data.Bus.Arrival) -> Api.LocalTime? {
        if let arrivalTime = arrival.arrivalTime { return arrivalTime }
        guard arrival.isRealtime, let minutes = arrival.minutes else { return nil }
        return Date.now.addingTimeInterval(Double(minutes) * 60).toLocalTimeString()
    }

    private func secondaryArrivalTime(
        primaryArrivalTime: Api.LocalTime?,
        arrival: BusRealtimePageQuery.Data.Bus.Arrival?,
        destinationStop: Int32?,
        showSecondary: Bool
    ) -> Api.LocalTime? {
        guard showSecondary,
              let destinationStop,
              let primaryArrivalTime,
              let primaryDate = primaryArrivalTime.toLocalTimeOrNil(),
              let arrival,
              let minutes = arrival.destinationTravelMinutes.first(where: {
                  $0.destinationStopId == destinationStop
              })?.minutes
        else { return nil }
        return primaryDate.addingTimeInterval(Double(minutes) * 60).toLocalTimeString()
    }

    private struct FutureLogCandidate {
        let log: BusRealtimePageQuery.Data.Bus.Log
        let time: Foundation.Date
        let serviceDate: Foundation.Date
    }

    // swiftlint:disable:next function_body_length
    private func arrivalItems(
        for bus: BusRealtimePageQuery.Data.Bus,
        destinationStop: Int32?,
        showSecondary: Bool
    ) -> [BusArrivalItem] {
        let now = Foundation.Date.now
        let holidays = BusHolidayCalendar.shared.holidays
        // Scheduled arrivals can carry an arrivalTime while marked non-realtime.
        // Keep them so the next scheduled bus is shown instead of a much later log.
        let liveArrivals = bus.arrival
        let liveItems = liveArrivals.map { arrival in
            BusArrivalItem(
                route: bus.route.name,
                item: arrival,
                secondaryArrivalTime: secondaryArrivalTime(
                    primaryArrivalTime: estimatedArrivalTime(for: arrival),
                    arrival: arrival,
                    destinationStop: destinationStop,
                    showSecondary: showSecondary
                ),
                destinationStopID: destinationStop,
                routeID: Int32(exactly: bus.route.seq)
            )
        }
        // Logs from another service-day type (holiday-aware) are dropped here, so both
        // dispatch-interval detection and future candidates use only comparable days.
        let parsedLogs: [(BusRealtimePageQuery.Data.Bus.Log, Foundation.Date)] = bus.log.compactMap { log in
            guard let time = log.time.toLocalTimeOrNil() else { return nil }
            guard BusRecentDates.isLogInCurrentServiceDayType(
                logDate: log.date,
                logHour: Calendar.current.component(.hour, from: time),
                now: now,
                holidays: holidays
            ) else { return nil }
            return (log, time)
        }
        let logTimesByDate = Dictionary(grouping: parsedLogs, by: { $0.0.date })
        let logDerivedDispatchMinutes = logTimesByDate.values
            .map { entries in
                let times = BusLogMerging.merged(entries.map(\.1), time: { $0 })
                return zip(times, times.dropFirst())
                    .map { current, next in next.timeIntervalSince(current) }
                    .filter { $0 > 0 }
                    .min()
            }
            .compactMap { $0 }
            .min()
            .map { Int($0 / 60) }
        let dispatchMinutes = BusLogMerging.realtimeDispatchMinutes(
            intervals: bus.minimumDispatchIntervals.map { (weekday: $0.weekday, minutes: $0.minutes) },
            logDerivedMinutes: logDerivedDispatchMinutes,
            now: now,
            holidays: holidays
        )
        let lastLiveArrivalDate = liveArrivals.compactMap { arrival -> Foundation.Date? in
            estimatedArrivalTime(for: arrival)?.toLocalTimeOrNil()
        }.max()
        var seenLogTimes = Set(liveArrivals.compactMap { estimatedArrivalTime(for: $0)?.toLocalTimeOrNil() })
        let futureLogCandidates: [FutureLogCandidate] = parsedLogs
            .compactMap { log, time in
                guard let serviceDate = BusLogMerging.realtimeServiceDate(for: time, now: now) else { return nil }
                guard serviceDate > now else { return nil }
                return FutureLogCandidate(log: log, time: time, serviceDate: serviceDate)
            }
        let selectedLogs = BusLogMerging.realtimeTabLogs(
            candidates: futureLogCandidates,
            serviceDate: { $0.serviceDate },
            dispatchMinutes: dispatchMinutes,
            lastLiveArrival: lastLiveArrivalDate,
            now: now
        )
        let logItems = selectedLogs.compactMap { candidate -> (BusArrivalItem, Foundation.Date)? in
            let log = candidate.log
            let time = candidate.time
            let serviceDate = candidate.serviceDate
            guard seenLogTimes.insert(time).inserted else { return nil }
            // A historical log is valid even when realtime has no row with the same
            // clock value. Reuse an arrival only as a rendering template; scheduledTime
            // remains the source of truth for this row's ETA.
            guard let arrival = bus.arrival.first(where: {
                $0.time?.toLocalTimeOrNil() == time || $0.arrivalTime?.toLocalTimeOrNil() == time
            }) ?? destinationStop.flatMap({ stop in
                bus.arrival.first(where: { $0.destinationTravelMinutes.contains { $0.destinationStopId == stop } })
            }) ?? bus.arrival.first else { return nil }
            let item = BusArrivalItem(
                route: bus.route.name,
                item: arrival,
                secondaryArrivalTime: secondaryArrivalTime(
                    primaryArrivalTime: log.time,
                    arrival: arrival,
                    destinationStop: destinationStop,
                    showSecondary: showSecondary
                ),
                scheduledTime: log.time,
                destinationStopID: destinationStop,
                routeID: Int32(exactly: bus.route.seq)
            )
            return (item, serviceDate)
        }
        // Realtime entries are ordered by their remaining minutes. Log entries are
        // selected by BusLogMerging.realtimeTabLogs (at least max(dispatch interval, 15 min)
        // apart from the preceding live/log entry).
        return BusArrivalDeduplication.uniqueItems(liveItems.sorted() + logItems.sorted { $0.1 < $1.1 }.map(\.0))
    }

    private func busRealtimeInput(dates: [Api.Date]) -> [BusRouteStopInput] {
        let showSecondary = BusRealtimeData.shared.showSecondaryEta.value
        var seen = Set<[Int32]>()
        var inputs: [BusRouteStopInput] = []
        // The log field is still requested for selected stops because it is used as the fallback ETA source.
        for spec in layout.allSections {
            let destinations = spec.destinationStopID.map { [$0] } ?? []
            for route in spec.routes where seen.insert([route, spec.stopID]).inserted {
                inputs.append(BusRouteStopInput(
                    route: route,
                    stop: spec.stopID,
                    destinationStops: showSecondary && !destinations.isEmpty ? .some(destinations) : .none,
                    limit: .some(3),
                    dates: .some(dates)
                ))
            }
        }
        return inputs
    }

    #if DEBUG
        /// UI-test hooks that pin the loading skeleton or the error block. Returns true when one applied.
        private func applyDebugFetchOverride() -> Bool {
            if ProcessInfo.processInfo.arguments.contains("-UIDebugBusLoading") {
                BusRealtimeData.shared.isLoading.accept(true)
                return true
            }
            if ProcessInfo.processInfo.arguments.contains("-UIDebugBusError") {
                lastRequestFailed = true
                BusRealtimeData.shared.isLoading.accept(false)
                render()
                return true
            }
            return false
        }
    #endif

    private var noticeLanguage: String {
        let currentLanguage = Locale.current.language.languageCode?.identifier ?? "ko"
        return currentLanguage.starts(with: "ko") ? "KOREAN" : "ENGLISH"
    }

    /// `completion` runs once on the main actor when this request ends: applied, failed, or dropped as stale.
    private func fetchBusRealtimeData(completion: (@MainActor () -> Void)? = nil) {
        #if DEBUG
            if applyDebugFetchOverride() {
                completion?()
                return
            }
        #endif
        latestRequestGeneration += 1
        let requestGeneration = latestRequestGeneration
        let noticeLanguage = noticeLanguage
        // Refresh holidays in the background; until then the empty set gives the
        // existing weekday/Saturday/Sunday classification without delaying this poll.
        BusHolidayCalendar.shared.refreshIfNeeded { [weak self] in self?.fetchBusRealtimeData() }
        let dates = BusRecentDates.logRequestDates(holidays: BusHolidayCalendar.shared.holidays)
        let busInput = busRealtimeInput(dates: dates)
        let inputChanged = lastAppliedBusInput != busInput || lastAppliedNoticeLanguage != noticeLanguage
        let requestChanged = lastRequestedBusInput != busInput || lastRequestedNoticeLanguage != noticeLanguage
        lastRequestedBusInput = busInput
        lastRequestedNoticeLanguage = noticeLanguage
        // New stops or language load like the first time (skeleton, then cards or the error block). Polls that repeat
        // a failed request retry quietly so the error block does not flicker to the skeleton.
        if inputChanged, !lastRequestFailed || requestChanged {
            lastRequestFailed = false
            BusRealtimeData.shared.isLoading.accept(true)
            render()
        }
        let logAfter = BusRealtimeLogRequest.logAfter(now: Foundation.Date())
        Task {
            let outcome = await BusRealtimeLogRequest.fetch(
                input: busInput,
                logAfter: logAfter,
                supportsLogWindow: serverSupportsLogWindow
            ) { input in
                await self.fetchBusRealtimePage(input: input, language: noticeLanguage)
            }
            await MainActor.run {
                defer { completion?() }
                if !outcome.supportsLogWindow {
                    serverSupportsLogWindow = false
                }
                // Timer ticks issue newer requests with identical inputs; keep applying a slow response unless the
                // selected stops changed or a newer response was already rendered.
                guard requestGeneration > lastAppliedRequestGeneration,
                      busInput == busRealtimeInput(dates: dates) else { return }
                applyRealtimeResponse(
                    outcome.data, generation: requestGeneration, busInput: busInput, noticeLanguage: noticeLanguage
                )
            }
        }
    }

    private func applyRealtimeResponse(
        _ data: BusRealtimePageQuery.Data?, generation: Int, busInput: [BusRouteStopInput], noticeLanguage: String
    ) {
        guard let data else {
            lastRequestFailed = true
            BusRealtimeData.shared.isLoading.accept(false)
            render()
            contentView.endRefreshing()
            return
        }
        lastRequestFailed = false
        lastAppliedRequestGeneration = generation
        lastAppliedBusInput = busInput
        lastAppliedNoticeLanguage = noticeLanguage
        loadedRouteStops = Set(busInput.map { BusRouteStop(route: $0.route, stop: $0.stop) })
        BusRealtimeData.shared.busRealtimeData.accept(data.bus)
        hasLoadedInitialNotices = true
        BusRealtimeData.shared.notices.accept(data.notices.flatMap(\.notices))
        render()
        if data.bus.isEmpty {
            BusRealtimeData.shared.isLoading.accept(false)
        }
    }

    private func fetchBusRealtimePage(
        input: [BusRouteStopInput], language: String
    ) async -> BusRealtimeLogRequest.Attempt<BusRealtimePageQuery.Data> {
        do {
            let response = try await Network.shared.client.fetch(
                query: BusRealtimePageQuery(language: language, busInput: input),
                cachePolicy: .networkOnly,
                requestConfiguration: Network.pollingConfiguration
            )
            return BusRealtimeLogRequest.Attempt(
                data: response.data,
                errorMessages: response.errors?.compactMap(\.message) ?? []
            )
        } catch {
            return BusRealtimeLogRequest.Attempt(
                data: nil,
                errorMessages: BusRealtimeLogRequest.graphQLErrorMessages(in: error)
            )
        }
    }

    /// Fetches now, then every 15 s counted from the end of the previous fetch.
    private func startPolling() {
        refreshScheduler.start()
    }

    private func stopPolling() {
        refreshScheduler.stop()
    }

    private func moveToEntireTimetable(_ spec: BusRealtimeSectionSpec) {
        guard let nc = navigationController as? BusNC else { return }
        nc.moveToTimetableVC(
            stopID: spec.stopID, routes: spec.routes, routeNames: spec.routeNames, stopName: spec.stopName
        )
    }

    private func openDepartureLogSheet(_ stopID: Int32, _ routes: [Int32]) {
        // Try the selected tab first, then every tab, so a sheet opened by link still gets its badges and stop name.
        let spec = ([selectedTab] + [BusRealtimeType.city, .seoul, .suwon]).lazy
            .compactMap { tab in self.layout.sections(for: tab).first { $0.stopID == stopID && $0.routes == routes } }
            .first
        let vc = BusLogVC(stopID: stopID, routes: routes, routeNames: spec?.routeNames ?? [], stopName: spec?.stopName ?? "")
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    private func openBusStopVC(_ stopID: Int32, _ routes: [Int32]) {
        let vc = BusStopInfoVC(input: routes.map { BusRouteStopInput(route: $0, stop: stopID) })
        vc.sheetPresentationController?.prefersGrabberVisible = true
        presentOrShowDuoDetail(vc)
    }

    @objc
    func appDidEnterBackground() {
        stopPolling()
    }

    @objc
    func appWillEnterForeground() {
        startPolling()
    }

    @objc
    private func openQuickSettings() {
        let vc = BusQuickSettingsVC(
            showSecondaryEta: BusRealtimeDisplaySettings.showsSecondaryEta,
            seoulTarget: BusRealtimeDisplaySettings.seoulTargetStop
        )
#if DEBUG
        vc.debugGroup = debugGroupOverride
        vc.updateDebugGroup = { [weak self] group in
            self?.debugGroupOverride = group
            if let group {
                self?.applyLocationGroup(group)
            } else {
                self?.locationManager.requestLocation()
            }
        }
#endif
        vc.updateShowSecondaryEta = { isOn in
            BusRealtimeDisplaySettings.showsSecondaryEta = isOn
            self.render()
            BusRealtimeData.shared.showSecondaryEta.accept(isOn)
            self.fetchBusRealtimeData()
            self.render()
            BusRealtimeData.shared.busRealtimeData.accept(BusRealtimeData.shared.busRealtimeData.value)
        }
        vc.updateSeoulTarget = { target in
            BusRealtimeDisplaySettings.seoulTargetStop = target
            self.render()
            BusRealtimeData.shared.seoulTargetStop.accept(target)
            BusRealtimeData.shared.busRealtimeData.accept(BusRealtimeData.shared.busRealtimeData.value)
            self.fetchBusRealtimeData()
        }
        vc.openHelp = { [weak self] in self?.openHelpVC() }
        vc.openInquiry = { [weak self] in self?.openInquiry() }
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom { context in
                min(vc.preferredSheetHeight, context.maximumDetentValue)
            }]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    private func openHelpVC() {
        AnalyticsManager.logSelect(.busOpenHelp)
        let vc = BusHelpVC()
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
        }
        presentOrShowDuoDetail(vc)
    }

    private func openInquiry() {
        navigationController?.pushOrShowDuoDetail(
            InquiryChatVC(entryScreen: "bus", entryScreenName: "버스")
        )
    }

    #if DEBUG
        func presentDebugQuickSettings() {
            openQuickSettings()
        }

        func presentDebugDepartureLog(stopID: Int32, routes: [Int32]) {
            openDepartureLogSheet(stopID, routes)
        }

        func presentDebugBusStop(stopID: Int32, routes: [Int32]) {
            openBusStopVC(stopID, routes)
        }
    #endif
} // swiftlint:disable:this file_length
