//
//  MapVC.swift
//  hyuabot
//

import Api
import CoreLocation
import MapKit
import RxRelay
import RxSwift
import SnapKit
import UIKit

enum MapScreenMode: Equatable {
    case browse
    case building(MapBuilding)
    case searching
    case result(RoomItem)
}

/// Campus map (Android `CampusMapScreen`): an app bar with back, title and my-location, a full map,
/// and a persistent bottom sheet holding search, the visible-building list, search results and the selection panel.
class MapVC: UIViewController, SettingsStyledScreen, UIGestureRecognizerDelegate {
    let disposeBag = DisposeBag()
    var mode: MapScreenMode = .browse
    var loadingBuildings = true
    var query = ""
    var search: MapSearchState = .idle
    /// The browse sheet's last chosen stage (expanded list or collapsed).
    var listExpanded = false
    var searchGate = MapRequestGate()
    var buildingGate = MapRequestGate()
    var searchTask: Task<Void, Never>?
    var isReconcilingAnnotations = false
    var rows: [MapSheetRow] = []
    var didSetInitialRegion = false
    weak var savedPopGestureDelegate: UIGestureRecognizerDelegate?

    let locationManager = CLLocationManager()
    var pendingLocate = false

    /// Android MapLogic.CAMPUS_LATITUDE / CAMPUS_LONGITUDE.
    static let campusCenter = CLLocationCoordinate2D(latitude: 37.29753535479288, longitude: 126.83544659517665)

    let mapView = MKMapView().then {
        $0.camera = MKMapCamera(lookingAtCenter: campusCenter, fromDistance: MapSheetLogic.campusDistance, pitch: 0, heading: 0)
        $0.isZoomEnabled = true
        $0.isScrollEnabled = true
        $0.isPitchEnabled = true
        $0.accessibilityIdentifier = "map.view"
        $0.register(MapPinAnnotationView.self, forAnnotationViewWithReuseIdentifier: MapPinAnnotationView.reuseIdentifier)
    }
    let sheetView = MapSheetView()
    var searchBarView: MapSearchBarView { sheetView.searchBarView }
    var tableView: UITableView { sheetView.tableView }
    var sheetHeightConstraint: Constraint?
    var panStartHeight: CGFloat = 0
    lazy var sheetPan = UIPanGestureRecognizer(target: self, action: #selector(handleSheetPan(_:)))

    var isSearchMode: Bool { mode == .searching }
    var isResultMode: Bool { if case .result = mode { return true }; return false }
    var isSelectionMode: Bool {
        switch mode {
        case .building, .result: true
        default: false
        }
    }
    var canReturnToCampus: Bool { (navigationController?.viewControllers.count ?? 0) > 1 }

    init() {
        super.init(nibName: nil, bundle: nil)
        // Android shows its navigation bar only on tab roots; the sheet needs the bottom edge.
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        mapView.delegate = self
        locationManager.delegate = self
        navigationItem.title = String(localized: "map.c.title")
        setupUI()
        setupNavigationBar()
        setupActions()
        MapData.shared.buildingResult.subscribe(onNext: { [weak self] in self?.applyBuildings($0) }).disposed(by: disposeBag)
        render(animated: false)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        SettingsNavigationStyle.screenWillAppear(self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        reloadBuildingsIfNeeded()
        logScreenView(.map)
        savedPopGestureDelegate = navigationController?.interactivePopGestureRecognizer?.delegate
        navigationController?.interactivePopGestureRecognizer?.delegate = self
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        showCoachMarksIfNeeded()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if !mapView.bounds.isEmpty, !didSetInitialRegion {
            didSetInitialRegion = true
            moveToCampusCenter(animated: false)
        }
        if !mapView.bounds.isEmpty { reloadBuildingsIfNeeded() }
        if sheetPan.state != .changed { updateSheetHeight(animated: false) }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.delegate = savedPopGestureDelegate
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === sheetPan { return sheetPanShouldBegin() }
        if gestureRecognizer === navigationController?.interactivePopGestureRecognizer {
            return canReturnToCampus && mode == .browse
        }
        return true
    }

    /// System back (Android `BackHandler`): search → cancel, room → show all, building → deselect, else leave.
    override func accessibilityPerformEscape() -> Bool {
        switch mode {
        case .searching: cancelSearch(); return true
        case .result: showAllBuildings(); return true
        case .building: deselect(); return true
        case .browse:
            guard canReturnToCampus else { return false }
            navigationController?.popViewController(animated: true)
            return true
        }
    }

    func setupUI() {
        view.backgroundColor = SettingsStyle.Color.background
        [mapView, sheetView].forEach(view.addSubview)
        mapView.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide)
            $0.leading.trailing.equalToSuperview()
            // The map ends under the collapsed sheet's rounded corners, so its centre and region match what shows.
            $0.bottom.equalToSuperview().inset(MapSheetLogic.collapsedHeight - 28)
        }
        sheetView.snp.makeConstraints {
            $0.leading.trailing.bottom.equalToSuperview()
            sheetHeightConstraint = $0.height.equalTo(MapSheetLogic.collapsedHeight).constraint
        }
        // Without a keyboard the list runs behind the home indicator, as Android's sheet does.
        view.keyboardLayoutGuide.usesBottomSafeArea = false
        tableView.snp.makeConstraints { $0.bottom.lessThanOrEqualTo(view.keyboardLayoutGuide.snp.top) }
        tableView.contentInset.bottom = 34
        tableView.delegate = self
        tableView.dataSource = self
        sheetPan.delegate = self
        sheetView.addGestureRecognizer(sheetPan)
    }

    func setupNavigationBar() {
        SettingsNavigationStyle.apply(to: self)
        // A solid bar over the map at all times (Android's surfaceContainer app bar).
        navigationItem.scrollEdgeAppearance = SettingsNavigationStyle.makeAppearance()
        navigationItem.largeTitleDisplayMode = .never
        let button = UIBarButtonItem(
            image: UIImage(systemName: "scope"),
            primaryAction: UIAction { [weak self] _ in self?.locateMe() }
        )
        button.tintColor = SettingsStyle.Color.accent
        button.accessibilityLabel = String(localized: "map.c.my_location")
        button.accessibilityIdentifier = "map.my_location"
        navigationItem.rightBarButtonItem = button
    }

    func setupActions() {
        searchBarView.onBeginEditing = { [weak self] in self?.enterSearch() }
        searchBarView.onTextChange = { [weak self] in self?.onQueryChange($0) }
        searchBarView.onClear = { [weak self] in self?.clearQuery() }
        sheetView.onCancel = { [weak self] in self?.cancelSearch() }
        sheetView.onHandleTap = { [weak self] in self?.handleTapped() }
        sheetView.selectionPanel.onClose = { [weak self] in
            guard let self else { return }
            if isResultMode { showAllBuildings() } else { deselect() }
        }
        sheetView.selectionPanel.onShowAll = { [weak self] in self?.showAllBuildings() }
        sheetView.selectionPanel.onOpenGuide = { [weak self] in self?.openGuide() }
    }

    func showCoachMarksIfNeeded() {
        presentCoachMarks(pageId: "map", items: [
            CoachMarkItem(
                id: "map.search",
                targetView: searchBarView,
                title: String(localized: "coach.map.search.title"),
                message: String(localized: "coach.map.search.message")
            ),
            CoachMarkItem(
                id: "map.map",
                targetView: mapView,
                title: String(localized: "coach.map.map.title"),
                message: String(localized: "coach.map.map.message")
            )
        ])
    }

    // MARK: Render

    /// Applies the current state to the sheet: content, handle, search row and height.
    func render(animated: Bool) {
        sheetView.setSearching(isSearchMode)
        sheetView.setHandle(expanded: isSearchMode || (mode == .browse && listExpanded), enabled: !isSelectionMode)
        searchBarView.isLoading = loadingBuildings && !isSearchMode
        if searchBarView.text != query { searchBarView.text = query }
        sheetView.showSelection(isSelectionMode)
        applySelectionPanel()
        rows = MapSheetRow.rows(mode: mode, buildings: cachedBuildings, query: query, search: search)
        tableView.reloadData()
        updateSheetHeight(animated: animated)
    }

    func applySelectionPanel() {
        switch mode {
        case .building(let building):
            sheetView.selectionPanel.apply(.init(
                title: building.name, caption: nil, isRoom: false, hasGuide: guideURL(for: building.name) != nil
            ))
        case .result(let room):
            sheetView.selectionPanel.apply(.init(
                title: MapSearchLogic.cardTitle(number: room.number, name: room.name),
                caption: room.building,
                isRoom: true,
                hasGuide: guideURL(for: room.building) != nil
            ))
        default:
            break
        }
    }

    /// The guide link comes from the region query (MapPageSearchQuery has no `url`), looked up by name.
    func guideURL(for buildingName: String) -> URL? {
        if case .building(let building) = mode, building.name == buildingName, let url = building.guideURL { return url }
        return cachedBuildings.first { $0.name == buildingName }?.guideURL
    }

    // MARK: Sheet height and gestures

    var expandedSheetHeight: CGFloat {
        MapSheetLogic.expandedHeight(containerHeight: view.bounds.height, topInset: view.safeAreaInsets.top)
    }

    var targetSheetHeight: CGFloat {
        switch mode {
        case .searching: expandedSheetHeight
        case .browse: listExpanded ? expandedSheetHeight : MapSheetLogic.collapsedHeight
        case .building, .result: min(expandedSheetHeight, sheetView.selectionHeight(width: view.bounds.width))
        }
    }

    func updateSheetHeight(animated: Bool) {
        guard view.bounds.height > 0 else { return }
        let target = targetSheetHeight
        let isExpanded = target >= expandedSheetHeight - 0.5
        // Collapsed, the list does not scroll: a drag on it pulls the sheet up instead (Android nested scroll).
        tableView.isScrollEnabled = isExpanded || isSearchMode
        tableView.bounces = isSearchMode
        guard sheetHeightConstraint?.layoutConstraints.first?.constant != target else { return }
        sheetHeightConstraint?.update(offset: target)
        if animated {
            UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.9, initialSpringVelocity: 0) {
                self.view.layoutIfNeeded()
            }
        }
    }

    func sheetPanShouldBegin() -> Bool {
        guard mode == .browse else { return false }
        let velocity = sheetPan.velocity(in: sheetView)
        guard abs(velocity.y) > abs(velocity.x) else { return false }
        let point = sheetPan.location(in: sheetView)
        let inList = tableView.frame.contains(point)
        if listExpanded, inList {
            // Expanded: the list scrolls; only a downward drag from its top collapses the sheet.
            return velocity.y > 0 && tableView.contentOffset.y <= 0
        }
        return true
    }

    @objc
    func handleSheetPan(_ pan: UIPanGestureRecognizer) {
        let collapsed = MapSheetLogic.collapsedHeight
        let expanded = expandedSheetHeight
        switch pan.state {
        case .began:
            panStartHeight = sheetView.bounds.height
            view.endEditing(true)
        case .changed:
            let height = min(expanded, max(collapsed, panStartHeight - pan.translation(in: view).y))
            sheetHeightConstraint?.update(offset: height)
        case .ended, .cancelled:
            let velocity = pan.velocity(in: view).y
            let current = sheetView.bounds.height
            let expand = abs(velocity) > 500 ? velocity < 0 : current > (collapsed + expanded) / 2
            listExpanded = expand
            render(animated: true)
        default:
            break
        }
    }

    func handleTapped() {
        switch mode {
        case .searching: cancelSearch()
        case .browse:
            listExpanded.toggle()
            render(animated: true)
        default: break
        }
    }

    // MARK: Mode changes

    func enterSearch() {
        guard mode != .searching else { return }
        buildingGate.invalidate()
        mode = .searching
        listExpanded = true
        deselectAnnotations()
        applyAnnotations()
        search = MapSearchLogic.isSearchResultVisible(keyword: query) ? .loading : .idle
        render(animated: true)
        if MapSearchLogic.isSearchResultVisible(keyword: query) { scheduleSearch(query) }
    }

    /// Cancel: clears the query and returns to the collapsed browse sheet.
    func cancelSearch() {
        invalidateSearch()
        searchBarView.textField.resignFirstResponder()
        mode = .browse
        query = ""
        search = .idle
        listExpanded = false
        applyAnnotations()
        render(animated: true)
        reloadBuildings()
    }

    func deselect() {
        mode = .browse
        query = ""
        search = .idle
        deselectAnnotations()
        applyAnnotations()
        render(animated: true)
    }

    func invalidateSearch() {
        searchTask?.cancel()
        searchTask = nil
        searchGate.invalidate()
    }
}
