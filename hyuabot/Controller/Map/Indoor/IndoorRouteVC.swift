//
//  IndoorRouteVC.swift
//  hyuabot
//

import MapKit
import SnapKit
import UIKit

/// The words of the route screen.
enum IndoorRouteText {
    /// Floor names in the data are Korean ("지하 1층"); other languages show the short label ("B1").
    static var usesKoreanNames: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("ko") ?? true }

    static func floorName(_ floor: IndoorFloor, korean: Bool = usesKoreanNames) -> String {
        korean ? floor.name : floor.short
    }

    /// "320 m · 도보 약 5분"
    static func summary(metres: Double) -> String {
        String(
            format: String(localized: "map.route.summary"),
            IndoorMapLogic.roundedMetres(metres), IndoorMapLogic.walkingMinutes(metres: metres)
        )
    }
}

/// One end of the route in the card at the top: a caption ("출발"), and the chosen place or a prompt.
private final class IndoorRouteEndControl: UIControl {
    private let captionLabel = UILabel()
    private let valueLabel = UILabel()
    private let placeholder: String

    init(caption: String, placeholder: String, identifier: String) {
        self.placeholder = placeholder
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = identifier
        captionLabel.text = caption
        captionLabel.font = SettingsStyle.font(13, bold: true)
        captionLabel.textColor = SettingsStyle.Color.secondaryText
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.setContentHuggingPriority(.required, for: .horizontal)
        captionLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        valueLabel.font = SettingsStyle.monospacedDigitFont(16, bold: true)
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.lineBreakMode = .byTruncatingTail
        let stack = UIStackView(arrangedSubviews: [captionLabel, valueLabel])
        stack.axis = .horizontal
        stack.spacing = 12
        stack.alignment = .firstBaseline
        stack.isUserInteractionEnabled = false
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(16)
            $0.top.bottom.equalToSuperview().inset(14)
        }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(52) }
        apply(nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// `title` is the chosen place as it is written, with the building's translated name; nil shows the prompt.
    func apply(_ title: String?) {
        valueLabel.text = title ?? placeholder
        valueLabel.textColor = title == nil ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text
        accessibilityLabel = "\(captionLabel.text ?? ""), \(title ?? placeholder)"
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.6 : 1 }
    }
}

/// Route finding between two buildings, computed on the device from the bundled data. A chosen room counts as
/// its building. It shows the length and a rough walking time of the walk outdoors, drawn on the map from door
/// to door together with the attribution the path data requires.
final class IndoorRouteVC: UIViewController, SettingsStyledScreen, MKMapViewDelegate {
    private var origin: IndoorPlace?
    private var destination: IndoorPlace?
    private let store: IndoorMapStore

    private let originControl = IndoorRouteEndControl(
        caption: String(localized: "map.route.origin"), placeholder: String(localized: "map.route.origin_placeholder"),
        identifier: "map.route.origin"
    )
    private let destinationControl = IndoorRouteEndControl(
        caption: String(localized: "map.route.destination"), placeholder: String(localized: "map.route.destination_placeholder"),
        identifier: "map.route.destination"
    )
    private let swapButton = UIButton(type: .system)
    private let summaryLabel = UILabel()
    private let contentView = UIView()
    private let mapView = MKMapView()
    private let attributionLabel = HYUPaddedLabel()
    private let messageLabel = UILabel()
    /// The part of the map to show, until the map has shown it at its place on the screen.
    private var pendingMapRect: MKMapRect?
    private var hasAppeared = false
    /// Building names in the language of the app, by their Korean name: what the picker shows.
    private var translatedNames: [String: String] = [:]
    /// The pairs of buildings a found route has been logged for, whichever way round.
    private var loggedPairs: Set<String> = []
    /// The markers on the map: the start, then the end; one alone for a building with nothing to walk.
    private var marks: [MKPointAnnotation] = []

    init(origin: IndoorPlace? = nil, destination: IndoorPlace? = nil, store: IndoorMapStore = .shared) {
        self.origin = origin
        self.destination = destination
        self.store = store
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SettingsStyle.Color.background
        navigationItem.title = String(localized: "map.route.title")
        SettingsNavigationStyle.apply(to: self)
        navigationItem.scrollEdgeAppearance = SettingsNavigationStyle.makeAppearance()
        setupUI()
        update()
        // Read ahead for the picker, which lists the bundled data while the server catalog is not there.
        if MapData.shared.catalog.value == nil { store.loadBundledCatalog { _ in } }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        SettingsNavigationStyle.screenWillAppear(self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.mapRoute)
        hasAppeared = true
        applyPendingMapRect()
        // The catalog names the buildings and rooms to choose from; the bundled data stands in until it loads.
        MapData.shared.loadCatalogIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        applyPendingMapRect()
    }

    // MARK: Layout

    private func setupUI() {
        let endsCard = makeEndsCard()
        summaryLabel.font = SettingsStyle.monospacedDigitFont(20, bold: true)
        summaryLabel.textColor = SettingsStyle.Color.text
        summaryLabel.numberOfLines = 0
        summaryLabel.adjustsFontForContentSizeCategory = true
        summaryLabel.accessibilityTraits = .header
        summaryLabel.accessibilityIdentifier = "map.route.summary"
        setupContent()

        [endsCard, summaryLabel, contentView].forEach(view.addSubview)
        endsCard.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(8)
            $0.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.screenGutter)
        }
        summaryLabel.snp.makeConstraints {
            $0.top.equalTo(endsCard.snp.bottom).offset(14)
            $0.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.screenGutter)
        }
        contentView.snp.makeConstraints {
            $0.top.equalTo(summaryLabel.snp.bottom).offset(12)
            $0.leading.trailing.bottom.equalToSuperview()
            $0.height.greaterThanOrEqualTo(160)
        }
    }

    /// The area under the summary: the map with its attribution, or a message.
    private func setupContent() {
        contentView.clipsToBounds = true
        contentView.backgroundColor = IndoorFloorStyle.background
        mapView.delegate = self
        mapView.isPitchEnabled = false
        mapView.accessibilityIdentifier = "map.route.map"
        attributionLabel.font = SettingsStyle.font(11)
        attributionLabel.padding = UIEdgeInsets(top: 3, left: 6, bottom: 3, right: 6)
        attributionLabel.textColor = SettingsStyle.Color.text
        attributionLabel.backgroundColor = SettingsStyle.Color.card.withAlphaComponent(0.85)
        attributionLabel.layer.cornerRadius = 6
        attributionLabel.layer.masksToBounds = true
        attributionLabel.accessibilityIdentifier = "map.route.attribution"
        messageLabel.font = SettingsStyle.font(15)
        messageLabel.textColor = SettingsStyle.Color.secondaryText
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.accessibilityIdentifier = "map.route.message"
        [mapView, attributionLabel, messageLabel].forEach(contentView.addSubview)
        mapView.snp.makeConstraints { $0.edges.equalToSuperview() }
        attributionLabel.snp.makeConstraints { $0.top.leading.equalToSuperview().inset(8) }
        messageLabel.snp.makeConstraints {
            $0.centerY.equalToSuperview().offset(-24)
            $0.leading.trailing.equalToSuperview().inset(32)
        }
    }

    private func makeEndsCard() -> UIView {
        let card = UIView()
        card.backgroundColor = SettingsStyle.Color.card
        card.layer.cornerRadius = HYUMetrics.Radius.card
        card.layer.cornerCurve = .continuous
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Color.separator
        originControl.addAction(UIAction { [weak self] _ in self?.pick(origin: true) }, for: .touchUpInside)
        destinationControl.addAction(UIAction { [weak self] _ in self?.pick(origin: false) }, for: .touchUpInside)
        var config = UIButton.Configuration.plain()
        let symbol = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        config.image = UIImage(systemName: "arrow.up.arrow.down", withConfiguration: symbol)
        config.baseForegroundColor = SettingsStyle.Color.accent
        swapButton.configuration = config
        swapButton.accessibilityLabel = String(localized: "map.route.swap")
        swapButton.accessibilityIdentifier = "map.route.swap"
        swapButton.addAction(UIAction { [weak self] _ in self?.swapEnds() }, for: .touchUpInside)
        [originControl, divider, destinationControl, swapButton].forEach(card.addSubview)
        originControl.snp.makeConstraints {
            $0.top.leading.equalToSuperview()
            $0.trailing.equalTo(swapButton.snp.leading)
        }
        divider.snp.makeConstraints {
            $0.top.equalTo(originControl.snp.bottom)
            $0.leading.equalToSuperview().offset(16)
            $0.trailing.equalTo(swapButton.snp.leading)
            $0.height.equalTo(1)
        }
        destinationControl.snp.makeConstraints {
            $0.top.equalTo(divider.snp.bottom)
            $0.leading.bottom.equalToSuperview()
            $0.trailing.equalTo(swapButton.snp.leading)
        }
        swapButton.snp.makeConstraints {
            $0.trailing.equalToSuperview().inset(4)
            $0.centerY.equalToSuperview()
            $0.size.equalTo(48)
        }
        return card
    }

    // MARK: Ends

    private func pick(origin isOrigin: Bool) {
        let title = String(localized: isOrigin ? "map.route.origin_placeholder" : "map.route.destination_placeholder")
        let open: @MainActor ([MapCatalogBuilding]) -> Void = { [weak self] catalog in
            guard let self, presentedViewController == nil, viewIfLoaded?.window != nil else { return }
            let picker = IndoorPlacePickerVC(title: title, catalog: catalog)
            // Called once the picker has closed, so the result is announced on this screen.
            picker.onSelect = { [weak self] place in
                guard let self else { return }
                if isOrigin { origin = place } else { destination = place }
                update()
            }
            present(picker, animated: true)
        }
        // The bundled data stands in for the server catalog; it is read off the main thread the first time.
        if let catalog = MapData.shared.catalog.value { open(catalog) } else { store.loadBundledCatalog(open) }
    }

    private func swapEnds() {
        swap(&origin, &destination)
        update()
    }

    // MARK: Route

    private func update() {
        applyNames()
        translateNames()
        swapButton.isEnabled = origin != nil || destination != nil
        guard let origin, let destination else { return showMessage(String(localized: "map.route.prompt")) }
        let found = store.campus.flatMap { campus in
            IndoorOutdoorRouteLogic.route(from: origin.routePlace, to: destination.routePlace, campus: campus) { [store] in
                store.outdoorRoute(from: $0, to: $1)
            }
        }
        switch found {
        case nil:
            return showMessage(String(localized: "map.route.none"))
        case .sameBuilding(let door):
            let note = String(localized: "map.route.same_building")
            guard let door else { return showMessage(note) }
            summaryLabel.text = note
            show([door])
        case let .walk(points, metres):
            // A result, logged once for each pair of buildings however often it is shown or swapped.
            let pair = IndoorOutdoorRouteLogic.pairKey(origin.buildingID, destination.buildingID)
            if loggedPairs.insert(pair).inserted { AnalyticsManager.logRouteFound(destinationID: destination.buildingID) }
            summaryLabel.text = IndoorRouteText.summary(metres: metres)
            show(points)
        }
        announce(summaryLabel)
    }

    private func showMessage(_ message: String) {
        messageLabel.text = message
        messageLabel.isHidden = false
        [mapView, attributionLabel, summaryLabel].forEach { $0.isHidden = true }
        announce(messageLabel)
    }

    /// Tells VoiceOver what the screen now says. Not while the screen is opening, which is announced as a whole.
    private func announce(_ element: UIView) {
        guard hasAppeared, viewIfLoaded?.window != nil else { return }
        UIAccessibility.post(notification: .layoutChanged, argument: element)
    }

    // MARK: Names

    private func name(_ place: IndoorPlace) -> String {
        translatedNames[place.buildingName] ?? place.buildingName
    }

    /// The end fields and the markers name a building as the picker does.
    private func applyNames() {
        originControl.apply(origin.map { $0.title(building: name($0)) })
        destinationControl.apply(destination.map { $0.title(building: name($0)) })
        let ends = [origin, destination].compactMap { $0 }
        for (index, mark) in marks.enumerated() where ends.indices.contains(index) { mark.title = name(ends[index]) }
    }

    private func translateNames() {
        let names = Set([origin, destination].compactMap { $0?.buildingName }).filter { translatedNames[$0] == nil }
        guard !names.isEmpty else { return }
        Task { [weak self] in
            for name in names {
                let translated = await KoreanTextTranslator.shared.translate(name)
                self?.translatedNames[name] = translated
            }
            self?.applyNames()
        }
    }

    /// Draws the walk with a marker at each end of the line: the doors the route uses. A single point is a
    /// building with nothing to walk, marked at its door in the middle of the map.
    private func show(_ points: [IndoorCoordinate]) {
        messageLabel.isHidden = true
        [mapView, summaryLabel].forEach { $0.isHidden = false }
        // Required wherever the outdoor route is shown (ODbL).
        attributionLabel.text = store.campus?.attribution
        attributionLabel.isHidden = store.campus?.attribution.isEmpty ?? true
        mapView.removeOverlays(mapView.overlays)
        mapView.removeAnnotations(mapView.annotations)
        guard let ends = IndoorOutdoorRouteLogic.markers(points) else { return }
        let coordinates = points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        let line = MKPolyline(coordinates: coordinates, count: coordinates.count)
        if points.count > 1 { mapView.addOverlay(line) }
        marks = (points.count > 1 ? [ends.start, ends.end] : [ends.start]).map { end in
            let mark = MKPointAnnotation()
            mark.coordinate = CLLocationCoordinate2D(latitude: end.latitude, longitude: end.longitude)
            return mark
        }
        applyNames()
        mapView.addAnnotations(marks)
        // 30 m around the line, so a walk of a few metres still shows its surroundings; 60 m around a lone door.
        let margin = MKMapPointsPerMeterAtLatitude(ends.start.latitude) * (points.count > 1 ? 30 : 60)
        pendingMapRect = line.boundingMapRect.insetBy(dx: -margin, dy: -margin)
        applyPendingMapRect()
    }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
        let renderer = MKPolylineRenderer(polyline: line)
        renderer.strokeColor = SettingsStyle.Color.accent
        renderer.lineWidth = 5
        renderer.lineJoin = .round
        renderer.lineCap = .round
        return renderer
    }
}

#if DEBUG
    /// hyuabot://debug/map-rooms-sheet, map-indoor?building=303&room=301 and
    /// map-route?from=303&fromRoom=301&to=305&toRoom=101 (`leg` is ignored). The last two need no network.
    @MainActor
    enum MapDebugRoute {
        static func present(_ route: String, in rootVC: RootVC, query: (String) -> String?) {
            switch route {
            case "map-indoor": presentIndoor(in: rootVC, query: query)
            case "map-route": IndoorRouteVC.presentDebug(in: rootVC, query: query)
            default: BuildingRoomsVC.presentDebug(in: rootVC, name: query("name"), room: query("room"))
            }
        }

        private static func presentIndoor(in rootVC: RootVC, query: (String) -> String?) {
            rootVC.openCampus(.map)
            let id = query("building") ?? "303"
            let name = IndoorMapStore.shared.campus?.building(id: id)?.name ?? id
            guard let indoor = IndoorMapVC.make(buildingID: id, buildingName: name, room: query("room")) else { return }
            rootVC.campusNC.pushViewController(indoor, animated: false)
        }
    }

    extension IndoorRouteVC {
        static func presentDebug(in rootVC: RootVC, query: (String) -> String?) {
            rootVC.openCampus(.map)
            let store = IndoorMapStore.shared
            func place(_ building: String?, _ room: String?) -> IndoorPlace? {
                guard let building, let info = store.campus?.building(id: building) else { return nil }
                return IndoorPlace(buildingID: building, buildingName: info.name, roomNumber: room)
            }
            let origin = place(query("from"), query("fromRoom"))
            let screen = IndoorRouteVC(origin: origin, destination: place(query("to"), query("toRoom")))
            rootVC.campusNC.pushViewController(screen, animated: false)
        }
    }
#endif

extension IndoorRouteVC {
    fileprivate func applyPendingMapRect() {
        // Before the map has its place on the screen the padding would not fit and the map would zoom out.
        guard let rect = pendingMapRect, !mapView.isHidden, mapView.window != nil,
              mapView.bounds.width > 120, mapView.bounds.height > 140 else { return }
        // A fit made while the screen is still being laid out can be lost, so it is made again until the screen
        // has appeared; after that one fit is enough.
        if hasAppeared { pendingMapRect = nil }
        mapView.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 56, left: 40, bottom: 40, right: 40), animated: false)
    }
}
