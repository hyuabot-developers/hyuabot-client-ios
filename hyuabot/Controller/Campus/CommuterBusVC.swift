//
//  CommuterBusVC.swift
//  hyuabot
//
//  Created by Codex on 11/8/26.
//
//  Commuter bus screen, aligned with the Android CommuterScreen: hero, location note, route segments and a
//  full-width stop list. iOS keeps the off-day notice, the partial-timetable notice and the period footer.
//

import Api
import CoreLocation
import UIKit

/// `first`: nothing drawn yet (skeleton). `refresh`: pull to refresh with the content kept on screen.
enum CommuterLoad: Equatable { case idle, first, refresh }

@MainActor
final class CommuterBusVC: UIViewController, SettingsStyledScreen {
    private let autoLoad: Bool
    let locationManager = CLLocationManager()
    private let scrollView = UIScrollView()
    private var scrollLeadingConstraint = NSLayoutConstraint()
    private var scrollTrailingConstraint = NSLayoutConstraint()
    private let content = UIStackView()
    private let heroSkeleton = CommuterSkeletonView(.hero)
    private let rowsSkeleton = CommuterSkeletonView(.rows)
    private let hero = CommuterHeroView()
    private let offNotice = CommuterNoticeView()
    private let locationNote = CommuterLocationNoteView()
    private let segments = CommuterRouteSegmentView()
    private let partialNotice = CommuterNoticeView(topInset: 0)
    private let stopList = CommuterStopListView()
    private let footer = UIStackView()
    private let subtitleLabel = UILabel()
    private let disclaimerLabel = UILabel()
    private let refreshControl = UIRefreshControl()
    private let resetButton = UIButton(type: .system)
    private lazy var resetItem = UIBarButtonItem(customView: resetButton)
    private let loadFailureOverlay = LoadFailureOverlay(sourceScreen: .commuterBus)

    var routes: [CommuterRoute] = []
    var context: CommuterServiceContext?
    private var selection = CommuterSelection.auto
    var load = CommuterLoad.idle
    var loadFailed = false
    var usesFixture = false
    private var clockTimer: Timer?
    var loadTask: Task<Void, Never>?
    var locationTask: Task<Void, Never>?
    var nextRunTask: Task<Void, Never>?
    /// Last location fix; also applied to contexts built by later loads.
    var lastLocation: ShuttleGeoCoordinate?
    var locationGranted = false

    init(autoLoad: Bool = true) {
        self.autoLoad = autoLoad
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { NotificationCenter.default.removeObserver(self) }

    var isAutoLoading: Bool { autoLoad && !usesFixture }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "campus.commuter.title")
        view.accessibilityIdentifier = "commuter.root"
        view.backgroundColor = SettingsStyle.Color.background
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        configureScrollLayout()
        configureContent()
        configureResetButton()
        bindActions()

#if DEBUG
        if let mode = CommuterDebugFixture.activeMode {
            usesFixture = true
            apply(CommuterDebugFixture.scenario(mode))
            return
        }
#endif
        if autoLoad {
            locationGranted = Self.isGranted(locationManager.authorizationStatus)
            locationManager.delegate = self
            if locationManager.authorizationStatus == .notDetermined {
                locationManager.requestWhenInUseAuthorization()
            }
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(appWillEnterForeground),
                name: UIApplication.willEnterForegroundNotification,
                object: nil
            )
            reload()
        } else {
            render()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Cover display: keep content clear of the system strip. Unfolded Duo keeps the full pane width.
        let safe = duoHorizontalSafeInsets
        if scrollLeadingConstraint.constant != safe.left || scrollTrailingConstraint.constant != -safe.right {
            scrollLeadingConstraint.constant = safe.left
            scrollTrailingConstraint.constant = -safe.right
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        SettingsNavigationStyle.screenWillAppear(self)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        refreshClock()
        guard isAutoLoading else { return }
        clockTimer?.invalidate()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshClock() }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.commuterBus)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        SettingsNavigationStyle.screenWillDisappear(self)
        clockTimer?.invalidate()
        clockTimer = nil
    }

    /// Drives the screen without network, location or clock (tests and debug fixtures).
    func apply(
        routes: [CommuterRoute],
        context: CommuterServiceContext?,
        load: CommuterLoad = .idle,
        failed: Bool = false,
        locationGranted: Bool = true,
        selection: CommuterSelection = .auto
    ) {
        self.routes = routes
        self.context = context
        self.load = load
        loadFailed = failed
        self.locationGranted = locationGranted
        self.selection = selection
        render()
    }

    func refreshClock(now: Foundation.Date = Foundation.Date()) {
        guard isAutoLoading, load == .idle, !routes.isEmpty, var context else { return }
        switch CommuterBusLogic.clockAction(contextDate: context.date, now: now) {
        case .tick(let minutes):
            context.date = now
            context.nowMinutes = minutes
            self.context = context
            render()
        case .reloadContext:
            reload()
        }
    }

    private func configureScrollLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        refreshControl.addTarget(self, action: #selector(refreshPulled), for: .valueChanged)
        scrollView.refreshControl = refreshControl
        content.axis = .vertical
        content.alignment = .fill
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(content)
        scrollLeadingConstraint = scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor)
        scrollTrailingConstraint = scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollLeadingConstraint,
            scrollTrailingConstraint,
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            content.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -40)
        ])
    }

    /// Hero or off notice, location note, segments, partial notice, stops, footer.
    private func configureContent() {
        [heroSkeleton, hero, offNotice, locationNote, segments, rowsSkeleton, partialNotice, stopList, footer]
            .forEach(content.addArrangedSubview)
        content.setCustomSpacing(12, after: partialNotice)
        partialNotice.configurePartial()
        subtitleLabel.numberOfLines = 0
        subtitleLabel.accessibilityIdentifier = "commuter.subtitle"
        disclaimerLabel.numberOfLines = 0
        disclaimerLabel.accessibilityIdentifier = "commuter.disclaimer"
        footer.axis = .vertical
        footer.spacing = 4
        footer.addArrangedSubview(subtitleLabel)
        footer.addArrangedSubview(disclaimerLabel)
        footer.isLayoutMarginsRelativeArrangement = true
        footer.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 24, leading: CommuterBoard.screenPadding, bottom: 0, trailing: CommuterBoard.screenPadding
        )
    }

    private func configureResetButton() {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "location", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular))
        config.imagePadding = 6
        config.attributedTitle = AttributedString(
            String(localized: "commuter.route.reset_nearest"),
            attributes: AttributeContainer([.font: SettingsStyle.font(15)])
        )
        config.baseForegroundColor = SettingsStyle.Color.link
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        resetButton.configuration = config
        resetButton.accessibilityIdentifier = "commuter.reset_nearest"
        resetItem.accessibilityIdentifier = "commuter.reset_nearest"
        resetButton.addAction(UIAction { [weak self] _ in self?.resetToNearest() }, for: .touchUpInside)
    }

    private func bindActions() {
        segments.onSelect = { [weak self] name in
            guard let self else { return }
            AnalyticsManager.logSelect(.commuterSelectRoute, name: name)
            selection = CommuterSelection(routeName: name, expanded: false)
            render()
        }
        stopList.onExpand = { [weak self] in
            guard let self else { return }
            AnalyticsManager.logSelect(.commuterExpandStops)
            selection.expanded = true
            render()
        }
        stopList.onOpenMap = { [weak self] stop in self?.openMap(for: stop) }
        locationNote.onOpenSettings = {
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        }
    }

    private func resetToNearest() {
        AnalyticsManager.logSelect(.commuterResetNearest)
        selection = .auto
        render()
    }

    func render() {
        let model = context.flatMap { routes.isEmpty ? nil : CommuterBusLogic.makeModel(routes: routes, context: $0, selection: selection) }
        let loading = load == .first
        let showError = !loading && LoadFailurePolicy.showsError(requestFailed: loadFailed, hasData: model != nil)
        let showContent = !loading && !showError && model != nil

        heroSkeleton.isHidden = !loading
        rowsSkeleton.isHidden = !loading
        if loading {
            heroSkeleton.startPulse()
            rowsSkeleton.startPulse()
        } else {
            heroSkeleton.stopPulse()
            rowsSkeleton.stopPulse()
        }
        segments.isHidden = !(loading || showContent)
        segments.configure(items: showContent ? model?.routes ?? [] : [])

        let heroModel = showContent ? model?.hero : nil
        hero.isHidden = heroModel == nil
        if let heroModel { hero.configure(heroModel) }
        let notice = showContent && model?.running == false ? model?.offNotice : nil
        offNotice.isHidden = notice == nil
        if let notice { offNotice.configureOff(notice) }
        locationNote.isHidden = !(showContent && model?.running == true && !locationGranted)
        partialNotice.isHidden = !(showContent && model?.isPartial == true)
        stopList.isHidden = !showContent
        stopList.configure(rows: showContent ? model?.rows ?? [] : [])
        footer.isHidden = !showContent
        if let model, showContent { configureFooter(model.subtitle) }

        let showsReset = showContent && load == .idle && model?.showsResetToNearest == true
        navigationItem.rightBarButtonItem = showsReset ? resetItem : nil
        loadFailureOverlay.update(visible: showError, in: view, onRetry: { [weak self] in self?.reload() })
    }

    private func configureFooter(_ subtitle: CommuterPeriodSubtitle) {
        let text = switch subtitle {
        case .semester(let endDay): String(localized: "commuter.period.semester_until.\(CommuterBusLogic.dayText(endDay))")
        case .weekdaysOnly: String(localized: "commuter.period.weekdays_only")
        }
        subtitleLabel.attributedText = CommuterText.attributed(
            text, size: 13, line: 18, color: SettingsStyle.Color.secondaryText, lineBreakMode: .byWordWrapping
        )
        disclaimerLabel.attributedText = CommuterText.attributed(
            String(localized: "commuter.disclaimer"), size: 12, line: 16, color: SettingsStyle.Color.commuterFaint,
            lineBreakMode: .byWordWrapping
        )
    }

    func openMap(for stop: CommuterStop) {
        guard stop.hasCoordinate else { return }
        let coordinate = CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)
        let choices = MapAppChoices.choices(name: stop.name, coordinate: coordinate) { app in
            AnalyticsManager.logSelect(.commuterSelectMapApp, name: app.rawValue)
        }
        present(CommuterMapChooserVC(stopName: stop.name, choices: choices), animated: true)
    }

    func endRefreshing() {
        refreshControl.endRefreshing()
    }
}

#if DEBUG
extension CommuterBusVC {
    func apply(_ scenario: CommuterDebugFixture.Scenario) {
        apply(
            routes: scenario.routes, context: scenario.context, load: scenario.load, failed: scenario.failed,
            locationGranted: scenario.locationGranted, selection: scenario.selection
        )
    }
}
#endif

extension CommuterBusVC {
    @objc
    private func appWillEnterForeground() {
        updateLocationGranted()
        refreshClock()
    }

    @objc
    private func refreshPulled() {
        guard isAutoLoading else { endRefreshing(); return }
        reload(refresh: true)
    }

    static func isGranted(_ status: CLAuthorizationStatus) -> Bool {
        status == .authorizedWhenInUse || status == .authorizedAlways
    }

    /// Reads the cache first (draws at once when the campus tab already fetched today), then always fetches from the
    /// network. Location is requested in parallel and never blocks the first draw.
    func reload(refresh: Bool = false) {
        guard isAutoLoading, loadTask == nil else { return }
        load = refresh && context != nil ? .refresh : .first
        loadFailed = false
        render()
        requestLocation()
        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                loadTask = nil
                endRefreshing()
            }
            let now = Foundation.Date()
            let query = CommuterBusPageQuery(date: CommuterBusLogic.queryDateString(now))
            if context == nil, let cached = try? await Network.shared.client.fetch(query: query, cachePolicy: .cacheOnly)?.data {
                show(cached, now: now)
            }
            if let data = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly).data {
                show(data, now: now)
            } else {
                // A failed refresh keeps what is already drawn; the error shows only when nothing was drawn.
                load = .idle
                loadFailed = true
                render()
            }
        }
    }

    private func show(_ data: CommuterBusPageQuery.Data, now: Foundation.Date) {
        routes = CommuterBusLogic.routes(from: data.commute, korean: Bundle.main.preferredLocalizations.first == "ko")
        let period = data.shuttle.period
        let periodEndDay = period.flatMap { CommuterBusLogic.periodBoundaryDay($0.end) }
        let sameDay = context.map { CommuterBusLogic.queryDateString($0.date) == CommuterBusLogic.queryDateString(now) } ?? false
        context = CommuterServiceContext(
            date: now,
            nowMinutes: CommuterBusLogic.minutesOfDay(now),
            periodType: period?.type,
            periodEndDay: periodEndDay,
            holidayType: data.shuttle.holiday?.type,
            nextRunDay: sameDay ? context?.nextRunDay : nil,
            userLocation: lastLocation
        )
        load = .idle
        loadFailed = false
        render()
        if period?.type != "semester", context?.nextRunDay == nil {
            resolveNextRunDay(after: periodEndDay)
        }
    }

    /// Off-season screens look up the next semester after the first draw and then fill in the date.
    private func resolveNextRunDay(after periodEndDay: Foundation.Date?) {
        nextRunTask?.cancel()
        nextRunTask = Task { @MainActor [weak self] in
            let day = await Self.resolveNextSemesterDay(after: periodEndDay)
            guard let self, !Task.isCancelled, let day, var context = self.context else { return }
            context.nextRunDay = day
            self.context = context
            render()
        }
    }

    private static func resolveNextSemesterDay(after periodEndDay: Foundation.Date?) async -> Foundation.Date? {
        var boundary = periodEndDay
        for _ in 0..<4 {
            guard let currentDay = boundary,
                  let next = CommuterBusLogic.calendar.date(byAdding: .day, value: 1, to: currentDay) else { return nil }
            let query = CommuterBusPeriodQuery(date: CommuterBusLogic.queryDateString(next))
            guard let data = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly).data,
                  let period = data.shuttle.period else { return nil }
            if period.type == "semester" {
                return CommuterBusLogic.firstWeekday(onOrAfter: CommuterBusLogic.periodBoundaryDay(period.start) ?? next)
            }
            boundary = CommuterBusLogic.periodBoundaryDay(period.end)
        }
        return nil
    }

    /// Remembers the fix for later loads and applies it to whatever is already drawn.
    private func requestLocation() {
        guard locationGranted else { return }
        locationTask?.cancel()
        locationTask = Task { @MainActor [weak self] in
            guard case .coordinate(let coordinate) = await IntentLocationProvider.currentLocation(timeout: 4),
                  let self, !Task.isCancelled else { return }
            lastLocation = coordinate
            guard var context else { return }
            context.userLocation = coordinate
            self.context = context
            render()
        }
    }

    private func updateLocationGranted() {
        guard isAutoLoading else { return }
        let granted = Self.isGranted(locationManager.authorizationStatus)
        guard granted != locationGranted else { return }
        locationGranted = granted
        // Coming back from Settings with location allowed: fetch a fix for the near-stop highlight.
        if granted { requestLocation() }
        render()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        updateLocationGranted()
    }
}

extension CommuterBusVC: @preconcurrency CLLocationManagerDelegate {}
