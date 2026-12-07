//
//  CampusVC.swift
//  hyuabot
//

import Api
import RealmSwift
import SnapKit
import UIKit

enum CampusDestination: String {
    case commuterBus = "commuter_bus"
    case map
    case readingRoom = "reading_room"
    case calendar
    case contact
    case setting
    case inquiry
    case donate
}

final class CampusNC: UINavigationController {
    convenience init() {
        self.init(rootViewController: CampusVC())
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureNavigationBar()
    }

    func open(_ destination: CampusDestination, animated: Bool) {
        popToRootViewController(animated: false)
        guard let campusViewController = viewControllers.first as? CampusVC else { return }
        campusViewController.open(destination, animated: animated, logSelection: false)
    }

    private func configureNavigationBar() {
        let appearance = SettingsNavigationStyle.makeAppearance()
        navigationBar.standardAppearance = appearance
        navigationBar.compactAppearance = appearance
        navigationBar.scrollEdgeAppearance = SettingsNavigationStyle.makeScrollEdgeAppearance()
        navigationBar.tintColor = SettingsStyle.Color.link
    }
}

/// Android CampusScreen.kt: hero (commuter bus on ERICA, else the academic calendar), the upcoming-events card
/// (ERICA only), four tool tiles and the support card. Section titles are 16pt gaps read as headings by VoiceOver.
final class CampusVC: UIViewController, SettingsStyledScreen {
    private let autoLoad: Bool
    let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    /// The coach mark anchor; kept across rebuilds so an open tour keeps its target.
    let toolsGrid = UIStackView()

    private(set) var state = CampusScreenState()
    private var commuterLoad: CampusCommuterLoad = .loading
    private var routes: [CommuterRoute] = []
    private var context: CommuterServiceContext?
    private var lastLocation: ShuttleGeoCoordinate?
    private var storedEvents: [CampusEventSource] = []
    private var lastTickDay = ""
    private var fetching = false
    private var started = false
    private var clockTimer: Timer?
    private var eventsToken: NotificationToken?
    var coachMarkPending = false
    private var usesFixture = false
    /// Debug: keep the live events but treat the commuter bus as not running today.
    private var forcesCommuterOff = false
    private var lastFontScale: CGFloat = 0

    init(autoLoad: Bool = true) {
        self.autoLoad = autoLoad
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        eventsToken?.invalidate()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureView()
        configureLayout()
        if autoLoad {
            observeEvents()
            start()
        }
        if usesFixture { render() } else { recompute(force: true) }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        SettingsNavigationStyle.screenWillAppear(self)
        guard autoLoad, !usesFixture else { return }
        tick()
        scheduleClock()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        SettingsNavigationStyle.screenWillDisappear(self)
        clockTimer?.invalidate()
        clockTimer = nil
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.campus)
        coachMarkPending = true
        showCoachMarkIfReady()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if fontScale != lastFontScale { render() }
    }

    // MARK: - State

    /// Draws a fixed board (tests and debug fixtures).
    func apply(_ state: CampusScreenState) {
        self.state = state
        render()
    }

    private var campusID: Int {
        let stored = UserDefaults.standard.integer(forKey: "campusID")
        return stored == 0 ? CampusLogic.ericaCampusID : stored
    }

    private func recompute(force: Bool = false, now: Foundation.Date = Foundation.Date()) {
        guard !usesFixture else { return }
        let next = CampusLogic.state(
            campusID: campusID, events: storedEvents, commuterLoad: commuterLoad, routes: routes,
            context: forcesCommuterOff ? nil : context, now: now
        )
        guard force || next != state else { return }
        state = next
        render()
    }

    /// Every minute while visible, and on return: a new day reloads the commuter bus, including after a failed load.
    /// A fetch still running at the day change keeps the old day, so the next tick reloads for the new one.
    private func tick() {
        let now = Foundation.Date()
        let day = CommuterBusLogic.queryDateString(now)
        if !lastTickDay.isEmpty, day != lastTickDay {
            guard !fetching else { return recompute(now: now) }
            loadCommuter()
        }
        lastTickDay = day
        recompute(now: now)
    }

    private func scheduleClock() {
        clockTimer?.invalidate()
        let now = Foundation.Date()
        let next = now.addingTimeInterval(60 - now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60))
        let timer = Timer(fire: next, interval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        clockTimer = timer
    }

    private func start() {
        guard !started else { return }
        started = true
        lastTickDay = CommuterBusLogic.queryDateString(Foundation.Date())
        loadCommuter()
        Task { @MainActor in await fillEventCacheIfEmpty() }
    }

    private func retry() {
        loadCommuter()
    }

    /// Network only. The board draws from the first stop first, then the nearest stop once the location (4 s at most) arrives.
    private func loadCommuter() {
        guard autoLoad, !usesFixture, !fetching else { return }
        fetching = true
        if context == nil { commuterLoad = .loading }
        recompute()
        Task { @MainActor in
            let now = Foundation.Date()
            let query = CommuterBusPageQuery(date: CommuterBusLogic.queryDateString(now))
            let data = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly).data
            fetching = false
            guard let data else {
                commuterLoad = .failed
                recompute()
                return
            }
            routes = CommuterBusLogic.routes(from: data.commute, korean: Bundle.main.preferredLocalizations.first == "ko")
            context = CommuterServiceContext(
                date: now,
                nowMinutes: CommuterBusLogic.minutesOfDay(now),
                periodType: data.shuttle.period?.type,
                holidayType: data.shuttle.holiday?.type,
                userLocation: lastLocation
            )
            commuterLoad = .ready
            recompute()
            guard case .coordinate(let here) = await IntentLocationProvider.currentLocation(timeout: 4) else { return }
            lastLocation = here
            context?.userLocation = here
            recompute()
        }
    }

    private func observeEvents() {
        eventsToken = Event.fetchAll().observe { [weak self] changes in
            switch changes {
            case .initial(let results), .update(let results, _, _, _):
                self?.storedEvents = results.map {
                    CampusEventSource(
                        id: $0.id, title: $0.title, categoryName: $0.categoryName,
                        start: String($0.startDate.prefix(10)), end: String($0.endDate.prefix(10))
                    )
                }
                self?.recompute()
            case .error:
                break
            }
        }
    }

    /// Only when the calendar screen has never filled the cache; later refreshes belong to the calendar screen.
    private func fillEventCacheIfEmpty() async {
        guard Event.fetchAll().isEmpty,
              let data = try? await Network.shared.client.fetch(query: CalendarPageQuery(), cachePolicy: .networkOnly).data,
              Event.fetchAll().isEmpty else { return }
        let events = await Event.transformTranslated(from: data.calendar.categories)
        await Event.replaceAll(with: events)
        UserDefaults.standard.set(data.calendar.version, forKey: "calendarVersion")
    }

    // MARK: - Debug

#if DEBUG
    /// `hyuabot://debug/campus?state=commuter|departed|seoul|loading|failed|commuterOff|liveOff|live`.
    func applyDebugState(_ name: String?) {
        forcesCommuterOff = name == "liveOff"
        if let name, let fixture = CampusDebugFixture.state(named: name) {
            usesFixture = true
            clockTimer?.invalidate()
            apply(fixture)
        } else {
            usesFixture = false
            recompute(force: true)
        }
    }
#endif

    // MARK: - Layout

    private func configureView() {
        title = String(localized: "tabbar.campus")
        view.backgroundColor = SettingsStyle.Color.background
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        scrollView.accessibilityIdentifier = "campus.scroll"
        scrollView.alwaysBounceVertical = true
        scrollView.backgroundColor = .clear
        scrollView.contentInsetAdjustmentBehavior = .automatic
        contentStack.axis = .vertical
        contentStack.spacing = 0
        toolsGrid.axis = .vertical
        toolsGrid.spacing = 10
    }

    private func configureLayout() {
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            // Horizontal safe-area is 0 on phones; in the Duo wide layout it carries the rail / detail pane.
            scrollView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor,
                constant: -HYUMetrics.Layout.screenBottom
            )
        ])
    }

    private var fontScale: CGFloat {
        UIFontMetrics(forTextStyle: .body).scaledValue(for: 100, compatibleWith: traitCollection) / 100
    }

    private func render() {
        guard isViewLoaded else { return }
        lastFontScale = fontScale
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        toolsGrid.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var calendarOwner: UIControl?
        var commuterOwner: UIControl?

        if let hero = makeHero() {
            addSpacer(16)
            contentStack.addArrangedSubview(hero)
            if case .events = state.hero { calendarOwner = hero as? UIControl }
            if case .commuter = state.hero { commuterOwner = hero as? UIControl }
        }
        if state.showsEventCard {
            contentStack.addArrangedSubview(CampusSectionHeadingView(title: String(localized: "campus.c.events_title")))
            let card = CampusEventsCardView(events: state.events)
            card.rows.forEach { configure($0, for: .calendar, identifier: false) }
            if calendarOwner == nil { calendarOwner = card.rows.first }
            contentStack.addArrangedSubview(card)
        }

        contentStack.addArrangedSubview(CampusSectionHeadingView(title: String(localized: "campus.c.tools_title")))
        let tiles = state.tools.map(makeTile)
        let columns = CampusLogic.toolColumns(fontScale: fontScale)
        stride(from: 0, to: tiles.count, by: columns).forEach { index in
            let row = UIStackView(arrangedSubviews: Array(tiles[index ..< min(index + columns, tiles.count)]))
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.alignment = .fill
            row.spacing = 10
            toolsGrid.addArrangedSubview(row)
        }
        contentStack.addArrangedSubview(toolsGrid)
        if state.tools.contains(.calendar) { calendarOwner = nil }
        if state.tools.contains(.commuterBus) { commuterOwner = nil }
        // A destination without a tile keeps its identifier on the one control that opens it.
        calendarOwner?.accessibilityIdentifier = "campus.tool.\(CampusDestination.calendar.rawValue)"
        commuterOwner?.accessibilityIdentifier = "campus.tool.\(CampusDestination.commuterBus.rawValue)"

        contentStack.addArrangedSubview(CampusSectionHeadingView(title: String(localized: "campus.c.support_title")))
        let donate = CampusSupportRowControl(title: String(localized: "campus.c.donate"), symbol: "heart", external: true)
        configure(donate, for: .donate)
        donate.accessibilityLabel = String(localized: "campus.c.donate_desc")
        let setting = CampusSupportRowControl(title: String(localized: "campus.c.setting"), symbol: "gearshape")
        configure(setting, for: .setting)
        let inquiry = CampusSupportRowControl(title: String(localized: "campus.c.inquiry"), symbol: "bubble.left")
        configure(inquiry, for: .inquiry)
        contentStack.addArrangedSubview(CampusSupportGroupView(rows: [setting, inquiry, donate]))
        showCoachMarkIfReady()
    }

    private func addSpacer(_ height: CGFloat) {
        let spacer = UIView()
        spacer.isAccessibilityElement = false
        spacer.snp.makeConstraints { $0.height.equalTo(height) }
        contentStack.addArrangedSubview(spacer)
    }

    private func makeHero() -> UIView? {
        switch state.hero {
        case .loading:
            return CampusHeroSkeletonView()
        case .failed:
            let card = CampusErrorCardView()
            card.onRetry = { [weak self] in self?.retry() }
            return card
        case .commuter(let hero):
            let control = CampusCommuterHeroControl(hero: hero, stacked: fontScale >= CampusLogic.twoColumnFontScale)
            configure(control, for: .commuterBus, identifier: false)
            return control
        case let .events(first, rest):
            let control = CampusEventHeroControl(first: first, rest: rest)
            configure(control, for: .calendar, identifier: false)
            return control
        case .none:
            return nil
        }
    }
}
