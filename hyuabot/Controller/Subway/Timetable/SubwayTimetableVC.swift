//
//  SubwayTimetableVC.swift
//  hyuabot
//

import Api
import SnapKit
import UIKit

class SubwayTimetableVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    let line: SubwayLine
    let heading: SubwayHeadingEnum
    let merged: Bool
    var now: Foundation.Date
    var today: SubwayDayType
    var day: SubwayDayType
    var expanded = false
    private var isLoading = true
    private var isFailed = false
    var weekdays: [SubwayTimetableDeparture] = []
    var weekends: [SubwayTimetableDeparture] = []
    private var layout = SubwayTimetableLayout(hiddenPastCount: 0, groups: [])
    private var lastTableWidth: CGFloat = 0
    /// Minutes behind the timetable per train number, from the realtime arrivals (today's trains only).
    var delays: [String: Int] = [:]
    var delayTimer: Timer?
    private let tableView = UITableView(frame: .zero, style: .grouped)
    private let header = SubwayTimetableHeaderView()
    private let footer = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 40))

    init(line: SubwayLine, heading: SubwayHeadingEnum) {
        self.line = line
        self.heading = heading
        merged = SubwayDisplayLogic.isMerged(line: line, heading: heading)
        #if DEBUG
            let fixtureActive = SubwayDebugFixture.activeMode != nil
            now = fixtureActive ? SubwayDebugFixture.now : .now
            today = fixtureActive ? SubwayDebugFixture.dayType : SubwayDayType.serviceDay(.now)
        #else
            now = .now
            today = SubwayDayType.serviceDay(.now)
        #endif
        day = today
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupCallbacks()
        // Show the skeleton header and the disabled day segment while the first fetch is in flight.
        render()
        fetchSubwayTimetable()
        // The minute grid's column count depends on the text size, so rebuild the blocks when it changes.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: Self, _: UITraitCollection) in
            controller.render()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.subwayTimetable)
        startDelayRefresh()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        delayTimer?.invalidate()
        delayTimer = nil
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.tintColor = SettingsStyle.Android.lineInk(line)
        configureNavigationBar()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Wide (Duo unfolded): the pane is already clear of the rail, so rows use the full width.
        let wideWidth = view.window?.bounds.width ?? view.bounds.width
        let isWide = DuoLayout.isWide(width: wideWidth, idiom: traitCollection.userInterfaceIdiom)
        if tableView.insetsContentViewsToSafeArea == isWide {
            tableView.insetsContentViewsToSafeArea = !isWide
            lastTableWidth = 0
        }
        guard tableView.bounds.width > 0, tableView.bounds.width != lastTableWidth else { return }
        resizeTableSupplementaryViews()
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.background
        navigationItem.title = nil
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.sectionHeaderTopPadding = 0
        tableView.showsVerticalScrollIndicator = false
        tableView.contentInsetAdjustmentBehavior = .automatic
        tableView.estimatedRowHeight = 76
        tableView.rowHeight = UITableView.automaticDimension
        tableView.sectionHeaderHeight = 0
        tableView.sectionFooterHeight = 0
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(SubwayTimetableHourBlockCell.self, forCellReuseIdentifier: SubwayTimetableHourBlockCell.reuseIdentifier)
        tableView.tableHeaderView = header
        // Android: 40 bottom padding (plus the navigation bar, which the inset already covers).
        tableView.tableFooterView = footer
        // Title + day segment stay pinned (as in the shuttle timetable); the hour blocks scroll below them.
        view.addSubview(header.pinnedView)
        header.pinnedView.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview()
            $0.top.equalTo(view.safeAreaLayoutGuide.snp.top)
        }
        view.addSubview(tableView)
        tableView.snp.makeConstraints {
            $0.top.equalTo(header.pinnedView.snp.bottom)
            $0.leading.trailing.bottom.equalToSuperview()
        }
    }

    private func configureNavigationBar() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.shadowColor = .clear
        appearance.backButtonAppearance.normal.titleTextAttributes = [
            .font: SettingsStyle.font(17), .foregroundColor: SettingsStyle.Android.lineInk(line)
        ]
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        navigationItem.compactAppearance = appearance
    }

    private func setupCallbacks() {
        header.onSelectDay = { [weak self] selectedDay in
            guard let self else { return }
            day = selectedDay
            expanded = false
            render()
        }
        header.onExpand = { [weak self] in
            self?.expanded = true
            self?.render()
        }
        header.onRetry = { [weak self] in
            guard let self else { return }
            isFailed = false
            isLoading = true
            render()
            fetchSubwayTimetable()
        }
    }

    private func fetchSubwayTimetable() {
        #if DEBUG
            if let mode = SubwayDebugFixture.activeMode {
                if mode == .error {
                    isLoading = false
                    isFailed = true
                } else if mode != .loading {
                    weekdays = fixtureDepartures(day: .weekdays)
                    weekends = fixtureDepartures(day: .weekends)
                    isLoading = false
                }
                render()
                return
            }
        #endif
        let station = line == .line4 ? "K449" : "K251"
        let direction = heading == .up ? "up" : "down"
        Task {
            async let primary = fetchTimetable(station: station, direction: direction)
            async let suin = merged ? fetchTimetable(station: "K251", direction: "down") : .some([])
            let (primaryResult, suinResult) = await (primary, suin)
            await MainActor.run {
                isLoading = false
                guard let primaryRows = primaryResult, let suinRows = suinResult else {
                    // Android SubwayTimetableLoad.Failed: the error block with a retry.
                    isFailed = true
                    render()
                    return
                }
                isFailed = false
                weekdays = self.departures(primaryRows, suinRows: suinRows, day: .weekdays)
                weekends = self.departures(primaryRows, suinRows: suinRows, day: .weekends)
                render()
            }
        }
    }

    private func fetchTimetable(
        station: String,
        direction: String
    ) async -> [SubwayTimetablePageQuery.Data.Subway.Timetable]? {
        let response = try? await Network.shared.client.fetch(
            query: SubwayTimetablePageQuery(
                station: station,
                direction: [direction],
                language: LanguageManager.shared.apiLanguageTag
            ),
            cachePolicy: .networkOnly
        )
        guard let data = response?.data else { return nil }
        return data.subway.first?.timetable ?? []
    }

    private func departures(
        _ rows: [SubwayTimetablePageQuery.Data.Subway.Timetable],
        suinRows: [SubwayTimetablePageQuery.Data.Subway.Timetable],
        day: SubwayDayType
    ) -> [SubwayTimetableDeparture] {
        // Tag the rows with the page's own line: the next-train cell takes its colour from it.
        let line4 = SubwayDisplayLogic.departures(
            withTrainNumbers: rows.filter { $0.weekday == day.apiValue }.map {
                SubwayTimetableInput(time: $0.time, terminalName: $0.terminal.name, trainNumber: $0.trainNumber)
            },
            line: line
        )
        guard merged else { return line4 }
        let suin = SubwayDisplayLogic.departures(
            withTrainNumbers: suinRows.filter { $0.weekday == day.apiValue }.map {
                SubwayTimetableInput(time: $0.time, terminalName: $0.terminal.name, trainNumber: $0.trainNumber)
            },
            line: .suin
        )
        return SubwayDisplayLogic.merged([line4, suin])
    }

    #if DEBUG
        private func fixtureDepartures(day: SubwayDayType) -> [SubwayTimetableDeparture] {
            let primary = SubwayDebugFixture.departures(line: line, heading: heading, day: day)
            guard merged else { return tagged(primary) }
            let suin = SubwayDebugFixture.departures(line: .suin, heading: .down, day: day)
            return tagged(SubwayDisplayLogic.merged([primary, suin]))
        }
    #endif

    func render() {
        let list = day == .weekdays ? weekdays : weekends
        layout = SubwayDisplayLogic.timetableLayout(
            list,
            nowMinutes: day == today ? SubwayDisplayLogic.nowMinutes(now) : nil,
            expanded: expanded,
            merged: merged,
            delays: delays
        )
        header.configure(
            line: line, heading: heading, day: day, isLoading: isLoading, isFailed: isFailed,
            hiddenPastCount: layout.hiddenPastCount
        )
        tableView.accessibilityLabel = String(
            format: String(localized: "subway.c.timetable_grid_a11y"),
            merged ? String(localized: "subway.line.name.line4.suin") : SubwayDisplayLogic.routeLine(line).name,
            SubwayDisplayLogic.title(line: line, heading: heading),
            String(localized: day == .weekdays ? "subway.timetable.weekdays" : "subway.timetable.weekends.holidays")
        )
        resizeTableSupplementaryViews()
        tableView.reloadData()
    }

    private func resizeTableSupplementaryViews() {
        let width = tableView.bounds.width
        guard width > 0 else { return }
        lastTableWidth = width
        header.frame = CGRect(x: 0, y: 0, width: width, height: header.fittingHeight(width: width))
        footer.frame = CGRect(x: 0, y: 0, width: width, height: 40)
        tableView.tableHeaderView = header
        tableView.tableFooterView = footer
    }

    func numberOfSections(in tableView: UITableView) -> Int { 1 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        isLoading || isFailed ? 0 : layout.groups.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: SubwayTimetableHourBlockCell.reuseIdentifier,
            for: indexPath
        ) as? SubwayTimetableHourBlockCell else { return UITableViewCell() }
        cell.configure(layout.groups[indexPath.row], showsDivider: indexPath.row > 0, merged: merged)
        return cell
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat { .leastNonzeroMagnitude }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? { nil }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat { .leastNonzeroMagnitude }

    func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? { nil }

}
