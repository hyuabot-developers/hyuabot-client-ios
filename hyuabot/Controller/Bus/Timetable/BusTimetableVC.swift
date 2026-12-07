//
//  BusTimetableVC.swift
//  hyuabot
//

import Api
import RxRelay
import RxSwift
import UIKit

final class BusTimetableVC: UIViewController {
    let stopID: Int32
    let routes: [Int32]
    let stopName: String
    let routeNames: [String]
    private let disposeBag = DisposeBag()
    private var refreshSubscription: Disposable?
    private var items: [BusTimetableItem] = []
    private var day: BusTimetableDay?
    private var filter: String?
    private var expanded = false
    private var isLoading = true
    private var sections: [BusTimetableHourGroup] = []
    private var showsFold = false
    private var theme = SettingsStyle.Android.busGreen
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let headerView = BusTimetableHeaderView()
    /// Android timetableBottomPadding: 40 below the last hour block. No footnote (Android shows none).
    private let bottomSpacer = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 40))

    init(stopID: Int32, routes: [Int32], routeNames: [String], stopName: String) {
        self.stopID = stopID
        self.routes = routes
        self.routeNames = routeNames
        self.stopName = stopName
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        observeData()
        fetchBusTimetable()
        // The minute grid's column count depends on the text size, so rebuild the blocks when it changes.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: Self, _: UITraitCollection) in
            controller.render()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.busTimetable)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: false)
        configureNavigationBar()
        render()
        BusHolidayCalendar.shared.refreshIfNeeded { [weak self] in self?.render() }
        refreshSubscription?.dispose()
        refreshSubscription = Observable<Int>.interval(.seconds(60), scheduler: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in self?.render() })
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        refreshSubscription?.dispose()
        refreshSubscription = nil
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.background
        tableView.backgroundColor = SettingsStyle.Color.background
        tableView.separatorStyle = .none
        tableView.sectionHeaderTopPadding = 0
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
        tableView.accessibilityIdentifier = "bus.timetable.table"
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(BusTimetableHourBlockCell.self, forCellReuseIdentifier: BusTimetableHourBlockCell.reuseIdentifier)
        view.addSubview(tableView)
        tableView.snp.makeConstraints { $0.edges.equalToSuperview() }
        tableView.tableHeaderView = headerView
        tableView.tableFooterView = bottomSpacer
        headerView.onSelectDay = { [weak self] day in
            guard let self else { return }
            self.day = day
            resetSelection()
        }
        headerView.onSelectFilter = { [weak self] route in
            guard let self else { return }
            filter = route
            resetSelection()
        }
        headerView.onToggleFold = { [weak self] in
            guard let self else { return }
            expanded.toggle()
            render()
        }
    }

    private func resetSelection() {
        expanded = false
        render()
        tableView.setContentOffset(CGPoint(x: 0, y: -tableView.adjustedContentInset.top), animated: false)
    }

    private func configureNavigationBar() {
        let scrolledAppearance = UINavigationBarAppearance()
        scrolledAppearance.configureWithDefaultBackground()
        scrolledAppearance.titleTextAttributes = SettingsNavigationStyle.makeAppearance().titleTextAttributes
        let edgeAppearance = UINavigationBarAppearance()
        edgeAppearance.configureWithTransparentBackground()
        edgeAppearance.backgroundColor = .clear
        edgeAppearance.shadowColor = .clear
        var edgeTitleAttributes = SettingsNavigationStyle.makeAppearance().titleTextAttributes
        edgeTitleAttributes[.foregroundColor] = UIColor.clear
        edgeAppearance.titleTextAttributes = edgeTitleAttributes
        navigationItem.title = stopName
        navigationItem.standardAppearance = scrolledAppearance
        navigationItem.compactAppearance = scrolledAppearance
        navigationItem.scrollEdgeAppearance = edgeAppearance
        navigationItem.compactScrollEdgeAppearance = edgeAppearance
        navigationController?.navigationBar.tintColor = SettingsStyle.Color.link
    }

    private func observeData() {
        BusTimetableData.shared.timetable.observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] items in
                self?.items = items
                self?.render()
            }).disposed(by: disposeBag)
        BusTimetableData.shared.isLoading.observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] loading in
                self?.isLoading = loading
                self?.render()
            }).disposed(by: disposeBag)
    }

    private func fetchBusTimetable() {
        BusTimetableData.shared.isLoading.accept(true)
        Task {
            let response = try? await Network.shared.client.fetch(query: BusTimetablePageQuery(routeStops: self.routes.map {
                BusRouteStopInput(route: $0, stop: self.stopID)
            }))
            await MainActor.run {
                if let data = response?.data {
                    BusTimetableData.shared.publish(data.bus.flatMap { bus in
                        bus.timetable.map { timetable in
                            BusTimetableItem(route: bus.route.name, weekdays: timetable.weekday, time: timetable.time.toLocalTime())
                        }
                    })
                } else {
                    BusTimetableData.shared.isLoading.accept(false)
                }
            }
        }
    }

    private func render() {
        let tabs = BusDisplayLogic.dayTabs(items: items)
        let now = Foundation.Date()
        let calendar = BusDisplayLogic.serviceCalendar
        let today = BusDisplayLogic.today(
            date: now, tabs: tabs, holidays: BusHolidayCalendar.shared.holidays, calendar: calendar
        )
        let selected = day.flatMap { tabs.contains($0) ? $0 : nil } ?? today
        let entries = BusDisplayLogic.entries(items: items, day: selected, routeFilter: filter, calendar: calendar)
        let isToday = selected == today
        let layout = BusDisplayLogic.layout(
            entries: entries, isToday: isToday,
            nowMinutes: BusDisplayLogic.serviceMinutes(of: now, calendar: calendar), expanded: expanded
        )
        let state: BusTimetableHeaderState
        if isLoading {
            state = .loading
        } else if let filter, !items.contains(where: { $0.route == filter }) {
            state = .noData(route: filter)
        } else if routeNames.count == 1, items.isEmpty, let route = routeNames.first {
            state = .noData(route: route)
        } else if entries.isEmpty {
            state = .noService(dayName: dayTitle(selected))
        } else {
            state = .list(hiddenPastCount: layout.hiddenPastCount)
        }
        if case .list = state {
            sections = layout.groups
        } else {
            sections = []
        }
        showsFold = layout.hiddenPastCount > 0 || (isToday && expanded)
        var content = BusTimetableHeaderContent(
            routeNames: routeNames, stopName: stopName, days: tabs, selectedDay: selected,
            dayCounts: tabs.map {
                BusDisplayLogic.entries(items: items, day: $0, routeFilter: filter, calendar: calendar).count
            },
            filter: filter, state: state
        )
        content.foldExpanded = isToday && expanded
        theme = content.theme
        headerView.configure(content)
        tableView.reloadData()
        resizeSupplementaryViews()
    }

    private func dayTitle(_ day: BusTimetableDay) -> String {
        switch day {
        case .weekdays: return String(localized: "bus.timetable.weekdays")
        case .saturday: return String(localized: "bus.timetable.saturdays")
        case .sunday: return String(localized: "bus.timetable.sundays")
        case .weekends: return String(localized: "bus.timetable.weekends")
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Wide (Duo unfolded): the pane is already clear of the rail, so rows use the full width.
        let wideWidth = view.window?.bounds.width ?? view.bounds.width
        let isWide = DuoLayout.isWide(width: wideWidth, idiom: traitCollection.userInterfaceIdiom)
        if tableView.insetsContentViewsToSafeArea == isWide {
            tableView.insetsContentViewsToSafeArea = !isWide
        }
        resizeSupplementaryViews()
    }

    private func resizeSupplementaryViews() {
        let width = tableView.bounds.width
        guard width > 0 else { return }
        let headerHeight = headerView.fittingHeight(width: width)
        if headerView.frame.size != CGSize(width: width, height: headerHeight) {
            headerView.frame = CGRect(x: 0, y: 0, width: width, height: headerHeight)
            tableView.tableHeaderView = headerView
        }
    }
}

extension BusTimetableVC: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sections.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: BusTimetableHourBlockCell.reuseIdentifier, for: indexPath
        ) as? BusTimetableHourBlockCell else { return UITableViewCell() }
        let isFirst = indexPath.row == 0
        // Android: the first block sits 4 under the fold button, else 16 under the controls; later blocks 12.
        cell.configure(
            sections[indexPath.row], theme: theme, stopID: stopID,
            showsDivider: !isFirst, topGap: isFirst ? (showsFold ? 4 : 16) : 12
        )
        return cell
    }
}
