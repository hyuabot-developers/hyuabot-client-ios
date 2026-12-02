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
    private let loadFailureOverlay = LoadFailureOverlay(sourceScreen: .shuttleTimetable)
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
            let period: String?
            if let date = options.date {
                let formatter = DateFormatter()
                formatter.locale = .current
                formatter.dateFormat = "M/d(E)"
                period = formatter.string(from: date)
            } else {
                period = options.period.map { String(localized: $0) }
            }
            self.header.configure(
                start: String(localized: options.start),
                end: String(localized: options.end),
                period: period,
                isWeekdays: self.pager.currentIndex == 0
            )
            // Query the timetable data
            let (stopID, destinations) = self.resolveStopAndDestination(options: options)
            self.fetchTimetable(options: options, stopID: stopID, destinations: destinations)
        }).disposed(by: disposeBag)
        ShuttleTimetableData.shared.timetable.subscribe(onNext: { timetable in
            ShuttleTimetableData.shared.weekdays.accept(timetable.filter(\.weekday))
            ShuttleTimetableData.shared.weekends.accept(timetable.filter { !$0.weekday })
            ShuttleTimetableData.shared.isLoading.accept(false)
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
        if options.period == nil {
            guard let date = options.date else { return }
            ShuttleTimetableData.shared.isLoading.accept(true)
            Task {
                let periodResponse = try? await Network.shared.client.fetch(query: ShuttleTimetablePeriodQuery(
                    date: ShuttleDisplayLogic.timetableQueryDateString(date)
                ))
                if !Task.isCancelled,
                   let data = periodResponse?.data,
                   let index = defaultTabState.tabIndexForResponse(
                       generation: generation,
                       date: date,
                       holidayType: data.shuttle.holiday?.type
                   ) {
                    selectDayTab(index)
                }
                guard !Task.isCancelled else { return }
                guard let periodData = periodResponse?.data else {
                    // The request failed; this is not the same as a day without a service period.
                    publishFailure(options: options, stopID: stopID, destinations: destinations)
                    return
                }
                guard let period = periodData.shuttle.period?.type else {
                    publishTimetable([])
                    return
                }
                await fetchTimetablePage(options: options, period: period, stopID: stopID, destinations: destinations)
            }
        } else {
            guard let period = resolvedPeriod(options.period) else {
                publishTimetable([])
                return
            }
            ShuttleTimetableData.shared.isLoading.accept(true)
            Task {
                await fetchTimetablePage(options: options, period: period, stopID: stopID, destinations: destinations)
            }
        }
    }

    private func fetchTimetablePage(
        options: ShuttleTimetableOptions,
        period: String,
        stopID: String,
        destinations: [String]
    ) async {
        let timetableResponse = try? await Network.shared.client.fetch(query: ShuttleTimetablePageQuery(
            date: .none,
            period: [period],
            weekdays: [true, false],
            stopID: stopID,
            destination: destinations
        ))
        guard let data = timetableResponse?.data else {
            publishFailure(options: options, stopID: stopID, destinations: destinations)
            return
        }
        publishTimetable(data.shuttle.stops.first?.timetable.order ?? [])
    }

    /// Every request is for a new stop or period, so a failure clears the list and shows the error state
    /// instead of the "no service" message.
    private func publishFailure(options: ShuttleTimetableOptions, stopID: String, destinations: [String]) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            ShuttleTimetableData.shared.timetable.accept([])
            loadFailureOverlay.update(
                visible: true,
                in: view,
                below: header,
                onRetry: { [weak self] in
                    guard let self else { return }
                    loadFailureOverlay.update(visible: false, in: view, onRetry: {})
                    fetchTimetable(options: options, stopID: stopID, destinations: destinations)
                }
            )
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
        let unique = ShuttleDisplayLogic.dedupedTimetable(timetable, isWeekday: \.weekday, time: \.time)
        DispatchQueue.main.async { [weak self] in
            if let self {
                loadFailureOverlay.update(visible: false, in: view, onRetry: {})
            }
            ShuttleTimetableData.shared.timetable.accept(unique)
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
