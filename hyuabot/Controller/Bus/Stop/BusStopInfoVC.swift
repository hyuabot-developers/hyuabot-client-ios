//
//  BusStopInfoVC.swift
//  hyuabot
//
//  Android BusSheets.kt BusStopSheet: "정류장 정보" with an X, a static 184 map, then one card per route.
//

import Api
import MapKit
import RxRelay
import RxSwift
import SnapKit
import UIKit

class BusStopInfoVC: UIViewController {
    private let input: [BusRouteStopInput]
    private let disposeBag = DisposeBag()
    private let routeStops = BehaviorRelay<[BusStopDialogQuery.Data.Bus]>(value: [])
    private let sheetView = BusSheetFrameView(
        title: String(localized: "bus.c.stop_info_title"), titleIdentifier: "bus.stop.title", closeIdentifier: "bus.stop.close"
    )
    private let stopMapView = MKMapView().then {
        $0.isScrollEnabled = false
        $0.isZoomEnabled = false
        $0.isRotateEnabled = false
        $0.isPitchEnabled = false
        $0.isUserInteractionEnabled = false
        $0.layer.cornerRadius = 16
        $0.layer.cornerCurve = .continuous
        $0.clipsToBounds = true
        $0.accessibilityIdentifier = "bus.stop.map"
    }
    private let routeCards = UIStackView().then {
        $0.axis = .vertical
        $0.spacing = 12
        $0.accessibilityIdentifier = "bus.stop.timetable"
    }

    init(input: [BusRouteStopInput]) {
        self.input = input
        super.init(nibName: nil, bundle: nil)
        // Fit the sheet to its content (map + one card per route) instead of a half-empty full-height sheet.
        HYUSheet.configure(self, detents: [.custom(resolver: { [weak self] context in
            min(self?.sheetHeight ?? context.maximumDetentValue, context.maximumDetentValue)
        })])
    }

    /// Header (10 top + 56) plus the fitted body. Before the route cards arrive, leave room for about one card.
    var sheetHeight: CGFloat {
        view.layoutIfNeeded()
        let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
        let content = sheetView.contentStack.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        let placeholder: CGFloat = routeCards.arrangedSubviews.isEmpty ? 140 : 0
        return view.safeAreaInsets.top + 66 + content + placeholder
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.busStopInfo)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        observeSubjects()
        fetchStopInfo()
    }

    private func setupUI() {
        view.addSubview(sheetView)
        sheetView.snp.makeConstraints { $0.edges.equalToSuperview() }
        sheetView.closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        stopMapView.delegate = self
        stopMapView.snp.makeConstraints { $0.height.equalTo(184) }
        sheetView.contentStack.addArrangedSubview(stopMapView)
        sheetView.contentStack.setCustomSpacing(16, after: stopMapView)
        sheetView.contentStack.addArrangedSubview(routeCards)
    }

    @objc
    private func closeTapped() {
        dismissOrClearDuoDetail()
    }

    private func fetchStopInfo() {
        Task {
            let response = try? await Network.shared.client.fetch(query: BusStopDialogQuery(routeStops: input))
            if let data = response?.data {
                routeStops.accept(data.bus.sorted(by: { $0.route.name < $1.route.name }))
            }
        }
    }

    private func observeSubjects() {
        routeStops.observe(on: MainScheduler.instance).subscribe(onNext: { [weak self] stops in
            guard let self, let stop = stops.first?.stop else { return }
            stopMapView.removeAnnotations(stopMapView.annotations)
            let annotation = MKPointAnnotation()
            annotation.coordinate = CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)
            annotation.title = stop.name
            stopMapView.addAnnotation(annotation)
            Task { annotation.title = await KoreanTextTranslator.shared.translate(stop.name) }
            stopMapView.camera = MKMapCamera(lookingAtCenter: annotation.coordinate, fromDistance: 750, pitch: 0, heading: 0)
            stopMapView.accessibilityLabel = stop.name
            routeCards.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for item in stops {
                let card = BusStopRouteCardView()
                card.configure(
                    route: item.route.name,
                    routeType: BusDisplayLogic.routeTypeLabel(code: item.route.type.code, serverName: item.route.type.name),
                    routeOperator: BusDisplayLogic.routeOperator(
                        name: item.route.company.name, telephone: item.route.company.telephone
                    ),
                    directions: BusStopRouteCardView.directions(of: item)
                )
                routeCards.addArrangedSubview(card)
            }
            sheetPresentationController?.animateChanges { [weak self] in
                self?.sheetPresentationController?.invalidateDetents()
            }
        }).disposed(by: disposeBag)
    }
}

extension BusStopInfoVC: MKMapViewDelegate {
    func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
        let annotationView = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "busStopAnnotation")
        annotationView.markerTintColor = .hanyangBlue
        annotationView.glyphImage = UIImage(systemName: "bus.doubledecker.fill")
        return annotationView
    }
}
