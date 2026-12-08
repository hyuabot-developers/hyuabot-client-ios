//
//  SubwayRealtimeVC.swift
//  hyuabot
//

import Api
import ApolloAPI
import RxRelay
import RxSwift
import UIKit

enum SubwayPayloadSelection {
    static func allKeys(weekday: String) -> [SubwayStationInput] {
        func station(_ id: String, _ directions: [String], _ limit: Int?) -> SubwayStationInput {
            SubwayStationInput(
                stationID: id, direction: directions, weekdays: [weekday],
                limit: limit.map { .some(Int32($0)) } ?? .null
            )
        }
        return [
            station("K449", ["up", "down"], 4),
            station("K251", ["up", "down"], 4),
            station("K258", ["up", "down"], nil),
            station("K456", ["up"], nil)
        ]
    }
}

// swiftlint:disable:next type_body_length
class SubwayRealtimeVC: UIViewController {
    private var requestGeneration = 0
    private var lastAppliedGeneration = 0
    private let disposeBag = DisposeBag()
    private let contentView = SubwayRealtimeContentView()
    private var selectedTab: SubwayTabType = .line4
    /// The source updates arrivals every 20 s, so polling faster only repeats the same answer.
    private lazy var refreshScheduler = AutoRefreshScheduler(interval: 20) { [weak self] completion in
        guard let self else { return completion() }
        fetchSubwayRealtimeData(completion: completion)
    }
    /// Whether the latest finished request failed. The error block shows only while no data is loaded for the
    /// current language (SubwayRealtimeTopState.resolve); otherwise the last arrivals stay on screen.
    private var lastRequestFailed = false

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.subwayRealtime)
        showCoachMarksIfNeeded()
    }

    private func showCoachMarksIfNeeded() {
        presentCoachMarks(pageId: "subway.realtime", items: [
            CoachMarkItem(
                id: "subway.tabs",
                targetView: contentView.segmentView,
                title: String(localized: "coach.subway.tabs.title"),
                message: String(localized: "coach.subway.tabs.message")
            ),
            CoachMarkItem(
                id: "subway.transfer",
                targetViewProvider: { [weak self] in self?.contentView.segmentView.button(at: 2) },
                title: String(localized: "coach.subway.transfer.title"),
                message: String(localized: "coach.subway.transfer.message")
            )
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        navigationItem.title = String(localized: "tabbar.subway")
        setupUI()
        setContentScrollView(contentView.scrollView, for: .top)
        observeSubjects()
        SubwayRealtimeData.shared.isLoading.distinctUntilChanged().observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in self?.render() }).disposed(by: disposeBag)
        SubwayRealtimeData.shared.transferUp.observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in self?.render() }).disposed(by: disposeBag)
        SubwayRealtimeData.shared.transferDown.observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in self?.render() }).disposed(by: disposeBag)
        #if DEBUG
            if SubwayDebugFixture.activeMode != nil {
                render()
            }
        #endif
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        render()
        startPolling()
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
        stopPolling()
        releaseDuoSecondary(contentView.duoColumn)
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    private var splitWide = false

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if (duoWideRoot != nil) != splitWide { render() }
        contentView.updateDuoTopInset()
    }

    private func setupUI() {
        view.addSubview(contentView)
        contentView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        navigationItem.backButtonTitle = String(localized: "tabbar.subway")
        contentView.onSelectTab = { [weak self] tab in
            self?.selectedTab = tab
            self?.render()
        }
        contentView.onTimetableTap = { [weak self] target in
            AnalyticsManager.logSelect(.subwayShowEntireTimetable)
            (self?.navigationController as? SubwayNC)?.moveToTimetableVC(line: target.line, heading: target.heading)
        }
        contentView.onRefresh = { [weak self] in
            AnalyticsManager.logSelect(.subwayRefresh)
            self?.refreshScheduler.requestRefresh { [weak self] in self?.contentView.endRefreshing() }
        }
        contentView.refreshButton.onTap = { [weak self] in
            AnalyticsManager.logSelect(.subwayRefresh)
            self?.refreshScheduler.requestRefresh()
        }
        refreshScheduler.onStateChange = { [weak self] in self?.contentView.refreshButton.apply($0) }
        #if DEBUG
            // Fixture screens do not poll; keep their screenshots free of the button.
            contentView.refreshButton.isHidden = SubwayDebugFixture.activeMode != nil
        #endif
        contentView.onRetry = { [weak self] in
            // A retry right after a failure must not wait out the 2 s gap (same as Android).
            guard let self, refreshScheduler.acceptsManualRequest(ignoringGap: true) else { return }
            lastRequestFailed = false
            SubwayRealtimeData.shared.isLoading.accept(true)
            render()
            refreshScheduler.requestRefresh(ignoringGap: true)
        }
    }

    private func render() {
        #if DEBUG
            let fixtureMode = SubwayDebugFixture.activeMode
            let isLoading = fixtureMode == .loading ? true : (fixtureMode != nil ? false : (
                SubwayRealtimeData.shared.isLoading.value
            ))
            let now = fixtureMode != nil ? SubwayDebugFixture.now : Date.now
            let lastFailed = fixtureMode == .error || (fixtureMode == nil && lastRequestFailed)
            let hasData = fixtureMode != nil ? fixtureMode != .error : !SubwayRealtimeData.shared.realtimeData.value.isEmpty
        #else
            let isLoading = SubwayRealtimeData.shared.isLoading.value
            let now = Date.now
            let lastFailed = lastRequestFailed
            let hasData = !SubwayRealtimeData.shared.realtimeData.value.isEmpty
        #endif
        let sections: [SubwaySectionContent]
        switch selectedTab {
        case .line4:
            sections = SubwayDisplayLogic.lineSections(
                line: .line4,
                up: arrivals(.line4, .up),
                down: SubwayDisplayLogic.mergedArrivals(line4: arrivals(.line4, .down), suin: arrivals(.suin, .down))
            )
        case .lineSuin:
            sections = SubwayDisplayLogic.lineSections(line: .suin, up: arrivals(.suin, .up), down: arrivals(.suin, .down))
        case .transfer:
            let routes = transferRoutes()
            sections = SubwayDisplayLogic.transferSections(toIncheon: routes.toIncheon, toHanyang: routes.toHanyang, now: now)
        }
        let top = SubwayRealtimeTopState.resolve(
            lastRequestFailed: lastFailed, hasData: hasData, isTransfer: selectedTab == .transfer,
            hero: SubwayHeroContent(sections: sections, line: selectedTab == .line4 ? .line4 : .suin)
        )
        let failed = top == .failed
        splitWide = syncDuoSecondary(contentView.duoColumn)
        contentView.render(tab: selectedTab, isLoading: isLoading && !failed, sections: sections, top: top, splitSecond: splitWide)
    }

    private func transferRoutes() -> (toIncheon: [SubwayTransferRouteInfo], toHanyang: [SubwayTransferRouteInfo]) {
        #if DEBUG
            if let fixtureMode = SubwayDebugFixture.activeMode {
                return (
                    SubwayDebugFixture.transferRoutes(toIncheon: true, mode: fixtureMode),
                    SubwayDebugFixture.transferRoutes(toIncheon: false, mode: fixtureMode)
                )
            }
        #endif
        let station = String(localized: "subway.station.k258")
        return (
            SubwayRealtimeData.shared.transferUp.value.map {
                SubwayTransferRouteInfo(item: $0, transferStation: station, showsPosition: false)
            },
            SubwayRealtimeData.shared.transferDown.value.map {
                SubwayTransferRouteInfo(item: $0, transferStation: station, showsPosition: true)
            }
        )
    }

    private func arrivals(_ line: SubwayLine, _ heading: SubwayHeadingEnum) -> [SubwayArrivalInfo] {
        #if DEBUG
            if let mode = SubwayDebugFixture.activeMode {
                return SubwayDebugFixture.arrivals(line: line, heading: heading, mode: mode)
            }
        #endif
        let subway: SubwayRealtimePageQuery.Data.Subway? = switch line {
        case .line4: SubwayRealtimeData.shared.combinedRealtimeData.value?.campusBlue
        case .suin: SubwayRealtimeData.shared.combinedRealtimeData.value?.campusYellow
        }
        let direction = heading == .up ? "up" : "down"
        return subway?.arrival.first(where: { $0.direction == direction })?.entries.map(SubwayArrivalInfo.init(entry:)) ?? []
    }

    private func observeSubjects() {
        SubwayRealtimeData.shared.realtimeData.subscribe(onNext: { data in
            // Update Realtime Data
            SubwayRealtimeData.shared.combinedRealtimeData.accept(SubwayCombinedRealtimeData(
                campusBlue: data.first(where: { $0.stationID == "K449" }),
                campusYellow: data.first(where: { $0.stationID == "K251" }),
                oidoBlue: data.first(where: { $0.stationID == "K456" }),
                oidoYellow: data.first(where: { $0.stationID == "K258" })
            ))
        }).disposed(by: disposeBag)
        SubwayRealtimeData.shared.combinedRealtimeData.subscribe(onNext: { [weak self] data in
            guard
                let data,
                let campusBlue = data.campusBlue,
                let campusYellow = data.campusYellow,
                let oidoYellow = data.oidoYellow
            else {
                SubwayRealtimeData.shared.transferUp.accept([])
                SubwayRealtimeData.shared.transferDown.accept([])
                return
            }
            guard let self else { return }
            SubwayRealtimeData.shared.transferUp.accept(processIncheonDirection(
                campusBlue: campusBlue,
                campusYellow: campusYellow,
                oidoYellow: oidoYellow
            ))
            SubwayRealtimeData.shared.transferDown.accept(processHanyangDirection(oidoBlue: data.oidoBlue, oidoYellow: oidoYellow))
        }).disposed(by: disposeBag)
    }

    private func processIncheonDirection(
        campusBlue: SubwayRealtimePageQuery.Data.Subway,
        campusYellow: SubwayRealtimePageQuery.Data.Subway,
        oidoYellow: SubwayRealtimePageQuery.Data.Subway
    ) -> [SubwayTransferItem] {
        let downRealtimeWithoutTransfer: [SubwayTransferItem] = campusYellow.arrival.first(where: { $0.direction == "down" })?.entries
            .filter { entry in entry.terminal.stationID > "K258" && entry.isRealtime && entry.terminal.stationID.hasPrefix("K2")
            }.map { entry in SubwayTransferItem(
                take: entry,
                transfer: nil,
                transferWaitMinutes: nil
            )
            } ?? []
        let downTimetableToTransfer: [SubwayRealtimePageQuery.Data.Subway.Arrival.Entry] = oidoYellow.arrival
            .first(where: { $0.direction == "down" })?.entries.filter { entry in entry.origin?.stationID == "K258"
            } ?? []
        let downRealtimeWithTransfer: [SubwayTransferItem] = campusBlue.arrival.first(where: { $0.direction == "down" })?.entries
            .filter { entry in entry.terminal.stationID == "K456" }
            .map { entry in
                let firstItemWithOutTransfer = findTakeTrain(compare: downRealtimeWithoutTransfer, target: entry)
                return SubwayTransferItem(
                    take: entry,
                    transfer: findTransferTrain(compare: downTimetableToTransfer, entry: entry, target: firstItemWithOutTransfer),
                    transferWaitMinutes: nil
                )
            }.filter { entry in entry.transfer != nil
            } ?? []
        return (downRealtimeWithoutTransfer + downRealtimeWithTransfer).sorted { $0.take.minutes < $1.take.minutes }
    }

    private func processHanyangDirection(
        oidoBlue: SubwayRealtimePageQuery.Data.Subway?,
        oidoYellow: SubwayRealtimePageQuery.Data.Subway
    ) -> [SubwayTransferItem] {
        let first = oidoYellow.arrival.first(where: { $0.direction == "up" })?.entries ?? []
        let line4 = oidoBlue?.arrival.first(where: { $0.direction == "up" })?.entries ?? []
        return SubwayHanyangTransfer.routes(
            arrivingAtOido: first,
            line4Departures: line4,
            minutes: { $0.minutes },
            terminalID: { $0.terminal.stationID },
            isRealtime: { $0.isRealtime }
        ).map {
            SubwayTransferItem(take: $0.take, transfer: $0.transfer, transferWaitMinutes: $0.waitMinutes)
        }
    }

    private func findTakeTrain(
        compare: [SubwayTransferItem],
        target: SubwayRealtimePageQuery.Data.Subway.Arrival.Entry
    ) -> SubwayTransferItem? {
        compare.first(where: { $0.take.minutes > target.minutes })
    }

    private func findTransferTrain(
        compare: [SubwayRealtimePageQuery.Data.Subway.Arrival.Entry],
        entry: SubwayRealtimePageQuery.Data.Subway.Arrival.Entry,
        target: SubwayTransferItem?
    ) -> SubwayRealtimePageQuery.Data.Subway.Arrival.Entry? {
        compare.first(where: { transfer in
            if let target {
                transfer.minutes > entry.minutes + 20 && transfer.minutes < target.take.minutes + 20
            } else {
                transfer.minutes > entry.minutes + 20
            }
        })
    }

    /// `completion` runs once on the main actor when this request ends: applied, failed, or dropped as stale.
    private func fetchSubwayRealtimeData(completion: (@MainActor () -> Void)? = nil) {
        let today = Foundation.Date.now
        let component = Calendar.current.component(.weekday, from: today)
        let weekday = (component == 1 || component == 7) ? "weekends" : "weekdays"
        let language = LanguageManager.shared.apiLanguageTag
        SubwayRealtimeData.shared.prepareForLanguage(language)
        requestGeneration += 1
        let generation = requestGeneration
        let keys = SubwayPayloadSelection.allKeys(weekday: weekday)
        Task {
            let response = try? await Network.shared.client.fetch(
                query: SubwayRealtimePageQuery(
                    keys: keys,
                    language: language
                ),
                cachePolicy: .networkOnly
            )
            await MainActor.run {
                defer { completion?() }
                // A slow response from an earlier timer tick is still applied while the tab (and thus the keys) is unchanged.
                let currentDay = Calendar.current.component(.weekday, from: .now)
                let currentWeekday = (currentDay == 1 || currentDay == 7) ? "weekends" : "weekdays"
                // A newer response is already on screen (and owns the loading state).
                guard generation > self.lastAppliedGeneration else { return }
                guard keys == SubwayPayloadSelection.allKeys(weekday: currentWeekday),
                      language == LanguageManager.shared.apiLanguageTag else {
                    // The day or language changed while this was in flight. If no newer request is pending, ask again
                    // with the current keys so the loading state (and the disabled segment) does not stick.
                    if generation == self.requestGeneration { self.fetchSubwayRealtimeData() }
                    return
                }
                if let data = response?.data {
                    self.lastAppliedGeneration = generation
                    SubwayRealtimeData.shared.realtimeData.accept(data.subway)
                }
                self.lastRequestFailed = response?.data == nil
                SubwayRealtimeData.shared.isLoading.accept(false)
                self.render()
                self.contentView.endRefreshing()
            }
        }
    }

    @objc
    func appDidEnterBackground() {
        stopPolling()
    }

    @objc
    func appWillEnterForeground() {
        startPolling()
    }
}

extension SubwayRealtimeVC {
    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        // Pushed screens (e.g. the timetable) show only the back chevron.
        navigationItem.backButtonDisplayMode = .minimal
    }

    private func startPolling() {
        stopPolling()
        #if DEBUG
            guard SubwayDebugFixture.activeMode == nil else { return }
        #endif
        // Fetches now, then every 20 s counted from the end of the previous fetch.
        refreshScheduler.start()
    }

    private func stopPolling() {
        refreshScheduler.stop()
    }
}

extension SubwayArrivalInfo {
    init(entry: SubwayRealtimePageQuery.Data.Subway.Arrival.Entry) {
        self.init(
            terminalName: entry.terminal.name,
            minutes: entry.minutes,
            isRealtime: entry.isRealtime,
            isLast: entry.isLast ?? false,
            status: entry.status,
            location: entry.location,
            delayMinutes: entry.delayMinutes
        )
    }
}

extension SubwayTransferRouteInfo {
    init(item: SubwayTransferItem, transferStation: String, showsPosition: Bool) {
        let first = SubwayTransferLegInfo(
            line: .from(stationID: item.take.terminal.stationID), terminalName: item.take.terminal.name,
            minutes: item.take.minutes, location: showsPosition ? item.take.location : nil,
            status: showsPosition ? item.take.status : nil
        )
        if let transfer = item.transfer {
            self.init(
                first: first,
                transferStation: transferStation,
                waitMinutes: item.transferWaitMinutes ?? (transfer.minutes - item.take.minutes),
                second: SubwayTransferLegInfo(
                    line: .from(stationID: transfer.terminal.stationID),
                    terminalName: transfer.terminal.name,
                    minutes: transfer.minutes
                )
            )
        } else {
            self.init(first: first, transferStation: nil, waitMinutes: nil, second: nil)
        }
    }
}
