//
//  ShuttleTimetableTabVC.swift
//  hyuabot
//

import Api
import RxRelay
import RxSwift
import UIKit

class ShuttleTimetableTabVC: UIViewController {
    private let isWeekdays: Bool
    private let showViaVC: @MainActor (ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order) -> Void
    private let disposeBag = DisposeBag()
    private var showsSkeleton = false
    private var showsPastRows = false
    private var nowMinutes: Int?
    private var items: [ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order] = []
    private var projection = ShuttleDisplayLogic.timetableProjection(
        departureMinutes: [],
        nowMinutes: nil,
        scrollNowMinutes: 0,
        showsPastRows: false
    )

    private var blocks: [TimetableHourBlock] = []
    private lazy var foldButton = TimetableFoldButton(identifier: "shuttle.timetable.fold").then {
        $0.addTarget(self, action: #selector(showPastDepartures), for: .touchUpInside)
    }

    private lazy var shuttleTimetableTableView: UITableView = .init(frame: .zero, style: .plain).then {
        $0.backgroundColor = SettingsStyle.Color.background
        $0.separatorStyle = .none
        $0.contentInset.bottom = 28
        $0.delegate = self
        $0.dataSource = self
        $0.sectionHeaderTopPadding = 0
        $0.rowHeight = UITableView.automaticDimension
        $0.estimatedRowHeight = 92
        $0.showsVerticalScrollIndicator = false
        $0.accessibilityIdentifier = "shuttle.timetable.grid"
        $0.register(TimetableHourBlockCell.self, forCellReuseIdentifier: TimetableHourBlockCell.reuseIdentifier)
        $0.register(ShuttleTimetableEmptyCellView.self, forCellReuseIdentifier: ShuttleTimetableEmptyCellView.reuseIdentifier)
        $0.register(UITableViewCell.self, forCellReuseIdentifier: Self.skeletonReuseIdentifier)
    }

    private static let skeletonReuseIdentifier = "ShuttleTimetableSkeleton"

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
        if projection.hiddenPastCount > 0,
           shuttleTimetableTableView.tableHeaderView?.frame.width != shuttleTimetableTableView.bounds.width {
            updateFoldStrip()
        }
    }

    private func setupUI() {
        view.addSubview(shuttleTimetableTableView)
        shuttleTimetableTableView.snp.makeConstraints { $0.edges.equalToSuperview() }
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: Self, _: UITraitCollection) in
            controller.reload()
        }
    }

    private var columns: Int {
        TimetableHourGrid.columns(for: traitCollection.preferredContentSizeCategory)
    }

    private func rebuildProjection() {
        items = isWeekdays ? ShuttleTimetableData.shared.weekdays.value : ShuttleTimetableData.shared.weekends.value
        let now = Date.now
        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let nowService = ShuttleDisplayLogic.serviceMinutes(hour: comps.hour ?? 0, minute: comps.minute ?? 0)
        let selectedDate = ShuttleTimetableData.shared.options.value?.date
        let nowMinutes = ShuttleDisplayLogic.isServiceDayMatch(
            isWeekdays: isWeekdays,
            selectedDate: selectedDate,
            now: now,
            calendar: .current
        ) ? nowService : nil
        self.nowMinutes = nowMinutes
        let departureMinutes = items.map { ShuttleDisplayLogic.serviceMinutes(time: $0.time) ?? Int.max }
        projection = ShuttleDisplayLogic.timetableProjection(
            departureMinutes: departureMinutes,
            nowMinutes: nowMinutes,
            scrollNowMinutes: nowService,
            showsPastRows: showsPastRows
        )
        let route = ShuttleTimetableData.shared.options.value.map {
            ShuttleDisplayLogic.timetableRoute(start: $0.start, end: $0.end)
        }
        let departures = items.enumerated().map { index, item in
            ShuttleTimetableGrid.Departure(
                minutes: departureMinutes[index],
                chip: route.flatMap { route in
                    route.destinationKey.map {
                        ShuttleDisplayLogic.timetableChip(
                            stopID: route.stopID,
                            destinationKey: $0,
                            routeTag: item.route.tag,
                            routeName: item.route.name
                        )
                    }
                },
                isFirst: index == 0,
                isLast: index == items.count - 1
            )
        }
        blocks = ShuttleTimetableGrid.blocks(projection: projection, departures: departures, nowMinutes: nowMinutes)
        updateFoldStrip()
    }

    private func updateFoldStrip() {
        guard !showsSkeleton, projection.hiddenPastCount > 0 else {
            shuttleTimetableTableView.tableHeaderView = nil
            return
        }
        foldButton.configure(
            title: String(format: String(localized: "shuttle.timetable.fold.%lld"), projection.hiddenPastCount),
            color: SettingsStyle.Color.link
        )
        let width = shuttleTimetableTableView.bounds.width > 0 ? shuttleTimetableTableView.bounds.width : view.bounds.width
        let container = UIView()
        container.addSubview(foldButton)
        foldButton.snp.remakeConstraints {
            $0.top.equalToSuperview().inset(8)
            $0.bottom.equalToSuperview()
            $0.centerX.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview().inset(TimetableHourGrid.gutter)
        }
        let height = container.systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        container.frame = CGRect(x: 0, y: 0, width: width, height: height)
        shuttleTimetableTableView.tableHeaderView = container
    }

    @objc
    private func showPastDepartures() {
        showsPastRows = true
        reload()
    }

    func reload() {
        rebuildProjection()
        shuttleTimetableTableView.reloadData()
        guard !showsSkeleton,
              let item = projection.scrollTargetItem,
              let indexPath = projection.indexPath(ofItem: item) else { return }
        shuttleTimetableTableView.layoutIfNeeded()
        shuttleTimetableTableView.scrollToRow(at: IndexPath(row: indexPath.section, section: 0), at: .top, animated: false)
    }

    private func observeSubjects() {
        ShuttleTimetableData.shared.options
            .subscribe(onNext: { [weak self] _ in self?.showsPastRows = false })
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

    private func showVia(itemIndex: Int) {
        guard items.indices.contains(itemIndex) else { return }
        AnalyticsManager.logSelect(.shuttleSelectViaRow, type: .listItem)
        showViaVC(items[itemIndex])
    }
}

extension ShuttleTimetableTabVC: UITableViewDelegate, UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        showsSkeleton || items.isEmpty ? 1 : blocks.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if showsSkeleton {
            let cell = tableView.dequeueReusableCell(withIdentifier: Self.skeletonReuseIdentifier, for: indexPath)
            cell.selectionStyle = .none
            cell.backgroundColor = .clear
            if cell.contentView.subviews.isEmpty {
                let skeleton = TimetableGridSkeletonView()
                cell.contentView.addSubview(skeleton)
                skeleton.snp.makeConstraints { $0.edges.equalToSuperview() }
            }
            return cell
        }
        guard !items.isEmpty, blocks.indices.contains(indexPath.row),
              projection.sections.indices.contains(indexPath.row),
              let cell = tableView.dequeueReusableCell(
                  withIdentifier: TimetableHourBlockCell.reuseIdentifier,
                  for: indexPath
              ) as? TimetableHourBlockCell
        else {
            return tableView.dequeueReusableCell(withIdentifier: ShuttleTimetableEmptyCellView.reuseIdentifier, for: indexPath)
        }
        let itemIndices = projection.sections[indexPath.row].itemIndices
        cell.configure(
            blocks[indexPath.row],
            columns: columns,
            isFirst: indexPath.row == 0,
            belowFold: projection.hiddenPastCount > 0,
            tappable: true
        )
        cell.onSelectTile = { [weak self] tileIndex in
            guard itemIndices.indices.contains(tileIndex) else { return }
            self?.showVia(itemIndex: itemIndices[tileIndex])
        }
        return cell
    }
}
