//
//  CommuterStopMapSheetVC.swift
//  hyuabot
//
//  Stop location sheet (Android CommuterStopMapSheet.kt): the stop pinned on an embedded,
//  non-interactive map. iOS keeps a hand-off to external map apps behind a button.
//

import MapKit
import UIKit

final class CommuterStopMapSheetVC: UIViewController {
    private let stop: CommuterStop
    private let choices: [CommuterMapChoice]
    let mapView = MKMapView()

    init(stop: CommuterStop, choices: [CommuterMapChoice]) {
        self.stop = stop
        self.choices = choices
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.accessibilityIdentifier = "commuter.map_sheet"
        HYUSheet.applyBackground(to: view)
        HYUSheet.configure(self, detents: [.large()])
        configureContent()
    }

    private func configureContent() {
        let name = CommuterText.label(stop.name, size: 17, line: 22, color: SettingsStyle.Color.text, bold: true)
        name.numberOfLines = 2
        name.accessibilityTraits = .header
        let header = UIStackView(arrangedSubviews: [name])
        header.axis = .vertical
        header.spacing = 4
        if !stop.detail.isEmpty {
            let detail = CommuterText.label(stop.detail, size: 14, line: 20, color: SettingsStyle.Color.secondaryText)
            detail.numberOfLines = 0
            header.addArrangedSubview(detail)
        }

        configureMap()

        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = SettingsStyle.Color.brandTint
        config.baseForegroundColor = SettingsStyle.Color.link
        config.cornerStyle = .large
        config.image = UIImage(systemName: "arrow.up.forward.app")
        config.imagePadding = 6
        config.attributedTitle = AttributedString(CommuterText.attributed(
            String(localized: "commuter.map.chooser.title"), size: 16, line: 22, color: SettingsStyle.Color.link, bold: true
        ))
        let openButton = UIButton(configuration: config)
        openButton.accessibilityIdentifier = "commuter.map_sheet.open"
        openButton.addAction(UIAction { [weak self] _ in self?.presentChooser() }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [header, mapView, openButton])
        stack.axis = .vertical
        stack.spacing = 12
        stack.setCustomSpacing(16, after: mapView)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 32),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            mapView.heightAnchor.constraint(equalToConstant: 360),
            openButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
        ])
        header.isLayoutMarginsRelativeArrangement = true
        header.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
    }

    private func configureMap() {
        mapView.accessibilityIdentifier = "commuter.map_sheet.map"
        mapView.isScrollEnabled = false
        mapView.isZoomEnabled = false
        mapView.isRotateEnabled = false
        mapView.isPitchEnabled = false
        mapView.showsCompass = false
        mapView.layer.cornerRadius = 16
        mapView.layer.cornerCurve = .continuous
        mapView.clipsToBounds = true
        // The map only shows where the stop is, so VoiceOver reads it as one element.
        mapView.isAccessibilityElement = true
        mapView.accessibilityLabel = String(localized: "commuter.map.accessibility.\(stop.name)")
        let coordinate = CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)
        mapView.setRegion(
            MKCoordinateRegion(center: coordinate, span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)),
            animated: false
        )
        let pin = MKPointAnnotation()
        pin.coordinate = coordinate
        pin.title = stop.name
        mapView.addAnnotation(pin)
    }

    private func presentChooser() {
        present(CommuterMapChooserVC(stopName: stop.name, choices: choices), animated: true)
    }
}
