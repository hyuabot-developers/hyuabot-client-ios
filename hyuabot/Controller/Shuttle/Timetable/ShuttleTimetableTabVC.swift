//
//  ShuttleTimetableTabVC.swift
//  hyuabot
//
//  One day tab of the full timetable (Android ShuttleTimetableScreen.kt): the "지난 셔틀 %d회 보기 / 접기" fold on
//  today's tab, then one hour block per hour with a grid of minute chips. Loading, failed and no-period states
//  share the list.
//

import Api
import RxRelay
import RxSwift
import UIKit

class ShuttleTimetableTabVC: UIViewController {
    private let isWeekdays: Bool
    private let showViaVC: @MainActor (ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order) -> Void
    private let disposeBag = DisposeBag()
    /// Retry after a failed load, and "다른 날짜 고르기" in the no-period state.
    var onRetry: (() -> Void)?
    var onPickDate: (() -> Void)?
    private var showsSkeleton = false
    private var showsPastRows = false
    private var pastCount = 0
    private var items: [ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order] = []
    private var blocks: [ShuttleTimetableHourModel] = []
    private var projection = ShuttleDisplayLogic.timetableProjection(
        departureMinutes: [],
        nowMinutes: nil,
        scrollNowMinutes: 0,
        showsPastRows: false
    )

    private lazy var shuttleTimetableTableView: UITableView = .init(frame: .zero, style: .grouped).then {
        $0.backgroundColor = SettingsStyle.Color.background
        $0.separatorStyle = .none
        $0.contentInset.bottom = 20
        $0.delegate = self
        $0.dataSource = self
        $0.sectionHeaderTopPadding = 0
        $0.sectionHeaderHeight = 0
        $0.sectionFooterHeight = 0
        $0.estimatedSectionHeaderHeight = 0
        $0.estimatedSectionFooterHeight = 0
        $0.showsVerticalScrollIndicator = false
        $0.register(ShuttleTimetableHourBlockCell.self, forCellReuseIdentifier: ShuttleTimetableHourBlockCell.reuseIdentifier)
        $0.register(ShuttleTimetableEmptyCellView.self, forCellReuseIdentifier: ShuttleTimetableEmptyCellView.reuseIdentifier)
        $0.register(ShuttleTimetableSkeletonCellView.self, forCellReuseIdentifier: ShuttleTimetableSkeletonCellView.reuseIdentifier)
    }

    init(
        isWeekdays: Bool,
        showViaVC: @escaping @MainActor (ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order) -> Void
    ) {
        self.isWeekdays = isWeekdays
        self.showViaVC = showViaVC
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        observeSubjects()
        // Hour blocks pick their chip column count from the text size when configured.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (viewController: Self, _: UITraitCollection) in
            viewController.shuttleTimetableTableView.reloadData()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Wide (Duo unfolded): the rail is the only right-hand chrome, so cells use the full pane width.
        // On the cover display the system strip needs the safe-area inset.
        let width = view.window?.bounds.width ?? view.bounds.width
        let wide = DuoLayout.isWide(width: width, idiom: traitCollection.userInterfaceIdiom)
        if shuttleTimetableTableView.insetsContentViewsToSafeArea == wide {
            shuttleTimetableTableView.insetsContentViewsToSafeArea = !wide
        }
        if let header = shuttleTimetableTableView.tableHeaderView,
           header.frame.width != shuttleTimetableTableView.bounds.width {
            updateFoldStrip()
        }
    }

    private func setupUI() {
        view.addSubview(shuttleTimetableTableView)
        shuttleTimetableTableView.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    var firstVisibleCell: UIView? {
        shuttleTimetableTableView.visibleCells.first
    }

    private var showsFold: Bool {
        !showsSkeleton && pastCount > 0 && pastCount < items.count
    }

    private func rebuildProjection() {
        items = isWeekdays ? ShuttleTimetableData.shared.weekdays.value : ShuttleTimetableData.shared.weekends.value
        let now = ShuttleDisplayLogic.now
        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let nowService = ShuttleDisplayLogic.serviceMinutes(hour: comps.hour ?? 0, minute: comps.minute ?? 0)
        let selectedDate = ShuttleTimetableData.shared.options.value?.date
        let nowMinutes = ShuttleDisplayLogic.isServiceDayMatch(
            isWeekdays: isWeekdays,
            selectedDate: selectedDate,
            now: now,
            calendar: .current
        ) ? nowService : nil
        let departures = items.map { ShuttleDisplayLogic.serviceMinutes(time: $0.time) ?? Int.max }
        projection = ShuttleDisplayLogic.timetableProjection(
            departureMinutes: departures,
            nowMinutes: nowMinutes,
            scrollNowMinutes: nowService,
            showsPastRows: showsPastRows
        )
        pastCount = projection.states.prefix(while: { $0 == .past }).count
        let options = ShuttleTimetableData.shared.options.value
        let route = options.map { ShuttleDisplayLogic.timetableRoute(start: $0.start, end: $0.end) }
        blocks = projection.sections.map { section in
            let chips = section.itemIndices.map { index -> ShuttleTimetableChipModel in
                let item = items[index]
                let clock = ShuttleDisplayLogic.clock(time: item.time) ?? String(item.time.prefix(5))
                return ShuttleTimetableChipModel(
                    itemIndex: index,
                    clock: clock,
                    minute: String(clock.suffix(2)),
                    chip: ShuttleDisplayLogic.timetableChip(
                        stopID: route?.stopID ?? "",
                        destinationKey: route?.destinationKey,
                        routeTag: item.route.tag,
                        routeName: item.route.name
                    ),
                    state: projection.states[index],
                    isTemporary: item.temporary
                )
            }
            let firstMinutes = section.itemIndices.first.map { departures[$0] } ?? 0
            return ShuttleTimetableHourModel(
                hour: section.hour,
                afterMidnight: firstMinutes >= 24 * 60 && firstMinutes != Int.max,
                chips: chips
            )
        }
        updateFoldStrip()
    }

    /// Android BusFoldButton: centred, 8 above, at least 44 high, titleSmall primary with a 14 chevron.
    private func updateFoldStrip() {
        guard showsFold else {
            shuttleTimetableTableView.tableHeaderView = nil
            return
        }
        let width = shuttleTimetableTableView.bounds.width > 0 ? shuttleTimetableTableView.bounds.width : view.bounds.width
        let container = UIView(frame: CGRect(x: 0, y: 0, width: width, height: 46))
        let expanded = showsPastRows
        let title = expanded
            ? String(localized: "shuttle.c.tt_fold_hide")
            : String(format: String(localized: "shuttle.c.tt_fold_show"), pastCount)
        let button = UIButton(type: .system).then {
            var config = UIButton.Configuration.plain()
            config.image = UIImage(systemName: expanded ? "chevron.up" : "chevron.down")?.applyingSymbolConfiguration(
                UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
            )
            config.imagePlacement = .trailing
            config.imagePadding = 4
            config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)
            config.baseForegroundColor = SettingsStyle.Color.link
            config.background.cornerRadius = 22
            config.attributedTitle = AttributedString(SettingsStyle.attributedText(
                title, font: SettingsStyle.font(15, bold: true), color: SettingsStyle.Color.link, lineHeight: 20
            ))
            $0.configuration = config
            $0.accessibilityIdentifier = "shuttle.timetable.fold"
            $0.addTarget(self, action: #selector(toggleFold), for: .touchUpInside)
        }
        container.addSubview(button)
        button.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(2)
            // Table headers span the full width; centre on the part clear of the cover display's system strip.
            make.centerX.equalTo(container.safeAreaLayoutGuide)
            make.height.equalTo(44)
        }
        shuttleTimetableTableView.tableHeaderView = container
    }

    @objc
    private func toggleFold() {
        showsPastRows.toggle()
        rebuildProjection()
        shuttleTimetableTableView.reloadData()
    }

    func reload() {
        rebuildProjection()
        // Android doesn't auto-scroll: past hours are folded, so the list already opens on the current hour
        // with the "지난 셔틀 N회 보기" button visible above it.
        shuttleTimetableTableView.reloadData()
    }

    private func observeSubjects() {
        ShuttleTimetableData.shared.options
            .subscribe(onNext: { [weak self] _ in self?.showsPastRows = false })
            .disposed(by: disposeBag)
        ShuttleTimetableData.shared.status
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] _ in self?.shuttleTimetableTableView.reloadData() })
            .disposed(by: disposeBag)
        ShuttleTimetableData.shared.isLoading
            .distinctUntilChanged()
            .observe(on: MainScheduler.instance)
            .subscribe(onNext: { [weak self] loading in
                guard let self else { return }
                var isLoading = loading
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-UIDebugForceLoading") { isLoading = true }
                #endif
                if isLoading {
                    showsPastRows = false
                }
                showsSkeleton = isLoading
                reload()
            })
            .disposed(by: disposeBag)
    }

    private func messageContent() -> StateContent {
        switch ShuttleTimetableData.shared.status.value {
        case .failed:
            return StateContent(
                kind: .error,
                message: String(localized: "shuttle.c.error_body"),
                action: StateAction(title: String(localized: "shuttle.c.retry")) { [weak self] in self?.onRetry?() },
                customTitle: String(localized: "shuttle.c.tt_error_title"),
                illustration: .error
            )
        case let .noPeriod(date):
            return .empty(
                title: String(format: String(localized: "shuttle.c.tt_no_period_title"), Self.captionDate(date)),
                message: String(localized: "shuttle.c.tt_no_period_body"),
                action: StateAction(title: String(localized: "shuttle.c.tt_no_period_action")) { [weak self] in
                    self?.onPickDate?()
                }
            )
        case .ready:
            return .empty(message: String(localized: "shuttle.timetable.empty"), illustration: .empty)
        }
    }

    /// "12/6(일)" in the app language, as in the caption.
    static func captionDate(_ date: Foundation.Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "M/d(E)"
        return formatter.string(from: date)
    }
}

extension ShuttleTimetableTabVC: UITableViewDelegate, UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if showsSkeleton {
            return 8
        }
        return blocks.isEmpty ? 1 : blocks.count
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        .leastNonzeroMagnitude
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        UIView()
    }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        .leastNonzeroMagnitude
    }

    func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        UIView()
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if showsSkeleton {
            return tableView.dequeueReusableCell(withIdentifier: ShuttleTimetableSkeletonCellView.reuseIdentifier, for: indexPath)
        }
        guard blocks.indices.contains(indexPath.row),
              let cell = tableView.dequeueReusableCell(
                  withIdentifier: ShuttleTimetableHourBlockCell.reuseIdentifier, for: indexPath
              ) as? ShuttleTimetableHourBlockCell
        else {
            let cell = tableView.dequeueReusableCell(withIdentifier: ShuttleTimetableEmptyCellView.reuseIdentifier, for: indexPath)
            (cell as? ShuttleTimetableEmptyCellView)?.configure(messageContent())
            return cell
        }
        let isFirst = indexPath.row == 0
        cell.configure(blocks[indexPath.row], showsDivider: !isFirst, topGap: isFirst ? (showsFold ? 4 : 16) : 12)
        cell.onSelect = { [weak self] itemIndex in
            guard let self, items.indices.contains(itemIndex) else { return }
            AnalyticsManager.logSelect(.shuttleSelectViaRow, type: .listItem)
            showViaVC(items[itemIndex])
        }
        return cell
    }
}
