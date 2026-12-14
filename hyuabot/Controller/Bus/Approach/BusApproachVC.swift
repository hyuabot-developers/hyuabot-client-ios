//
//  BusApproachVC.swift
//  hyuabot
//
//  "버스 위치" sheet opened from a realtime arrival row: where the route's buses are on the stops before this one.
//  A sheet without title or close (grabber only) sized to its content: route + stop line, then one card. Refetched every 30 s.
//

import Api
import SnapKit
import UIKit

final class BusApproachVC: UIViewController {
    private let routeID: Int32
    private let stopID: Int32
    private let routeName: String
    private let stopName: String
    private let sheetView = BusSheetFrameView(showsHeader: false)
    private let badge = BusRouteBadgeView(size: .capsule)
    private let stopLabel = UILabel()
    private let timeline = BusApproachTimelineView()
    private var refreshTimer: Timer?
    private var fetchTask: Task<Void, Never>?
    /// Last successful load; a failed refetch keeps that list until it is `BusApproachLogic.staleAfter` old.
    private var loadedAt: Foundation.Date?
    #if DEBUG
        /// Fixture data for screenshots; skips the network and the timer.
        var debugFixture: BusApproachDebugFixture.Mode?
    #endif

    init(routeID: Int32, stopID: Int32, routeName: String, stopName: String) {
        self.routeID = routeID
        self.stopID = stopID
        self.routeName = routeName
        self.stopName = stopName
        super.init(nibName: nil, bundle: nil)
        HYUSheet.configure(self, detents: [.custom(resolver: { [weak self] context in
            min(self?.fittedHeight ?? context.maximumDetentValue, context.maximumDetentValue)
        })])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    isolated deinit {
        refreshTimer?.invalidate()
    }

    /// Measured outside the detent resolver: sizing the content there re-enters the sheet's layout and traps in UIKit.
    /// Before the first measurement, room for the route line and the five-row skeleton.
    private var fittedHeight: CGFloat = 340

    /// The fitted body; there is no header above it.
    private func measureSheetHeight() -> CGFloat {
        let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
        let content = sheetView.contentStack.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        return view.safeAreaInsets.top + content
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        configureHeader()
        timeline.onRetry = { [weak self] in self?.retry() }
        timeline.render(.loading)
    }

    private func retry() {
        if timeline.render(.loading) { invalidateDetents() }
        #if DEBUG
            if let debugFixture {
                applyFixture(debugFixture)
                return
            }
        #endif
        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        #if DEBUG
            if let debugFixture {
                applyFixture(debugFixture)
                return
            }
        #endif
        reload()
        startTimer()
    }

    #if DEBUG
        /// The loading fixture keeps the skeleton.
        private func applyFixture(_ fixture: BusApproachDebugFixture.Mode) {
            guard fixture != .loading else { return }
            apply(BusApproachDebugFixture.stations(fixture))
        }
    #endif

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.busApproach)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        stopTimer()
    }

    private func setupUI() {
        view.addSubview(sheetView)
        sheetView.snp.makeConstraints { $0.edges.equalToSuperview() }
        stopLabel.numberOfLines = 1
        stopLabel.adjustsFontForContentSizeCategory = true
        stopLabel.lineBreakMode = .byTruncatingTail
        stopLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        stopLabel.accessibilityIdentifier = "bus.approach.stop"
        stopLabel.accessibilityTraits = .header
        let header = UIStackView(arrangedSubviews: [badge, stopLabel, UIView()])
        header.alignment = .center
        header.spacing = 8
        // 32 tall around the 22 badge: with the 8 spacing, about 13 between the line and the card.
        header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(32) }
        sheetView.contentStack.addArrangedSubview(header)
        sheetView.contentStack.setCustomSpacing(8, after: header)
        sheetView.contentStack.addArrangedSubview(timeline)
    }

    private func configureHeader() {
        badge.configure(route: routeName)
        timeline.routeName = routeName
        stopLabel.attributedText = SettingsStyle.attributedText(
            stopName, font: SettingsStyle.font(15, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 20, lineBreakMode: .byTruncatingTail
        )
        stopLabel.accessibilityLabel = "\(routeName), \(stopName)"
    }

    /// Replaces only the timer; the fetch reload() just started must keep running.
    private func startTimer() {
        refreshTimer?.invalidate()
        // Common mode: keeps refreshing while the sheet is being dragged or scrolled.
        let timer = Timer(timeInterval: BusApproachLogic.refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.reload() }
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    private func stopTimer() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        fetchTask?.cancel()
        fetchTask = nil
    }

    private func reload() {
        fetchTask?.cancel()
        let input = [BusRouteStopInput(route: routeID, stop: stopID)]
        fetchTask = Task { [weak self] in
            let approach: [BusApproachSheetQuery.Data.Bus.Approach]?
            do {
                let response = try await Network.shared.client.fetch(
                    query: BusApproachSheetQuery(routeStops: input), cachePolicy: .networkOnly
                )
                approach = response.data?.bus.first?.approach
            } catch {
                approach = nil
            }
            guard !Task.isCancelled, let self else { return }
            apply(approach.map(Self.stations))
        }
    }

    private static func stations(_ approach: [BusApproachSheetQuery.Data.Bus.Approach]) -> [BusApproachStationInput] {
        approach.map { station in
            BusApproachStationInput(
                sequence: station.sequence, name: station.name,
                vehicles: station.vehicles.map { BusApproachVehicleInput(seats: $0.seats) }
            )
        }
    }

    /// A failed refetch keeps the last loaded list until it goes stale; then the error (with retry) shows.
    private func apply(_ stations: [BusApproachStationInput]?, now: Foundation.Date = Foundation.Date()) {
        let state: BusApproachTimelineView.State
        if let layout = BusApproachLogic.layout(stations: stations, stopName: stopName) {
            loadedAt = now
            state = .loaded(layout)
        } else if BusApproachLogic.showsError(loadedAt: loadedAt, now: now) {
            state = .failed
        } else {
            return
        }
        // An unchanged refresh keeps the rows (and VoiceOver focus) and the sheet height as they are.
        if timeline.render(state) { invalidateDetents() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateFittedHeight()
    }

    /// Content changes land here on the next run loop, outside any sheet layout.
    private func invalidateDetents() {
        DispatchQueue.main.async { [weak self] in self?.updateFittedHeight() }
    }

    private func updateFittedHeight() {
        let height = measureSheetHeight()
        guard abs(height - fittedHeight) > 0.5 else { return }
        fittedHeight = height
        DispatchQueue.main.async { [weak self] in
            guard let self, let sheet = sheetPresentationController else { return }
            // Animate only a sheet already on screen; during presentation the new height just applies.
            if viewIfLoaded?.window != nil, !isBeingPresented {
                sheet.animateChanges { sheet.invalidateDetents() }
            } else {
                sheet.invalidateDetents()
            }
        }
    }
}
