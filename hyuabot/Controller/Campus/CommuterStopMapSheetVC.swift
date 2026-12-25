//
//  CommuterStopMapSheetVC.swift
//  hyuabot
//
//  Android CommuterStopMapSheet.kt: the stop's name and detail over a static map with one pin.
//  Android embeds a Naver map; iOS uses MapKit.
//

import MapKit
import SnapKit
import UIKit

final class CommuterStopMapSheetVC: UIViewController {
    private let stop: CommuterStop
    private let mapView = MKMapView()

    init(stop: CommuterStop) {
        self.stop = stop
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.custom(identifier: .init("commuter.map")) { [weak self] context in
                min(self?.preferredHeight ?? 480, context.maximumDetentValue)
            }]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var preferredHeight: CGFloat {
        let width = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
        let fitted = view.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
        )
        // A custom detent excludes the bottom safe area, which the fitted height already contains (map bottom pin).
        // Without this the extra 34pt is spread between the title, subtitle and map.
        return fitted.height - view.safeAreaInsets.bottom
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SettingsStyle.Color.busSheetBackground
        view.accessibilityIdentifier = "commuter.map_sheet"

        let title = UILabel()
        title.numberOfLines = 2
        title.accessibilityTraits = .header
        title.attributedText = SettingsStyle.attributedText(
            stop.name, font: SettingsStyle.font(22, bold: true), color: SettingsStyle.Color.text, lineHeight: 28,
            lineBreakMode: .byTruncatingTail
        )
        let header = UIStackView(arrangedSubviews: [title])
        header.axis = .vertical
        header.spacing = 4
        if !stop.detail.isEmpty {
            let detail = UILabel()
            detail.numberOfLines = 0
            detail.attributedText = SettingsStyle.attributedText(
                stop.detail, font: SettingsStyle.font(14), color: SettingsStyle.Color.secondaryText, lineHeight: 20
            )
            header.addArrangedSubview(detail)
        }

        mapView.isScrollEnabled = false
        mapView.isZoomEnabled = false
        mapView.isRotateEnabled = false
        mapView.isPitchEnabled = false
        mapView.showsCompass = false
        mapView.layer.cornerRadius = 16
        mapView.layer.cornerCurve = .continuous
        mapView.clipsToBounds = true
        mapView.delegate = self
        mapView.accessibilityElementsHidden = true
        let mapHolder = UIView()
        mapHolder.isAccessibilityElement = true
        mapHolder.accessibilityLabel = String(format: String(localized: "commuter.c.map_a11y"), stop.name)
        mapHolder.accessibilityIdentifier = "commuter.map_sheet.map"
        mapHolder.addSubview(mapView)
        mapView.snp.makeConstraints { $0.edges.equalToSuperview() }

        view.addSubview(header)
        view.addSubview(mapHolder)
        // Grabber 16 + 4 + 12 as on Android, then the title.
        header.snp.makeConstraints {
            $0.top.equalToSuperview().offset(32)
            $0.leading.equalToSuperview().inset(20)
            $0.trailing.equalToSuperview().inset(36)
        }
        mapHolder.snp.makeConstraints {
            $0.top.equalTo(header.snp.bottom).offset(12)
            $0.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.sheetHorizontalInset)
            $0.height.equalTo(360)
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(16)
        }

        let coordinate = CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)
        // Naver zoom 16 is roughly a 700 m wide view at this latitude.
        mapView.setRegion(MKCoordinateRegion(center: coordinate, latitudinalMeters: 600, longitudinalMeters: 600), animated: false)
        let pin = MKPointAnnotation()
        pin.coordinate = coordinate
        pin.title = stop.name
        mapView.addAnnotation(pin)
    }
}

extension CommuterStopMapSheetVC: MKMapViewDelegate {
    func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
        let view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: "commuterStop")
        view.markerTintColor = SettingsStyle.Android.brandDeep
        view.glyphImage = UIImage(systemName: "bus.fill")
        view.titleVisibility = .visible
        return view
    }
}
