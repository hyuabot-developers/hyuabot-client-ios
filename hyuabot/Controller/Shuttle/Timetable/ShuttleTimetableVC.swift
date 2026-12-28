//
//  ShuttleTimetableVC.swift
//  hyuabot
//

import Api
import RxRelay
import RxSwift
import UIKit

class ShuttleTimetableVC: UIViewController {
    private let stopID: String.LocalizationValue
    private let destination: String.LocalizationValue
    private let disposeBag = DisposeBag()
    private lazy var weekdaysVC = ShuttleTimetableTabVC(isWeekdays: true, showViaVC: { [weak self] item in self?.openShuttleViaVC(item) })
    private lazy var weekendsVC = ShuttleTimetableTabVC(isWeekdays: false, showViaVC: { [weak self] item in self?.openShuttleViaVC(item) })
    private let header = ShuttleTimetableHeaderView()
    private let pager = ContentView()
    private var lastPagerSize: CGSize = .zero
    private var defaultTabState = ShuttleTimetableDefaultTabState()

    init(stopID: String.LocalizationValue, destination: String.LocalizationValue) {
        self.stopID = stopID
        self.destination = destination
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let now = Date.now
        if let index = defaultTabState.initialTabIndex(date: now) { selectDayTab(index) }
        navigationController?.setNavigationBarHidden(false, animated: false)
        configureNavigationBar()
        ShuttleTimetableData.shared.options.accept(ShuttleTimetableOptions(
            start: stopID,
            end: destination,
            date: now,
            period: nil
        ))
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.shuttleTimetable)
        showCoachMarksIfNeeded()
    }

    private func showCoachMarksIfNeeded() {
        guard CoachMarkManager.shared.shouldShowPage("shuttle.timetable") else { return }
        let isLoaded = !ShuttleTimetableData.shared.weekdays.value.isEmpty
        if isLoaded {
            presentTimetableCoachMarks()
        } else {
            ShuttleTimetableData.shared.weekdays
                .filter { !$0.isEmpty }
                .take(1)
                .observe(on: MainScheduler.instance)
                .subscribe(onNext: { [weak self] _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        self?.presentTimetableCoachMarks()
                    }
                })
                .disposed(by: disposeBag)
        }
    }

    private func presentTimetableCoachMarks() {
        let items: [CoachMarkItem] = [
            CoachMarkItem(
                id: "shuttle.timetable.tabs",
                targetView: header.daySegment,
                title: String(localized: "coach.shuttle.timetable.tabs.title"),
                message: String(localized: "coach.shuttle.timetable.tabs.message")
            ),
            CoachMarkItem(
                id: "shuttle.timetable.row",
                targetView: pager,
                title: String(localized: "coach.shuttle.timetable.row.title"),
                message: String(localized: "coach.shuttle.timetable.row.message")
            ),
            CoachMarkItem(
                id: "shuttle.timetable.filter",
                targetView: header.routeButton,
                title: String(localized: "coach.shuttle.timetable.filter.title"),
                message: String(localized: "coach.shuttle.timetable.filter.message")
            )
        ]
        presentCoachMarks(pageId: "shuttle.timetable", items: items)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        observeSubjects()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // The header grows once the caption ("학기 중 시간표 · 12/7(월)") arrives, which shortens the pager. The pager only
        // re-sizes its pages on width changes, so without this both day tabs kept their old height and the first hour
        // block slid ~18pt up under the day segment.
        if pager.bounds.size != lastPagerSize {
            lastPagerSize = pager.bounds.size
            pager.relayoutPages()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        ShuttleTimetableData.shared.options.accept(nil)
        ShuttleTimetableData.shared.timetable.accept([])
        ShuttleTimetableData.shared.weekdays.accept([])
        ShuttleTimetableData.shared.weekends.accept([])
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.background
        view.addSubview(header)
        view.addSubview(pager)
        pager.pages = [weekdaysVC.view, weekendsVC.view]
        pager.delegate = self
        header.onRouteTap = { [weak self] in self?.openFilterVC() }
        for tab in [weekdaysVC, weekendsVC] {
            tab.onRetry = { [weak self] in self?.retry() }
            tab.onPickDate = { [weak self] in self?.openFilterVC() }
        }
        header.onSelectDay = { [weak self] isWeekdays in
            guard let self else { return }
            self.defaultTabState.markUserSelected()
            self.pager.moveToPage(index: isWeekdays ? 0 : 1)
        }
        header.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.top.equalTo(view.safeAreaLayoutGuide.snp.top)
        }
        pager.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview()
            make.top.equalTo(header.snp.bottom)
            make.bottom.equalToSuperview()
        }
    }

    private func configureNavigationBar() {
        SettingsNavigationStyle.apply(to: self)
    }

    private func observeSubjects() {
        ShuttleTimetableData.shared.options.subscribe(onNext: { [weak self] options in
            guard let self else { return }
            guard let options else { return }
            self.header.configure(
                start: String(localized: options.start),
                end: String(localized: options.end),
                isWeekdays: self.pager.currentIndex == 0
            )
            // Query the timetable data
            let (stopID, destinations) = self.resolveStopAndDestination(options: options)
            self.fetchTimetable(options: options, stopID: stopID, destinations: destinations)
        }).disposed(by: disposeBag)
        ShuttleTimetableData.shared.timetable.subscribe(onNext: { [weak self] timetable in
            // Android dedupe: one trip per day type and time, in service order (trips before 04:00 last).
            let unique = ShuttleDisplayLogic.dedupedTimetableIndices(
                times: timetable.map(\.time), weekdays: timetable.map(\.weekday)
            ).map { timetable[$0] }
            let weekdays = unique.filter(\.weekday)
            let weekends = unique.filter { !$0.weekday }
            ShuttleTimetableData.shared.weekdays.accept(weekdays)
            ShuttleTimetableData.shared.weekends.accept(weekends)
            ShuttleTimetableData.shared.isLoading.accept(false)
            let ready = ShuttleTimetableData.shared.status.value == .ready && !timetable.isEmpty
            self?.header.setCounts(weekdays: ready ? weekdays.count : nil, weekends: ready ? weekends.count : nil)
        }).disposed(by: disposeBag)
        ShuttleTimetableData.shared.weekdays.subscribe(onNext: { [weak self] _ in
            guard let self else { return }
            self.weekdaysVC.reload()
        }).disposed(by: disposeBag)
        ShuttleTimetableData.shared.weekends.subscribe(onNext: { [weak self] _ in
            guard let self else { return }
            self.weekendsVC.reload()
        }).disposed(by: disposeBag)
    }

    private func resolveStopAndDestination(options: ShuttleTimetableOptions) -> (String, [String]) {
        let route = ShuttleDisplayLogic.timetableRoute(start: options.start, end: options.end)
        return (route.stopID, route.destinationKey.map { [$0] } ?? [])
    }

    private func fetchTimetable(options: ShuttleTimetableOptions, stopID: String, destinations: [String]) {
        let generation = defaultTabState.beginRequest()
        header.setCaption(nil)
        header.setCounts(weekdays: nil, weekends: nil)
        ShuttleTimetableData.shared.status.accept(.ready)
        if options.period == nil {
            guard let date = options.date else { return }
            ShuttleTimetableData.shared.isLoading.accept(true)
            Task {
                let periodResponse = try? await Network.shared.client.fetch(query: ShuttleTimetablePeriodQuery(
                    date: ShuttleDisplayLogic.timetableQueryDateString(date)
                ))
                guard let periodData = periodResponse?.data else {
                    finish(generation: generation, status: .failed, caption: nil)
                    return
                }
                if !Task.isCancelled,
                   let data = periodResponse?.data,
                   let index = defaultTabState.tabIndexForResponse(
                       generation: generation,
                       date: date,
                       holidayType: data.shuttle.holiday?.type
                   ) {
                    selectDayTab(index)
                }
                let dateText = ShuttleTimetableTabVC.captionDate(date)
                guard let period = periodData.shuttle.period?.type else {
                    finish(
                        generation: generation, status: .noPeriod(date),
                        caption: String(format: String(localized: "shuttle.c.tt_caption_none"), dateText)
                    )
                    return
                }
                let timetable = await fetchTimetablePage(date: options.date, period: period, stopID: stopID, destinations: destinations)
                let caption = String(
                    format: String(localized: "shuttle.c.tt_caption_date"), Self.periodName(period), dateText
                )
                finish(generation: generation, response: timetable, caption: caption)
            }
        } else {
            guard let period = resolvedPeriod(options.period) else {
                publishTimetable([])
                return
            }
            ShuttleTimetableData.shared.isLoading.accept(true)
            Task {
                let timetable = await fetchTimetablePage(date: options.date, period: period, stopID: stopID, destinations: destinations)
                let caption = String(format: String(localized: "shuttle.c.tt_caption"), Self.periodName(period))
                finish(generation: generation, response: timetable, caption: caption)
            }
        }
    }

    /// Both weekday and weekend rows of one period, so the day tabs switch without another request.
    /// Temporary trips are included for `date` only.
    private func fetchTimetablePage(
        date: Foundation.Date?, period: String, stopID: String, destinations: [String]
    ) async -> ShuttleTimetablePageQuery.Data? {
        let response = try? await Network.shared.client.fetch(query: ShuttleTimetablePageQuery(
            serviceDate: ShuttleDisplayLogic.timetableServiceDateString(selected: date, now: ShuttleDisplayLogic.now),
            period: [period],
            weekdays: [true, false],
            stopID: stopID,
            destination: destinations
        ))
        return response?.data
    }

    private func finish(generation: Int, response: ShuttleTimetablePageQuery.Data?, caption: String) {
        guard let response else {
            finish(generation: generation, status: .failed, caption: nil)
            return
        }
        guard generation == defaultTabState.generation else { return }
        header.setCaption(caption)
        publishTimetable(response.shuttle.stops.first?.timetable.order ?? [])
    }

    /// Failed or no-period: no trips, and the tabs show the matching message instead of the plain empty text.
    private func finish(generation: Int, status: ShuttleTimetableStatus, caption: String?) {
        guard generation == defaultTabState.generation else { return }
        header.setCaption(caption)
        ShuttleTimetableData.shared.status.accept(status)
        publishTimetable([])
    }

    private func retry() {
        guard let options = ShuttleTimetableData.shared.options.value else { return }
        ShuttleTimetableData.shared.options.accept(options)
    }

    /// "학기 중", "방학 중", "계절학기" for the server period type.
    private static func periodName(_ type: String) -> String {
        switch type {
        case "semester": String(localized: "shuttle.period.semester")
        case "vacation": String(localized: "shuttle.period.vacation")
        case "vacation_session": String(localized: "shuttle.period.vacation_session")
        default: type
        }
    }

    private func selectDayTab(_ index: Int) {
        pager.moveToPage(index: index, animated: false)
        header.daySegment.setSelected(index)
    }

    private func resolvedPeriod(_ period: String.LocalizationValue?) -> String? {
        if period == "shuttle.period.semester" {
            return "semester"
        } else if period == "shuttle.period.vacation" {
            return "vacation"
        } else if period == "shuttle.period.vacation_session" {
            return "vacation_session"
        }
        return nil
    }

    private func publishTimetable(_ timetable: [ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order]) {
        DispatchQueue.main.async {
            ShuttleTimetableData.shared.timetable.accept(timetable)
        }
    }

    private func openShuttleViaVC(_ item: ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order) {
        let vc = ShuttleViaVC(item: item)
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom(resolver: { context in
                min(vc.sheetHeight, context.maximumDetentValue)
            })]
            sheet.prefersGrabberVisible = true
        }
        present(vc, animated: true, completion: nil)
    }

    @objc
    private func openFilterVC() {
        AnalyticsManager.logSelect(.shuttleOpenFilter)
        let vc = ShuttleTimetableFilterVC()
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.custom { [weak vc] context in
                guard let vc else { return 0 }
                return min(vc.sheetHeight, context.maximumDetentValue)
            }]
            sheet.prefersGrabberVisible = true
        }
        present(vc, animated: true, completion: nil)
    }
}

extension ShuttleTimetableVC: ContentViewDelegate {
    func didMoveToPage(index: Int) {
        defaultTabState.markUserSelected()
        header.daySegment.setSelected(index)
    }
}
