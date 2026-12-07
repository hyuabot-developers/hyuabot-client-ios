//
//  CommuterBusVC.swift
//  hyuabot
//
//  Created by Codex on 11/8/26.
//
//  Android CommuterScreen.kt: route segments, the hero (service days), the location note,
//  the timeline and the unknown-times note. Errors replace the whole body.
//

import Api
import CoreLocation
import SnapKit
import UIKit

@MainActor
final class CommuterBusVC: UIViewController, SettingsStyledScreen {
    private enum Load { case first, refresh, idle }

    /// Everything `render` draws from; an unchanged state skips the redraw so VoiceOver keeps its focus.
    private struct RenderState: Equatable {
        let model: CommuterScreenModel?
        let load: Load
        let loadFailed: Bool
        let locationGranted: Bool
    }

    private let autoLoad: Bool
    private let locationManager = CLLocationManager()
    private let scrollView = UIScrollView()
    private var scrollLeadingConstraint = NSLayoutConstraint()
    private var scrollTrailingConstraint = NSLayoutConstraint()
    private let content = UIStackView()
    private let segments = HYUCapsuleSegmentView(buttonIdentifierPrefix: "commuter.route")
    private let segmentsContainer = UIView()
    private let hero = CommuterHeroView()
    private let heroContainer = UIView()
    private let locationNote = CommuterLocationNoteView()
    private let locationContainer = UIView()
    private let heroGap = UIView()
    private let timeline = CommuterTimelineView()
    private let unknownTimesLabel = UILabel()
    private let unknownTimesContainer = UIView()
    private let skeleton = CommuterSkeletonView()
    private let errorView = CommuterErrorView()
    private let refreshControl = UIRefreshControl()
    private let resetButton = UIButton(type: .system)

    private var routes: [CommuterRoute] = []
    private var context: CommuterServiceContext?
    private var selection = CommuterSelection.auto
    private var load = Load.idle
    private var loadFailed = false
    private var locationGranted = false
    private var usesFixture = false
    private var clockTimer: Timer?
    private var segmentNames: [String] = []
    private var resetCollapsed = false
    private var fetching = false
    /// The last known location, kept for later reloads.
    private var lastLocation: ShuttleGeoCoordinate?
    private var lastRendered: RenderState?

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
        configureContent()
        configureResetButton()
        bindActions()

#if DEBUG
        if let mode = CommuterDebugFixture.activeMode {
            usesFixture = true
            let scenario = CommuterDebugFixture.scenario(mode)
            selection = scenario.selection
            apply(routes: scenario.routes, context: scenario.context, isLoading: scenario.isLoading, failed: scenario.failed)
            return
        }
#endif
        if autoLoad {
            requestLocationAuthorizationIfNeeded()
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(appWillEnterForeground),
                name: UIApplication.willEnterForegroundNotification,
                object: nil
            )
            locationGranted = Self.hasLocationPermission(locationManager)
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

    /// Draws a fixed state. Without `locationGranted` the note follows whether the context has a location.
    func apply(
        routes: [CommuterRoute], context: CommuterServiceContext, isLoading: Bool,
        failed: Bool = false, locationGranted: Bool? = nil
    ) {
        self.routes = routes
        self.context = context
        load = isLoading ? .first : .idle
        loadFailed = failed
        self.locationGranted = locationGranted ?? (context.userLocation != nil)
        render()
    }

    func refreshClock(now: Foundation.Date = Foundation.Date()) {
        guard autoLoad, !usesFixture else { return }
        let granted = Self.hasLocationPermission(locationManager)
        if granted != locationGranted {
            locationGranted = granted
            if granted { refreshLocation() }
            render()
        }
        guard load == .idle, !loadFailed, !routes.isEmpty, var context else { return }
        switch CommuterBusLogic.clockAction(contextDate: context.date, now: now) {
        case .tick(let minutes):
            guard minutes != context.nowMinutes else { return }
            context.date = now
            context.nowMinutes = minutes
            self.context = context
            render()
        case .reloadContext:
            reload()
        }
    }

    // MARK: Layout

    private func configureScrollLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.delegate = self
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

    private func configureContent() {
        let padding = CommuterTimelineMetrics.screenPadding
        wrap(segments, in: segmentsContainer, top: 8, horizontal: padding)
        wrap(hero, in: heroContainer, top: 16, horizontal: padding)
        wrap(locationNote, in: locationContainer, top: 12, horizontal: padding)
        unknownTimesLabel.numberOfLines = 0
        unknownTimesLabel.accessibilityIdentifier = "commuter.unknown_times"
        unknownTimesLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "commuter.c.unknown_times_note"), font: SettingsStyle.font(13),
            color: SettingsStyle.Color.secondaryText, lineHeight: 18
        )
        wrap(unknownTimesLabel, in: unknownTimesContainer, top: 12, horizontal: padding)
        heroGap.snp.makeConstraints { $0.height.equalTo(16) }
        [segmentsContainer, skeleton, heroContainer, locationContainer, heroGap, timeline, unknownTimesContainer, errorView]
            .forEach(content.addArrangedSubview)
    }

    private func wrap(_ child: UIView, in container: UIView, top: CGFloat, horizontal: CGFloat) {
        container.addSubview(child)
        child.snp.makeConstraints {
            $0.top.equalToSuperview().offset(top)
            $0.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(horizontal)
        }
    }

    /// Android ResetAction: a 14 near-me icon and "가까운 정류장으로" while the title is large, the icon alone once it collapses.
    private func configureResetButton() {
        resetButton.accessibilityIdentifier = "commuter.reset_nearest"
        resetButton.accessibilityLabel = String(localized: "commuter.c.route_reset_nearest")
        resetButton.addAction(UIAction { [weak self] _ in
            AnalyticsManager.logSelect(.commuterResetNearest)
            self?.selection = .auto
            self?.render()
        }, for: .touchUpInside)
        updateResetButtonStyle()
    }

    private func updateResetButtonStyle() {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(
            systemName: "location.north.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: resetCollapsed ? 16 : 11, weight: .semibold)
        )?.withRenderingMode(.alwaysTemplate)
        config.baseForegroundColor = SettingsStyle.Color.accent
        if !resetCollapsed {
            config.attributedTitle = AttributedString(
                String(localized: "commuter.c.route_reset_nearest"),
                attributes: AttributeContainer([.font: SettingsStyle.font(13, bold: true)])
            )
            config.imagePadding = 6
        }
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        resetButton.configuration = config
    }

    private func bindActions() {
        segments.onSelect = { [weak self] index in
            guard let self, segmentNames.indices.contains(index) else { return }
            AnalyticsManager.logSelect(.commuterSelectRoute, name: segmentNames[index])
            selection = CommuterSelection(routeName: segmentNames[index])
            render()
        }
        timeline.onExpand = { [weak self] in
            AnalyticsManager.logSelect(.commuterExpandStops)
            self?.selection.expanded = true
            self?.render()
        }
        timeline.onOpenMap = { [weak self] stop in
            self?.present(CommuterStopMapSheetVC(stop: stop), animated: true)
        }
        locationNote.onOpenSettings = {
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        }
        errorView.onRetry = { [weak self] in self?.reload() }
    }

    // MARK: Render

    private func render() {
        let model = context.flatMap { routes.isEmpty ? nil : CommuterBusLogic.makeModel(routes: routes, context: $0, selection: selection) }
        let next = RenderState(model: model, load: load, loadFailed: loadFailed, locationGranted: locationGranted)
        guard next != lastRendered else { return }
        lastRendered = next
        let loading = load == .first
        let failed = loadFailed && !loading
        let showsContent = !loading && !failed && model != nil

        errorView.isHidden = !failed
        segmentsContainer.isHidden = failed
        skeleton.isHidden = !loading
        if loading { skeleton.startPulse() } else { skeleton.stopPulse() }
        configureSegments(model: loading ? nil : model)

        let heroModel = showsContent ? model?.hero : nil
        heroContainer.isHidden = heroModel == nil
        if let heroModel { hero.configure(heroModel) }
        locationContainer.isHidden = !(showsContent && model?.running == true && !locationGranted)
        heroGap.isHidden = !showsContent
        timeline.isHidden = !showsContent
        timeline.configure(rows: showsContent ? model?.rows ?? [] : [])
        unknownTimesContainer.isHidden = !(showsContent && model?.hasUnknownTimes == true)

        let showsReset = model?.showsResetToNearest == true && load == .idle && !loadFailed
        navigationItem.rightBarButtonItem = showsReset ? UIBarButtonItem(customView: resetButton) : nil
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "commuter.reset_nearest"
    }

    private func configureSegments(model: CommuterScreenModel?) {
        guard let model else {
            // Route names are unknown while loading: three blank, dimmed segments.
            segmentNames = []
            segments.configure(items: (0 ..< 3).map { _ in .init(title: " ") }, selected: -1)
            segments.alpha = 0.5
            segments.isUserInteractionEnabled = false
            return
        }
        segmentNames = model.routes.map(\.name)
        let items = model.routes.map { route in
            let direction = String(localized: route.direction == .toCampus ? "commuter.c.direction_to" : "commuter.c.direction_from")
            return HYUCapsuleSegmentView.Item(
                title: String(format: String(localized: "commuter.c.segment_label"), route.name, direction),
                accessibilityLabel: String(format: String(localized: "commuter.c.segment_a11y"), route.name, direction, route.summary),
                identifier: "commuter.route.\(route.name)"
            )
        }
        segments.configure(items: items, selected: model.routes.firstIndex(where: \.isSelected) ?? 0)
        segments.alpha = 1
        segments.isUserInteractionEnabled = true
    }
}

// MARK: - Loading and location

extension CommuterBusVC {
    @objc
    private func appWillEnterForeground() { refreshClock() }

    @objc
    private func refreshPulled() {
        guard !usesFixture, autoLoad else { refreshControl.endRefreshing(); return }
        reload()
    }

    private static func hasLocationPermission(_ manager: CLLocationManager) -> Bool {
        [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)
    }

    private func requestLocationAuthorizationIfNeeded() {
        locationManager.delegate = self
        guard locationManager.authorizationStatus == .notDetermined else { return }
        locationManager.requestWhenInUseAuthorization()
    }

    /// Cache first (when nothing is drawn yet), then the network. A failed network keeps what is already drawn.
    private func reload() {
        guard !fetching, !usesFixture, autoLoad else { return }
        fetching = true
        load = context == nil ? .first : .refresh
        loadFailed = false
        render()
        refreshLocation()
        Task { @MainActor in
            let now = Foundation.Date()
            let query = CommuterBusPageQuery(date: CommuterBusLogic.queryDateString(now))
            if context == nil,
               let cached = try? await Network.shared.client.fetch(query: query, cachePolicy: .cacheOnly)?.data {
                show(cached, now: now)
                load = .refresh
            }
            let fresh = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly).data
            if let fresh {
                show(fresh, now: now)
            } else if context == nil {
                loadFailed = true
            }
            load = .idle
            fetching = false
            render()
            refreshControl.endRefreshing()
        }
    }

    private func show(_ data: CommuterBusPageQuery.Data, now: Foundation.Date) {
        routes = CommuterBusLogic.routes(from: data.commute, korean: Bundle.main.preferredLocalizations.first == "ko")
        context = CommuterServiceContext(
            date: now,
            nowMinutes: CommuterBusLogic.minutesOfDay(now),
            periodType: data.shuttle.period?.type,
            holidayType: data.shuttle.holiday?.type,
            userLocation: lastLocation
        )
        locationGranted = Self.hasLocationPermission(locationManager)
        load = .idle
        render()
    }

    /// Location (4 s at most) arrives separately: draw from the first stop, then switch to the nearest one.
    private func refreshLocation() {
        guard !usesFixture, autoLoad else { return }
        Task { @MainActor in
            guard case .coordinate(let coordinate) = await IntentLocationProvider.currentLocation(timeout: 4) else { return }
            lastLocation = coordinate
            locationGranted = true
            if var context {
                context.userLocation = coordinate
                self.context = context
            }
            render()
        }
    }
}

extension CommuterBusVC: @preconcurrency CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard !usesFixture, autoLoad else { return }
        let granted = Self.hasLocationPermission(manager)
        guard granted != locationGranted else { return }
        locationGranted = granted
        if granted { refreshLocation() }
        render()
    }
}

extension CommuterBusVC: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // The large title collapses into a 44pt bar; the reset action then shows its icon alone.
        let collapsed = (navigationController?.navigationBar.frame.height ?? 0) < 60
        guard collapsed != resetCollapsed else { return }
        resetCollapsed = collapsed
        updateResetButtonStyle()
    }
}
