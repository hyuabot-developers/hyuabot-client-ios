//
//  CafeteriaVC.swift
//  hyuabot
//

import Api
import RxRelay
import RxSwift
import SnapKit
import UIKit

class CafeteriaVC: UIViewController, SettingsStyledScreen, UIScrollViewDelegate {
    private let disposeBag = DisposeBag()
    var selectedMeal: CafeteriaMeal = .breakfast
    var sources: [CafeteriaSource] = []
    var isLoading = false
    private var lastWeekShift = 0
    private var didApplyInitialMealSelection = false
    private var didReceiveExternalMealSelection = false
    var today: Foundation.Date {
        #if DEBUG
            let now = CafeteriaDebugFixture.activeMode == nil ? Foundation.Date.now : CafeteriaDebugFixture.now
            return CafeteriaDisplayLogic.seoulCalendar.startOfDay(for: now)
        #else
            return CafeteriaDisplayLogic.seoulCalendar.startOfDay(for: .now)
        #endif
    }

    var now: Foundation.Date {
        #if DEBUG
            return CafeteriaDebugFixture.activeMode == nil ? .now : CafeteriaDebugFixture.now
        #else
            return .now
        #endif
    }

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let headerBar = CafeteriaHeaderBarView()
    private let weekStrip = CafeteriaWeekStripView()
    private let mealSegment = CafeteriaMealSegmentView()
    private let skeletonList = CafeteriaSkeletonListView()
    private let cardsStack = UIStackView()
    /// Unfolded Duo layout: the restaurant cards that don't fit the left column continue in the right-hand pane.
    private let duoColumn = DuoSecondaryColumnView(spacing: HYUMetrics.Layout.cardGap)
    private var splitWide = false
    private let emptyCard = CafeteriaEmptyCardView()
    private let errorStateView = StateView(sourceScreen: .cafeteria)
    var loadFailed = false
    var loadedDate: String?
    private let footnote = UILabel()
    private let footnoteContainer = UIView()
    private let bottomFade = CafeteriaBottomFadeView()
    let reportFAB = CafeteriaReportFAB()
    private let coachMarkFlow = CafeteriaCoachMarkFlow()
    var fetchTask: Task<Void, Never>?
    var reports: CafeteriaReportService.Reports?
    var reportTask: Task<Void, Never>?
    /// Bumped when a report is sent and when its reply is applied; a fetch spanning either is stale and fetched again.
    var reportGeneration = 0
    /// The day the clock last saw, so staying on screen past midnight fetches the new day's reports.
    var clockDay: Foundation.Date?
    /// Re-renders while visible so opening status, and which rows take reports, follow the clock.
    var clockTimer: Timer?
    /// What the last `render()` showed, so appear and foreground re-render only when status or reports changed.
    var lastRenderedCards: [CafeteriaCardModel]?

    override func viewDidLoad() {
        super.viewDidLoad()
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        navigationItem.title = String(localized: "tabbar.cafeteria")
        let shareItem = UIBarButtonItem(customView: headerBar.shareButton)
        if #available(iOS 26.0, *) { shareItem.hidesSharedBackground = true }
        navigationItem.rightBarButtonItem = shareItem
        setupUI()
        setContentScrollView(scrollView, for: .top)
        bindInteractions()
        applyInitialMealSelectionIfNeeded()
        #if DEBUG
            if let mode = CafeteriaDebugFixture.activeMode {
                CafeteriaData.shared.feedDate.accept(CafeteriaDebugFixture.today)
                isLoading = mode == .loading
                sources = CafeteriaDebugFixture.sources(for: mode)
                reports = CafeteriaDebugFixture.reports(for: mode)
                loadedDate = CafeteriaDebugFixture.today.toLocalDateString()
                CafeteriaData.shared.isLoading.accept(isLoading)
                render()
            }
        #endif
        observeSubjects()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshReportsOnForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if splitWide { render() }
        navigationController?.setNavigationBarHidden(false, animated: animated)
        SettingsNavigationStyle.screenWillAppear(self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if (duoWideRoot != nil) != splitWide { render() }
        // Right column starts at the top of the content, not beside the left column's pickers.
        duoColumn.setTopInset(scrollView.adjustedContentInset.top + 8)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        releaseDuoSecondary(duoColumn)
        SettingsNavigationStyle.screenWillDisappear(self)
        stopClock()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.userInterfaceStyle != previousTraitCollection?.userInterfaceStyle {
            tabBarController?.setNeedsStatusBarAppearanceUpdate()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.cafeteria)
        renderIfCardsChanged()
        refreshReports()
        startClock()
        showCoachMarksIfNeeded()
        presentPendingInfoCoachMarkIfPossible()
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.background
        view.accessibilityIdentifier = "cafeteria.root"
        scrollView.accessibilityIdentifier = "cafeteria.scroll"
        scrollView.alwaysBounceVertical = true
        scrollView.delegate = self
        scrollView.contentInsetAdjustmentBehavior = .automatic
        scrollView.showsVerticalScrollIndicator = false
        contentStack.axis = .vertical
        contentStack.alignment = .fill
        cardsStack.axis = .vertical
        cardsStack.spacing = HYUMetrics.Layout.cardGap
        skeletonList.isHidden = true
        emptyCard.isHidden = true
        errorStateView.isHidden = true
        errorStateView.apply(.error(onRetry: { [weak self] in self?.retryLoad() }))
        footnote.numberOfLines = 0
        footnote.attributedText = SettingsStyle.attributedText(
            String(localized: "cafeteria.footnote"), font: SettingsStyle.font(12),
            color: SettingsStyle.Color.commuterFaint, lineHeight: 16
        )
        footnoteContainer.addSubview(footnote)
        footnote.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)) }
        [headerBar, weekStrip, mealSegment, skeletonList, cardsStack, emptyCard, errorStateView, footnoteContainer]
            .forEach(contentStack.addArrangedSubview)
        contentStack.setCustomSpacing(HYUMetrics.Layout.titleToControl, after: headerBar)
        contentStack.setCustomSpacing(HYUMetrics.Layout.controlToContent, after: weekStrip)
        contentStack.setCustomSpacing(HYUMetrics.Layout.controlToContent, after: mealSegment)
        contentStack.setCustomSpacing(HYUMetrics.Layout.cardGap, after: skeletonList)
        contentStack.setCustomSpacing(HYUMetrics.Layout.contentToFootnote, after: cardsStack)
        contentStack.setCustomSpacing(HYUMetrics.Layout.cardGap, after: emptyCard)
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)
        view.addSubview(bottomFade)
        view.addSubview(reportFAB)
        reportFAB.onTap = { [weak self] in self?.reportFABTapped() }
        // Lets the footnote scroll clear of the report button.
        scrollView.contentInset.bottom = RefreshFAB.contentClearance - HYUMetrics.Layout.screenBottom
        reportFAB.snp.makeConstraints {
            $0.trailing.equalTo(view.safeAreaLayoutGuide).inset(RefreshFAB.margin)
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(RefreshFAB.margin)
        }
        scrollView.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            // Horizontal safe-area is 0 on phones; in the Duo wide layout it carries the rail / detail pane.
            $0.leading.trailing.equalTo(view.safeAreaLayoutGuide)
        }
        contentStack.snp.makeConstraints { make in
            make.top.equalTo(scrollView.contentLayoutGuide).offset(8)
            make.bottom.equalTo(scrollView.contentLayoutGuide).offset(-HYUMetrics.Layout.screenBottom)
            make.leading.trailing.equalTo(scrollView.frameLayoutGuide).inset(16)
        }
        bottomFade.snp.makeConstraints { make in
            make.bottom.equalToSuperview()
            make.leading.trailing.equalTo(view.safeAreaLayoutGuide)
            make.height.equalTo(120)
        }
    }

    private func bindInteractions() {
        headerBar.onMonthTap = { [weak self] in self?.presentDatePicker() }
        headerBar.onTodayTap = { [weak self] in self?.selectToday() }
        headerBar.onShareTap = { [weak self] in self?.share() }
        weekStrip.onSelectDate = { [weak self] date in self?.selectDate(date) }
        weekStrip.onShiftWeek = { [weak self] direction in self?.shiftWeek(direction) }
        mealSegment.onSelect = { [weak self] meal in
            self?.selectedMeal = meal
            self?.render()
        }
    }

    private func observeSubjects() {
        CafeteriaData.shared.feedDate.subscribe(onNext: { [weak self] feedDate in
            guard let self else { return }
            #if DEBUG
                if CafeteriaDebugFixture.activeMode != nil {
                    render(); return
                }
            #endif
            CafeteriaData.shared.isLoading.accept(true)
            loadMenus(for: feedDate, cachePolicy: .cacheFirst)
            refreshReports()
        }).disposed(by: disposeBag)
        CafeteriaData.shared.isLoading.observe(on: MainScheduler.instance).subscribe(onNext: { [weak self] loading in
            guard let self else { return }
            isLoading = loading
            render()
        }).disposed(by: disposeBag)
    }

    // swiftlint:disable:next function_body_length
    func render() {
        let selectedDate = CafeteriaData.shared.feedDate.value
        let isToday = CafeteriaDisplayLogic.seoulCalendar.isDate(selectedDate, inSameDayAs: today)
        let cards = currentCards()
        lastRenderedCards = cards
        headerBar.configure(
            campusName: String(localized: campusID == 1 ? "campus.seoul" : "campus.erica"),
            monthText: formatted(selectedDate, template: "yMMMM"),
            monthAccessibilityLabel: String(
                format: String(localized: "cafeteria.month.a11y.format"),
                formatted(selectedDate, template: "MMMMdE")
            ),
            showsToday: !isToday,
            shareEnabled: !isLoading && !cards.isEmpty,
            shareAccessibilityLabel: String(
                format: String(localized: "cafeteria.share.a11y.format"),
                formatted(selectedDate, template: "MMMMdE"),
                selectedMeal.title
            )
        )
        let days = CafeteriaDisplayLogic.weekDays(selected: selectedDate, today: today)
        if let first = days.first?.date, let last = days.last?.date {
            weekStrip.configure(
                days: days,
                accessibilityLabel: String(
                    format: String(localized: "cafeteria.week.a11y.format"),
                    formatted(first, template: "MMMMd"),
                    formatted(
                        last,
                        template: "MMMMd"
                    )
                ),
                slideDirection: lastWeekShift
            )
        }
        lastWeekShift = 0
        mealSegment.configure(selected: selectedMeal)
        skeletonList.isHidden = !isLoading
        skeletonList.setAnimating(isLoading)
        cardsStack.isHidden = isLoading || cards.isEmpty
        let showsError = !isLoading && loadFailed
        emptyCard.isHidden = isLoading || showsError || !cards.isEmpty
        errorStateView.isHidden = !showsError
        footnoteContainer.isHidden = isLoading || cards.isEmpty
        cardsStack.arrangedSubviews.forEach { cardsStack.removeArrangedSubview($0); $0.removeFromSuperview() }
        duoColumn.stack.arrangedSubviews.forEach { duoColumn.stack.removeArrangedSubview($0); $0.removeFromSuperview() }
        splitWide = syncDuoSecondary(duoColumn)
        if !isLoading, !cards.isEmpty {
            // Balance the two columns; the left one already holds the date and meal pickers (~2.2 cards of height).
            // Order-preserving: fill the left column first, then the rest continue on the right.
            let weights = cards.map { 0.6 + Double(max(1, $0.rows.count)) }
            let half = (2.2 + weights.reduce(0, +)) / 2
            var leftWeight = 2.2
            var spilled = false
            for (card, weight) in zip(cards, weights) {
                let view = CafeteriaMenuCardView()
                view.configure(card)
                view.onInfoTap = { [weak self] id in self?.openCafeteriaInfoVC(cafeteriaID: id) }
                view.onReport = { [weak self] target, kind, withdraw in self?.sendReport(kind, for: target, withdraw: withdraw) }
                if splitWide, !cardsStack.arrangedSubviews.isEmpty, spilled || leftWeight + weight / 2 > half {
                    spilled = true
                    duoColumn.stack.addArrangedSubview(view)
                } else {
                    cardsStack.addArrangedSubview(view)
                    leftWeight += weight
                }
            }
        } else if !isLoading, !showsError {
            configureEmpty(date: selectedDate, isToday: isToday)
        }
        updateReportFAB()
        presentPendingInfoCoachMarkIfPossible()
    }

    private func openCafeteriaInfoVC(cafeteriaID: Int) {
        let vc = CafeteriaInfoVC(cafeteriaID: cafeteriaID)
        vc.onOpenMap = { [weak self] in (self?.tabBarController as? RootVC)?.openCampus(.map, animated: true) }
        vc.configureSheetPresentation()
        dismissActiveCoachMarks()
        presentOrShowDuoDetail(vc)
    }

    #if DEBUG
        func presentDebugInfo(cafeteriaID: Int) {
            openCafeteriaInfoVC(cafeteriaID: cafeteriaID)
        }
    #endif

    func scrollToMealTab(_ index: Int, animated: Bool = true) {
        selectedMeal = CafeteriaMeal(rawValue: index) ?? .breakfast
        render()
    }

    func showMeal(date: Foundation.Date, mealIndex: Int) {
        didReceiveExternalMealSelection = true
        didApplyInitialMealSelection = true
        loadViewIfNeeded()
        selectedMeal = CafeteriaMeal(rawValue: mealIndex) ?? .breakfast
        CafeteriaData.shared.feedDate.accept(date)
    }

    func applyInitialMealSelectionIfNeeded() {
        guard !didApplyInitialMealSelection, !didReceiveExternalMealSelection else { return }
        didApplyInitialMealSelection = true
        let selection = CafeteriaData.automaticMealSelection(at: now)
        selectedMeal = CafeteriaMeal(rawValue: selection.mealIndex) ?? .breakfast
        let current = CafeteriaData.shared.feedDate.value
        if !CafeteriaDisplayLogic.seoulCalendar.isDate(current, inSameDayAs: selection.date) {
            CafeteriaData.shared.feedDate.accept(selection.date)
        } else {
            render()
        }
    }
}

extension CafeteriaVC {
    private func selectDate(_ date: Foundation.Date) {
        AnalyticsManager.logSelect(.cafeteriaDateChanged, type: .dateControl)
        selectedMeal = CafeteriaMeal(rawValue: CafeteriaData.automaticMealSelection(at: now).mealIndex) ?? .breakfast
        CafeteriaData.shared.feedDate.accept(date)
    }

    private func shiftWeek(_ direction: Int) {
        AnalyticsManager.logSelect(direction < 0 ? .cafeteriaPreviousDate : .cafeteriaNextDate, type: .dateControl)
        let current = CafeteriaData.shared.feedDate.value
        guard let date = CafeteriaDisplayLogic.seoulCalendar.date(byAdding: .day, value: direction * 7, to: current) else { return }
        lastWeekShift = direction
        selectedMeal = CafeteriaMeal(rawValue: CafeteriaData.automaticMealSelection(at: now).mealIndex) ?? .breakfast
        CafeteriaData.shared.feedDate.accept(date)
    }

    private func selectToday() {
        AnalyticsManager.logSelect(.cafeteriaDateChanged, type: .dateControl)
        let current = CafeteriaData.shared.feedDate.value
        if !CafeteriaDisplayLogic.seoulCalendar.isDate(current, equalTo: today, toGranularity: .weekOfYear) {
            lastWeekShift = current > today ? -1 : 1
        }
        selectedMeal = CafeteriaMeal(rawValue: CafeteriaData.automaticMealSelection(at: now).mealIndex) ?? .breakfast
        CafeteriaData.shared.feedDate.accept(today)
    }

    private func presentDatePicker() {
        let date = CafeteriaData.shared.feedDate.value
        let picker = CafeteriaDatePickerVC(selectedDate: date) { [weak self] date in
            guard let self else { return }
            AnalyticsManager.logSelect(.cafeteriaDateChanged, type: .dateControl)
            selectedMeal = CafeteriaMeal(rawValue: CafeteriaData.automaticMealSelection(at: now).mealIndex) ?? .breakfast
            CafeteriaData.shared.feedDate.accept(date)
        }
        presentOrShowDuoDetail(picker)
    }

    private func share() {
        let date = CafeteriaData.shared.feedDate.value
        guard let text = CafeteriaDisplayLogic.shareText(
            sources: sources,
            meal: selectedMeal,
            date: date
        ) else { return }
        AnalyticsManager.logSelect(.cafeteriaShareButton, type: .button)
        let activity = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = headerBar.shareButton
        present(activity, animated: true)
    }

    private func formatted(_ date: Foundation.Date, template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.timeZone = CafeteriaDisplayLogic.seoulCalendar.timeZone
        formatter.dateFormat = DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: .current)
        return formatter.string(from: date)
    }

    private func showCoachMarksIfNeeded() {
        #if DEBUG
            guard CafeteriaDebugFixture.activeMode == nil else { return }
        #endif
        guard CoachMarkManager.shared.shouldShowPage("cafeteria") else { return }
        coachMarkFlow.presentFirstStage(on: self, items: [
            CoachMarkItem(
                id: "cafeteria.date",
                targetView: weekStrip,
                title: String(localized: "coach.cafeteria.date.title"),
                message: String(localized: "coach.cafeteria.date.message")
            ),
            CoachMarkItem(
                id: "cafeteria.tabs",
                targetView: mealSegment,
                title: String(localized: "coach.cafeteria.tabs.title"),
                message: String(localized: "coach.cafeteria.tabs.message")
            )
        ]) { [weak self] in self?.showInfoCoachMarkWhenReady() }
    }

    private func showInfoCoachMarkWhenReady() {
        #if DEBUG
            guard CafeteriaDebugFixture.activeMode == nil else { return }
        #endif
        presentPendingInfoCoachMarkIfPossible()
    }

    func presentPendingInfoCoachMarkIfPossible() {
        guard coachMarkFlow.isInfoPending, view.window != nil, !cardsStack.isHidden,
              let card = cardsStack.arrangedSubviews.first as? CafeteriaMenuCardView else { return }
        coachMarkFlow.presentPendingInfo(on: self, items: [
            CoachMarkItem(
                id: "cafeteria.header.info",
                targetViewProvider: { card.infoButton },
                title: String(localized: "coach.cafeteria.header.info.title"),
                message: String(localized: "coach.cafeteria.header.info.message")
            )
        ])
    }
}

extension CafeteriaVC {
    private func retryLoad() {
        loadFailed = false
        CafeteriaData.shared.feedDate.accept(CafeteriaData.shared.feedDate.value)
    }

    private func configureEmpty(date: Foundation.Date, isToday: Bool) {
        let counts = CafeteriaDisplayLogic.counts(from: sources)
        let state = CafeteriaDisplayLogic.emptyState(selected: selectedMeal, counts: counts) ?? .noMenusForDay
        switch state {
        case .noMenusForDay:
            emptyCard.configure(
                title: String(localized: "cafeteria.empty.day.title"),
                message: String(format: String(localized: "cafeteria.empty.day.message.format"), formatted(date, template: "MMMMdE")),
                actionTitle: String(localized: "cafeteria.empty.day.action")
            )
            emptyCard.onAction = { [weak self] in
                guard let next = CafeteriaDisplayLogic.seoulCalendar.date(byAdding: .day, value: 1, to: date) else { return }
                AnalyticsManager.logSelect(.cafeteriaNextDate, type: .dateControl)
                CafeteriaData.shared.feedDate.accept(next)
            }
        case let .noMenusForMeal(alternative):
            emptyCard.configure(
                title: String(format: String(localized: "cafeteria.empty.meal.title.format"), selectedMeal.title),
                message: String(format: String(localized: "cafeteria.empty.meal.message.format"), selectedMeal.title),
                actionTitle: String(format: String(localized: "cafeteria.empty.meal.action.format"), alternative.title)
            )
            emptyCard.onAction = { [weak self] in self?.selectedMeal = alternative; self?.render() }
        }
    }
}
