//
//  CommuterBusVC.swift
//  hyuabot
//
//  Created by Codex on 11/8/26.
//

import Api
import CoreLocation
import UIKit

/// `first`: nothing drawn yet (skeleton). `refresh`: pull to refresh with the content kept on screen.
enum CommuterLoad: Equatable { case idle, first, refresh }

@MainActor
final class CommuterBusVC: UIViewController, SettingsStyledScreen {
    private let autoLoad: Bool
    private let locationManager = CLLocationManager()
    private let scrollView = UIScrollView()
    private var scrollLeadingConstraint = NSLayoutConstraint()
    private var scrollTrailingConstraint = NSLayoutConstraint()
    private let content = UIStackView()
    private let subtitleLabel = UILabel()
    private let directionView = CommuterDirectionSegmentView()
    private let routeHeader = CommuterRouteSectionHeaderView()
    private let routeGrid = CommuterRouteGridView()
    private let skeleton = CommuterSkeletonCardView()
    private let timeline = CommuterTimelineCardView()
    private let errorCard = UIView()
    private let errorLabel = UILabel()
    private let disclaimerContainer = UIView()
    private let disclaimerLabel = UILabel()
    private let refreshControl = UIRefreshControl()

    private var routes: [CommuterRoute] = []
    private var context: CommuterServiceContext?
    private var selection = CommuterSelection.auto
    private var load = CommuterLoad.idle
    private var loadFailed = false
    private var usesFixture = false
    private var clockTimer: Timer?
    private var loadTask: Task<Void, Never>?
    private var locationTask: Task<Void, Never>?
    private var nextRunTask: Task<Void, Never>?
    /// Last location fix; also applied to contexts built by later loads.
    private var lastLocation: ShuttleGeoCoordinate?
    private var locationGranted = false

    init(autoLoad: Bool = true) {
        self.autoLoad = autoLoad
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { NotificationCenter.default.removeObserver(self) }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "campus.commuter.title")
        view.accessibilityIdentifier = "commuter.root"
        view.backgroundColor = SettingsStyle.Color.background
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        configureScrollLayout()
        configureContentLayout()
        configureCards()
        configureDisclaimer()
        bindActions()

#if DEBUG
        if let mode = CommuterDebugFixture.activeMode {
            usesFixture = true
            let scenario = CommuterDebugFixture.scenario(mode)
            apply(routes: scenario.routes, context: scenario.context, isLoading: scenario.isLoading)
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
        guard autoLoad, !usesFixture else { return }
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

    func apply(routes: [CommuterRoute], context: CommuterServiceContext, isLoading: Bool) {
        self.routes = routes
        self.context = context
        load = isLoading ? .first : .idle
        loadFailed = false
        render()
    }

    func refreshClock(now: Foundation.Date = Foundation.Date()) {
        guard autoLoad, !usesFixture, load == .idle, !routes.isEmpty, var context else { return }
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
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 2),
            content.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -40),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32)
        ])

    }

    private func configureContentLayout() {
        subtitleLabel.numberOfLines = 0
        subtitleLabel.accessibilityIdentifier = "commuter.subtitle"
        content.addArrangedSubview(subtitleLabel)
        content.setCustomSpacing(HYUMetrics.Layout.cardGap, after: subtitleLabel)
        content.addArrangedSubview(directionView)
        content.setCustomSpacing(HYUMetrics.Layout.cardGap, after: directionView)
        content.addArrangedSubview(routeHeader)
        content.setCustomSpacing(HYUMetrics.Layout.controlToContent, after: routeHeader)
        content.addArrangedSubview(routeGrid)
        content.setCustomSpacing(HYUMetrics.Layout.cardGap, after: routeGrid)
        content.addArrangedSubview(skeleton)
        content.setCustomSpacing(HYUMetrics.Layout.cardGap, after: skeleton)
        content.addArrangedSubview(timeline)
        content.setCustomSpacing(HYUMetrics.Layout.cardGap, after: timeline)
        content.addArrangedSubview(errorCard)
        content.setCustomSpacing(HYUMetrics.Layout.cardGap, after: errorCard)
        content.addArrangedSubview(disclaimerContainer)
    }

    private func configureCards() {
        errorCard.backgroundColor = SettingsStyle.Color.card
        errorCard.layer.cornerRadius = 16
        errorCard.accessibilityIdentifier = "commuter.error"
        let errorTap = UITapGestureRecognizer(target: self, action: #selector(retryLoad))
        errorCard.addGestureRecognizer(errorTap)
        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center
        errorCard.addSubview(errorLabel)
        errorLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            errorLabel.topAnchor.constraint(equalTo: errorCard.topAnchor, constant: 24),
            errorLabel.leadingAnchor.constraint(equalTo: errorCard.leadingAnchor, constant: 24),
            errorLabel.trailingAnchor.constraint(equalTo: errorCard.trailingAnchor, constant: -24),
            errorLabel.bottomAnchor.constraint(equalTo: errorCard.bottomAnchor, constant: -24)
        ])
    }

    private func configureDisclaimer() {
        disclaimerContainer.addSubview(disclaimerLabel)
        disclaimerLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            disclaimerLabel.topAnchor.constraint(equalTo: disclaimerContainer.topAnchor),
            disclaimerLabel.leadingAnchor.constraint(equalTo: disclaimerContainer.leadingAnchor, constant: 4),
            disclaimerLabel.trailingAnchor.constraint(equalTo: disclaimerContainer.trailingAnchor, constant: -4),
            disclaimerLabel.bottomAnchor.constraint(equalTo: disclaimerContainer.bottomAnchor)
        ])
        disclaimerLabel.numberOfLines = 1
        disclaimerLabel.lineBreakMode = .byTruncatingTail
        disclaimerLabel.accessibilityIdentifier = "commuter.disclaimer"
    }

    private func bindActions() {
        directionView.onSelect = { [weak self] direction in
            guard let self, let context = self.context else { return }
            let model = CommuterBusLogic.makeModel(routes: self.routes, context: context, selection: self.selection)
            let routeName = direction == model.autoDirection
                ? model.autoRouteName
                : self.routes.first(where: { $0.direction == direction })?.name
            self.selection = CommuterSelection(direction: direction, routeName: routeName, expanded: false)
            self.render()
        }
        routeGrid.onSelect = { [weak self] name in
            guard let self, let context = self.context else { return }
            let model = CommuterBusLogic.makeModel(routes: self.routes, context: context, selection: self.selection)
            AnalyticsManager.logSelect(.commuterSelectRoute, name: name)
            self.selection = CommuterSelection(direction: model.selectedDirection, routeName: name, expanded: false)
            self.render()
        }
        routeHeader.onResetToNearest = { [weak self] in
            AnalyticsManager.logSelect(.commuterResetNearest)
            self?.selection = .auto
            self?.render()
        }
        timeline.onExpand = { [weak self] in
            guard let self else { return }
            AnalyticsManager.logSelect(.commuterExpandStops)
            self.selection.expanded = true
            self.render()
        }
        timeline.onOpenMap = { [weak self] stop in self?.openMap(for: stop) }
    }

    private func render() {
        let model = context.map { CommuterBusLogic.makeModel(routes: routes, context: $0, selection: selection) }
        directionView.configure(items: model?.directions ?? [])
        routeHeader.configure(showsReset: model?.showsResetToNearest ?? false)
        routeGrid.configure(items: model?.routes ?? [])
        updateLabel(subtitleLabel, text: model.map { subtitle(for: $0.subtitle) } ?? "",
                    font: SettingsStyle.font(14), color: SettingsStyle.Color.secondaryText, lineHeight: 20)
        updateLabel(errorLabel, text: String(localized: "commuter.error"),
                    font: SettingsStyle.font(15), color: SettingsStyle.Color.secondaryText, lineHeight: 20)
        updateLabel(disclaimerLabel, text: String(localized: "commuter.disclaimer"),
                    font: SettingsStyle.font(12), color: SettingsStyle.Color.commuterFaint, lineHeight: 16,
                    lineBreakMode: .byTruncatingTail)

        let showLoading = load == .first
        let showError = load == .idle && LoadFailurePolicy.showsError(requestFailed: loadFailed, hasData: model != nil)
        let showTimeline = !showLoading && !showError && model?.summary != nil
        skeleton.isHidden = !showLoading
        timeline.isHidden = !showTimeline
        errorCard.isHidden = !showError
        disclaimerContainer.isHidden = !showTimeline
        directionView.isHidden = false
        routeHeader.isHidden = false
        routeGrid.isHidden = false
        if showLoading { skeleton.startPulse() } else { skeleton.stopPulse() }
        if let model, let summary = model.summary {
            timeline.configure(summary: summary, offNotice: model.offNotice, rows: model.rows)
        }
    }

}

extension CommuterBusVC {
    private func updateLabel(
        _ label: UILabel,
        text: String,
        font: UIFont,
        color: UIColor,
        lineHeight: CGFloat,
        lineBreakMode: NSLineBreakMode = .byWordWrapping
    ) {
        label.attributedText = SettingsStyle.attributedText(
            text, font: font, color: color, lineHeight: lineHeight, alignment: label.textAlignment,
            lineBreakMode: lineBreakMode
        )
    }

    private func subtitle(for subtitle: CommuterPeriodSubtitle) -> String {
        switch subtitle {
        case .semester(let endDay):
            return String(localized: "commuter.period.semester_until.\(CommuterBusLogic.dayText(endDay))")
        case .weekdaysOnly:
            return String(localized: "commuter.period.weekdays_only")
        }
    }

    @objc
    private func appWillEnterForeground() {
        updateLocationGranted()
        refreshClock()
    }

    @objc
    private func refreshPulled() {
        guard !usesFixture else { refreshControl.endRefreshing(); return }
        reload(refresh: true)
    }

    @objc
    private func retryLoad() { reload() }

    private static func isGranted(_ status: CLAuthorizationStatus) -> Bool {
        status == .authorizedWhenInUse || status == .authorizedAlways
    }

    /// Reads the cache first (draws at once when the campus tab already fetched today), then always fetches from the
    /// network. Location is requested in parallel and never blocks the first draw.
    private func reload(refresh: Bool = false) {
        guard loadTask == nil else { return }
        load = refresh && context != nil ? .refresh : .first
        loadFailed = false
        render()
        requestLocation()
        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                loadTask = nil
                refreshControl.endRefreshing()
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
        guard autoLoad, !usesFixture else { return }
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

    private func openMap(for stop: CommuterStop) {
        guard stop.hasCoordinate else { return }
        let coordinate = CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)
        let choices = MapAppChoices.choices(name: stop.name, coordinate: coordinate) { app in
            AnalyticsManager.logSelect(.commuterSelectMapApp, name: app.rawValue)
        }
        present(CommuterMapChooserVC(stopName: stop.name, choices: choices), animated: true)
    }
}

extension CommuterBusVC: @preconcurrency CLLocationManagerDelegate {}
