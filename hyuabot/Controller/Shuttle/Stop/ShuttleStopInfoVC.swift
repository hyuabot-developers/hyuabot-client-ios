//
//  ShuttleStopInfoVC.swift
//  hyuabot
//

import Api
import MapKit
import RxRelay
import RxSwift
import SnapKit
import UIKit

class ShuttleStopInfoVC: UIViewController {
    private typealias StopTimetableDestination = ShuttleStopSpanQuery.Data.Shuttle.Stop.Timetable.Destination
    private typealias StopTimetableEntry = ShuttleStopSpanQuery.Data.Shuttle.Stop.Timetable.Destination.Entry

    private let stop: ShuttleStopEnum
    private let stopInfo: BehaviorRelay<ShuttleStopSpanQuery.Data.Shuttle.Stop?> = BehaviorRelay(value: nil)
    private let disposeBag = DisposeBag()
    /// Opens the full timetable of the direction at `section` (the card order); set by the presenter.
    var onOpenTimetable: ((_ section: Int) -> Void)?

    private let sheetView = BusSheetFrameView(
        title: String(localized: "shuttle.c.stop_title"),
        titleIdentifier: "shuttle.stop.title",
        closeIdentifier: "shuttle.stop.close"
    )

    private let stopMapView = MKMapView().then {
        $0.isZoomEnabled = false
        $0.isScrollEnabled = false
        $0.isRotateEnabled = false
        $0.isPitchEnabled = false
        $0.isUserInteractionEnabled = false
        $0.layer.cornerRadius = 16
        $0.layer.cornerCurve = .continuous
        $0.clipsToBounds = true
    }

    private let stopNameLabel = UILabel()
    private let sectionLabel = UILabel()
    /// Loading placeholders, the error block, or one card per direction.
    private let bodyStack = UIStackView().then {
        $0.axis = .vertical
        $0.spacing = 12
    }

    private var destinations: [StopDestination] {
        switch stop {
        case .dormiotryOut, .shuttlecockOut: [.station, .terminal, .jungang]
        case .station: [.campus, .terminal, .jungang]
        default: [.campus]
        }
    }

    private enum StopDestination {
        case campus, station, terminal, jungang

        var apiKey: String {
            switch self {
            case .campus: "CAMPUS"
            case .station: "STATION"
            case .terminal: "TERMINAL"
            case .jungang: "JUNGANG"
            }
        }

        var title: String {
            String(
                format: String(localized: "shuttle.bus.alternative.direction.%@"),
                ShuttleDisplayLogic.directionName(destinationKey: apiKey)
            )
        }
    }

    private enum LoadState {
        case loading
        case failed
        case ready([StopTimetableDestination])
    }

    init(stop: ShuttleStopEnum) {
        self.stop = stop
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.shuttleStopInfo)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        fetchStopInfo()
        observeSubjects()
    }

    private var stopTitle: String {
        switch stop {
        case .dormiotryOut: String(localized: "shuttle.stop.dormitory.out")
        case .shuttlecockOut: String(localized: "shuttle.stop.shuttlecock.out")
        case .station: String(localized: "shuttle.stop.station")
        case .terminal: String(localized: "shuttle.stop.terminal")
        case .jungangStation: String(localized: "shuttle.stop.jungang.station")
        case .shuttlecockIn: String(localized: "shuttle.stop.shuttlecock.in")
        default: String(localized: "shuttle.stop.dormitory.out")
        }
    }

    var sheetHeight: CGFloat {
        view.layoutIfNeeded()
        let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
        let content = sheetView.contentStack.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        // Header: 10 top + 56.
        return view.safeAreaInsets.top + 66 + content
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.busSheetBackground
        view.addSubview(sheetView)
        sheetView.snp.makeConstraints { $0.edges.equalToSuperview() }
        sheetView.closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        stopMapView.delegate = self
        stopMapView.accessibilityLabel = stopTitle
        stopMapView.snp.makeConstraints { $0.height.equalTo(184) }
        sheetView.contentStack.addArrangedSubview(stopMapView)
        // Android: the stop name in titleLarge (16 above, 4 side padding), then the 13/18 bold section header.
        stopNameLabel.numberOfLines = 0
        stopNameLabel.accessibilityTraits = .header
        stopNameLabel.attributedText = SettingsStyle.attributedText(
            stopTitle, font: SettingsStyle.font(22, bold: true), color: SettingsStyle.Color.text, lineHeight: 28
        )
        sectionLabel.accessibilityTraits = .header
        sectionLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "shuttle.c.stop_section"),
            font: SettingsStyle.font(13, bold: true),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: 18
        )
        let nameRow = Self.padded(stopNameLabel, top: 16, bottom: 0)
        let sectionRow = Self.padded(sectionLabel, top: 6, bottom: 6)
        sheetView.contentStack.addArrangedSubview(nameRow)
        sheetView.contentStack.addArrangedSubview(sectionRow)
        sheetView.contentStack.addArrangedSubview(bodyStack)
        render(.loading)
    }

    private static func padded(_ label: UILabel, top: CGFloat, bottom: CGFloat) -> UIView {
        let container = UIView()
        container.addSubview(label)
        label.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(top)
            make.bottom.equalToSuperview().inset(bottom)
            make.leading.trailing.equalToSuperview().inset(4)
        }
        return container
    }

    @objc
    private func closeTapped() {
        dismissOrClearDuoDetail()
    }

    private func fetchStopInfo() {
        let stopID = ShuttleDisplayLogic.stopKey(stop)
        render(.loading)
        Task {
            var stop: ShuttleStopSpanQuery.Data.Shuttle.Stop?
            var merged: [StopTimetableDestination] = []
            var failed = false
            // Ask by service period, not by date: a date only returns that day's schedule, so on a public
            // holiday the weekday sample came back with holiday trips and the weekday row read "no service".
            for period in await Self.samplePeriods() {
                guard let period else {
                    failed = true
                    continue
                }
                let response = try? await Network.shared.client.fetch(query: ShuttleStopSpanQuery(stopID: stopID, period: [period]))
                guard let data = response?.data else {
                    failed = true
                    continue
                }
                guard let fetched = data.shuttle.stops.first else { continue }
                stop = stop ?? fetched
                merged.append(contentsOf: fetched.timetable.destination)
            }
            let result = failed && stop == nil ? LoadState.failed : LoadState.ready(merged)
            await MainActor.run { [weak self] in
                self?.stopInfo.accept(stop)
                self?.render(result)
            }
        }
    }

    /// Service periods of the next weekday and the next weekend day, without duplicates (usually one).
    /// `nil` marks a failed lookup; a day outside every period contributes nothing.
    private static func samplePeriods() async -> [String?] {
        var periods: [String?] = []
        for date in sampleDates() {
            let response = try? await Network.shared.client.fetch(query: ShuttleTimetablePeriodQuery(
                date: ShuttleDisplayLogic.timetableQueryDateString(date)
            ))
            guard let data = response?.data else {
                periods.append(nil)
                continue
            }
            guard let type = data.shuttle.period?.type, !periods.contains(type) else { continue }
            periods.append(type)
        }
        return periods
    }

    /// One weekday and one weekend day within the next week, used to find the service period in effect.
    private static func sampleDates() -> [Foundation.Date] {
        let calendar = BusDisplayLogic.serviceCalendar
        let today = Foundation.Date.now
        var weekday: Foundation.Date?
        var weekend: Foundation.Date?
        for offset in 0 ..< 7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let isWeekend = calendar.isDateInWeekend(day)
            if isWeekend, weekend == nil {
                weekend = day
            }
            if !isWeekend, weekday == nil {
                weekday = day
            }
        }
        return [weekday, weekend].compactMap(\.self)
    }

    private func observeSubjects() {
        stopInfo.subscribe(onNext: { [weak self] stop in
            guard let self, let stop else { return }
            stopMapView.do {
                $0.removeAnnotations($0.annotations)
                $0.addAnnotation(MKPointAnnotation().with {
                    $0.coordinate = CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)
                    $0.title = self.stopTitle
                })
                $0.camera = MKMapCamera(
                    lookingAtCenter: CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude),
                    fromDistance: 320,
                    pitch: 0,
                    heading: 0
                )
            }
        }).disposed(by: disposeBag)
    }

    private func render(_ state: LoadState) {
        bodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch state {
        case .loading:
            // Android StopSkeleton: three 132 blocks, radius 16.
            for _ in 0 ..< 3 {
                let block = UIView()
                block.backgroundColor = SettingsStyle.Color.separator
                block.layer.cornerRadius = 16
                block.layer.cornerCurve = .continuous
                block.snp.makeConstraints { $0.height.equalTo(132) }
                bodyStack.addArrangedSubview(block)
            }
        case .failed:
            let error = BusErrorBlockView(title: String(localized: "shuttle.c.stop_error"))
            error.onRetry = { [weak self] in self?.fetchStopInfo() }
            bodyStack.addArrangedSubview(error)
        case let .ready(items):
            for (section, destination) in destinations.enumerated() {
                let entries = items.filter { $0.destination == destination.apiKey }.flatMap(\.entries)
                let card = ShuttleStopDirectionCardView(
                    title: destination.title,
                    weekday: Self.span(entries.filter(\.weekday)),
                    weekend: Self.span(entries.filter { !$0.weekday })
                )
                card.onTimetable = { [weak self] in self?.onOpenTimetable?(section) }
                bodyStack.addArrangedSubview(card)
            }
        }
        sheetPresentationController?.invalidateDetents()
    }

    /// First and last departure by service time (trips before 04:00 count after 23:59), as "07:30 – 22:05".
    private static func span(_ entries: [StopTimetableEntry]) -> String? {
        let times = entries.map(\.time).sorted {
            (ShuttleDisplayLogic.serviceMinutes(time: $0) ?? Int.max) < (ShuttleDisplayLogic.serviceMinutes(time: $1) ?? Int.max)
        }
        guard let first = times.first.flatMap(ShuttleDisplayLogic.clock(time:)),
              let last = times.last.flatMap(ShuttleDisplayLogic.clock(time:)) else { return nil }
        return "\(first) – \(last)"
    }
}

extension ShuttleStopInfoVC: MKMapViewDelegate {
    func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
        let annotationView = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "shuttleStopAnnotation")
        annotationView.markerTintColor = SettingsStyle.Android.brandDeep
        annotationView.glyphImage = UIImage(systemName: "bus.fill")
        return annotationView
    }
}
