//
//  ReadingRoomVC.swift
//  hyuabot
//

import Api
import RxRelay
import RxSwift
import SnapKit
import UIKit
import UserNotifications

class ReadingRoomVC: UIViewController, SettingsStyledScreen {
    let disposeBag = DisposeBag()
    /// The source updates seat counts once a minute, so a 30 s poll catches each update within half a minute.
    private lazy var refreshScheduler = AutoRefreshScheduler(interval: 30) { [weak self] completion in
        guard let self else { return completion() }
        fetchReadingRoomData(completion: completion)
    }
    private let refreshButton = RefreshFAB(tone: SettingsStyle.Android.brandTone)
    private let isLoading = BehaviorRelay<Bool>(value: false)
    private let loadFailureOverlay = LoadFailureOverlay(sourceScreen: .readingRoom)
    private var showsSkeleton = false
    private let refreshControl = UIRefreshControl()
    let roomSubject = BehaviorRelay<[ReadingRoomPageQuery.Data.ReadingRoom]>(value: [])
    let alarmCard = ReadingRoomAlarmCardView()
    let footerView = ReadingRoomListFooterView()
    private let headerView = UIView()
    private var headerLeadingConstraint: Constraint?
    private var headerTrailingConstraint: Constraint?
    var isRefreshing = false
    var toastContainer: UIView {
        navigationController?.view ?? view
    }

    var campusID: Int {
        UserDefaults.standard.integer(forKey: "campusID") == 0 ? 2 : UserDefaults.standard.integer(forKey: "campusID")
    }

    lazy var readingRoomView = UITableView().then {
        $0.showsVerticalScrollIndicator = false
        $0.delegate = self
        $0.dataSource = self
        $0.register(ReadingRoomCellView.self, forCellReuseIdentifier: ReadingRoomCellView.reuseIdentifier)
        $0.register(ReadingRoomSkeletonCellView.self, forCellReuseIdentifier: ReadingRoomSkeletonCellView.reuseIdentifier)
        $0.refreshControl = refreshControl
        $0.refreshControl?.addTarget(self, action: #selector(refreshTableView(_:)), for: .valueChanged)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.readingRoom)
        showCoachMarksIfNeeded()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Cell text sets its line height when built; a text size change redraws the list at once.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self], action: #selector(textSizeChanged))
        view.backgroundColor = SettingsStyle.Color.background
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        navigationItem.title = String(localized: "tabbar.readingroom")
        setupUI()
        observeSubjects()
        alarmCard.onSchedule = { [weak self] hours in self?.scheduleLocalAlarm(hours: hours) }
        alarmCard.onCancel = { [weak self] in self?.cancelLocalAlarm() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: false)
        SettingsNavigationStyle.screenWillAppear(self)
        startPolling()
        restoreAlarmUI()
        // Detect if the app is in the background
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        NotificationCenter.default.removeObserver(self, name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: UIApplication.willEnterForegroundNotification, object: nil)
        stopPolling()
        SettingsToastView.dismiss(in: toastContainer)
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    @objc
    func appDidEnterBackground() {
        stopPolling()
    }

    @objc
    func appWillEnterForeground() {
        startPolling()
    }

    @objc
    private func refreshTableView(_ sender: UIRefreshControl) {
        isRefreshing = true
        AnalyticsManager.logSelect(.readingRoomRefresh)
        refreshScheduler.requestRefresh { [weak self] in
            self?.refreshControl.endRefreshing()
            self?.isRefreshing = false
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Cover display: the table header is not safe-area aware, so keep it clear of the system strip.
        let safe = duoHorizontalSafeInsets
        headerLeadingConstraint?.update(inset: SettingsStyle.Metric.cardInset + safe.left)
        headerTrailingConstraint?.update(inset: SettingsStyle.Metric.cardInset + safe.right)
        readingRoomView.contactLayoutAccessoryViews()
    }

    private func setupUI() {
        readingRoomView.backgroundColor = SettingsStyle.Color.background
        readingRoomView.separatorStyle = .none
        readingRoomView.sectionHeaderTopPadding = 0
        readingRoomView.rowHeight = UITableView.automaticDimension
        readingRoomView.estimatedRowHeight = 72
        // Lets the last room scroll clear of the refresh button.
        readingRoomView.contentInset.bottom = RefreshFAB.contentClearance
        readingRoomView.showsVerticalScrollIndicator = false
        setContentScrollView(readingRoomView, for: .top)

        let stack = UIStackView(arrangedSubviews: [alarmCard])
        stack.axis = .vertical
        stack.spacing = HYUMetrics.Layout.cardGap
        headerView.addSubview(stack)
        stack.snp.makeConstraints { make in
            make.top.equalToSuperview().offset(4)
            headerLeadingConstraint = make.leading.equalToSuperview().inset(SettingsStyle.Metric.cardInset).constraint
            headerTrailingConstraint = make.trailing.equalToSuperview().inset(SettingsStyle.Metric.cardInset).constraint
            make.bottom.equalToSuperview().inset(16)
        }
        readingRoomView.tableHeaderView = headerView
        readingRoomView.tableFooterView = footerView
        view.addSubview(readingRoomView)
        readingRoomView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        setupRefreshButton()
    }

    private func setupRefreshButton() {
        view.addSubview(refreshButton)
        refreshButton.snp.makeConstraints { make in
            make.trailing.equalTo(view.safeAreaLayoutGuide).inset(RefreshFAB.margin)
            make.bottom.equalTo(view.safeAreaLayoutGuide).inset(RefreshFAB.margin)
        }
        refreshButton.onTap = { [weak self] in
            AnalyticsManager.logSelect(.readingRoomRefresh)
            self?.refreshScheduler.requestRefresh()
        }
        refreshScheduler.onStateChange = { [weak self] in self?.refreshButton.apply($0) }
        #if DEBUG
            // The pinned-skeleton UI-test state keeps its screenshots free of the button.
            refreshButton.isHidden = ProcessInfo.processInfo.arguments.contains("-UIDebugForceLoading")
        #endif
    }

    private func startPolling() {
        stopPolling()
        let hasRooms = !roomSubject.value.isEmpty
        isLoading.accept(!hasRooms)
        // Fetches now, then every 30 s counted from the end of the previous fetch.
        refreshScheduler.start()
    }

    private func stopPolling() {
        refreshScheduler.stop()
    }

    /// `completion` runs once on the main actor when this request ends, whether it succeeded or failed.
    private func fetchReadingRoomData(completion: (@MainActor () -> Void)? = nil) {
        Task {
            defer {
                Task { @MainActor in
                    // Every poll ends here; leave an idle control alone so it never touches the scroll view.
                    if self.refreshControl.isRefreshing { self.refreshControl.endRefreshing() }
                    self.isRefreshing = false
                    self.isLoading.accept(false)
                    completion?()
                }
            }
            let response = try? await Network.shared.client.fetch(query: ReadingRoomPageQuery(), cachePolicy: .networkOnly)
            await MainActor.run {
                if let data = response?.data {
                    let filtered = data.readingRoom.filter { $0.campus == self.campusID }
                    self.roomSubject.accept(filtered)
                }
                // A failed poll keeps the rooms already shown; only a failed first load shows the error.
                self.loadFailureOverlay.update(
                    visible: LoadFailurePolicy.showsError(requestFailed: response?.data == nil, hasData: !self.roomSubject.value.isEmpty),
                    in: self.view,
                    onRetry: { [weak self] in self?.retryLoad() }
                )
            }
        }
    }

    private func retryLoad() {
        // A retry right after a failure must not wait out the 2 s gap (same as Android).
        guard refreshScheduler.acceptsManualRequest(ignoringGap: true) else { return }
        loadFailureOverlay.update(visible: false, in: view, onRetry: {})
        isLoading.accept(true)
        refreshScheduler.requestRefresh(ignoringGap: true)
    }

    private func observeSubjects() {
        // Every 30 s poll sets the rooms and then the loading flag again; unchanged values leave the list alone.
        isLoading.distinctUntilChanged().subscribe(onNext: { [weak self] loading in
            guard let self else { return }
            var isLoading = loading
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-UIDebugForceLoading") { isLoading = true }
            #endif
            self.showsSkeleton = isLoading
            self.readingRoomView.reloadDataPreservingScrollPosition()
            self.footerView.isHidden = isLoading || self.roomSubject.value.isEmpty
        }).disposed(by: disposeBag)
        roomSubject.distinctUntilChanged().subscribe(onNext: { [weak self] _ in
            self?.readingRoomView.reloadDataPreservingScrollPosition()
            self?.footerView.isHidden = self?.showsSkeleton == true || self?.roomSubject.value.isEmpty == true
        }).disposed(by: disposeBag)
        observeUserDefaultsStringArray(forKey: "readingRoomNotificationArray")
            .subscribe(onNext: { [weak self] _ in
                guard let self else { return }
                self.readingRoomView.reloadDataPreservingScrollPosition()
                self.footerView.isHidden = self.showsSkeleton || self.roomSubject.value.isEmpty
            })
            .disposed(by: disposeBag)
    }
}

extension ReadingRoomVC: UITableViewDelegate, UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if showsSkeleton {
            return ReadingRoomSkeletonCellView.rowCount
        }
        let items = roomSubject.value
        return items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if showsSkeleton {
            guard let cell = tableView.dequeueReusableCell(
                withIdentifier: ReadingRoomSkeletonCellView.reuseIdentifier,
                for: indexPath
            ) as? ReadingRoomSkeletonCellView else { return UITableViewCell() }
            let count = ReadingRoomSkeletonCellView.rowCount
            cell.configure(index: indexPath.row, isFirst: indexPath.row == 0, isLast: indexPath.row == count - 1)
            return cell
        }
        let items = roomSubject.value
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: ReadingRoomCellView.reuseIdentifier,
            for: indexPath
        ) as? ReadingRoomCellView else { return UITableViewCell() }
        cell.setupUI(
            item: items[indexPath.row],
            isFirst: indexPath.row == 0,
            isLast: indexPath.row == items.count - 1,
            showSubscribeToastMessage: { [weak self] name in
                guard let self else { return }
                let message = String(
                    format: String(localized: "toast.readingroom.notification.subscribed.%@"),
                    name
                )
                SettingsToastView.show(message: message, in: self.toastContainer, icon: .bell)
            },
            showUnsubscribeToastMessage: { [weak self] name in
                guard let self else { return }
                let message = String(
                    format: String(localized: "toast.readingroom.notification.unsubscribed.%@"),
                    name
                )
                SettingsToastView.show(message: message, in: self.toastContainer, icon: .bell)
            },
            showFailureMessage: { [weak self] message in
                guard let self else { return }
                SettingsToastView.show(message: message, in: self.toastContainer, icon: .none)
            }
        )
        return cell
    }
}

extension ReadingRoomVC {
    @objc
    fileprivate func textSizeChanged() {
        readingRoomView.reloadDataPreservingScrollPosition()
    }
}
