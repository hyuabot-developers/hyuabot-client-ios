//
//  MapVC+Map.swift
//  hyuabot
//

import Api
import MapKit
import RxRelay
import RxSwift
import UIKit

final class MapBuildingAnnotation: MKPointAnnotation {
    let building: MapBuilding

    init(_ building: MapBuilding) {
        self.building = building
        super.init()
        coordinate = CLLocationCoordinate2D(latitude: building.latitude, longitude: building.longitude)
        title = building.name
    }
}

/// The single pin shown for a room result.
final class MapResultAnnotation: MKPointAnnotation {}

extension MapVC: MKMapViewDelegate {
    var cachedBuildings: [MapBuilding] { MapData.shared.buildingResult.value }

    var selectedBuilding: MapBuilding? {
        if case .building(let building) = mode { return building }
        return nil
    }

    func reloadBuildings() {
        let northWest = mapView.northWestCoordinate
        let southEast = mapView.southEastCoordinate
        guard MapRegionLogic.isUsable(
            north: northWest.latitude,
            south: southEast.latitude,
            west: northWest.longitude,
            east: southEast.longitude
        ) else { return }
        let token = buildingGate.begin()
        Task {
            let response = try? await Network.shared.client.fetch(query: MapPageQuery(
                north: northWest.latitude, south: southEast.latitude, west: northWest.longitude, east: southEast.longitude
            ))
            guard buildingGate.isCurrent(token) else { return }
            let wasLoading = loadingBuildings
            loadingBuildings = false
            if let data = response?.data {
                // A failed fetch keeps the previous pins and shows no error (Android does the same).
                MapData.shared.buildingResult.accept(data.building.map(MapBuilding.init))
            } else if wasLoading {
                render(animated: false)
            }
        }
    }

    func applyBuildings(_ buildings: [MapBuilding]) {
        guard !isResultMode else { return }
        // The region result can carry the selected building's guide link (search results do not).
        if let selected = selectedBuilding, selected.url == nil,
           let match = buildings.first(where: { $0.name == selected.name }) {
            mode = .building(match)
        }
        applyAnnotations()
        render(animated: false)
    }

    /// Reconciles building pins with the region cache. The selected building stays pinned, unclustered,
    /// even when a pan moves it out of the fetched region.
    func applyAnnotations() {
        guard !isResultMode else { return }
        let selected = selectedBuilding
        var desired = cachedBuildings
        if let selected, !desired.contains(where: { $0.name == selected.name }) { desired.append(selected) }
        let desiredNames = Set(desired.map(\.name))
        isReconcilingAnnotations = true
        defer { isReconcilingAnnotations = false }
        let existing = mapView.annotations.compactMap { $0 as? MapBuildingAnnotation }
        let stale = mapView.annotations.filter { annotation in
            if annotation is MKUserLocation || annotation is MKClusterAnnotation { return false }
            guard let pin = annotation as? MapBuildingAnnotation else { return true }
            guard desiredNames.contains(pin.building.name) else { return true }
            // Re-create the pin whose selected state changed so `viewFor` rebuilds it (un)clustered.
            let isSelected = pin.building.name == selected?.name
            let viewSelected = (mapView.view(for: pin) as? MapPinAnnotationView)?.isSelected ?? false
            return isSelected != viewSelected || (isSelected && !mapView.selectedAnnotations.contains { $0 === pin })
        }
        mapView.removeAnnotations(stale)
        let kept = Set(existing.filter { pin in !stale.contains { $0 === pin } }.map(\.building.name))
        let additions = desired.filter { !kept.contains($0.name) }.map(MapBuildingAnnotation.init)
        mapView.addAnnotations(additions)
        if let selected,
           let pin = mapView.annotations.compactMap({ $0 as? MapBuildingAnnotation }).first(where: { $0.building.name == selected.name }),
           !mapView.selectedAnnotations.contains(where: { $0 === pin }) {
            mapView.selectAnnotation(pin, animated: false)
        }
    }

    func deselectAnnotations() {
        isReconcilingAnnotations = true
        mapView.selectedAnnotations.forEach { mapView.deselectAnnotation($0, animated: false) }
        isReconcilingAnnotations = false
    }

    func mapViewDidFinishLoadingMap(_ mapView: MKMapView) {
        refreshBuildingsForVisibleRegion()
    }

    func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
        refreshBuildingsForVisibleRegion()
    }

    func refreshBuildingsForVisibleRegion() {
        guard !mapView.bounds.isEmpty, !isResultMode, !isSearchMode else { return }
        reloadBuildings()
    }

    func reloadBuildingsIfNeeded() {
        guard !mapView.bounds.isEmpty, !isResultMode, !isSearchMode,
              cachedBuildings.isEmpty, loadingBuildings else { return }
        reloadBuildings()
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
        guard !(annotation is MKUserLocation) else { return nil }
        mapView.register(MapClusterAnnotationView.self, forAnnotationViewWithReuseIdentifier: MapClusterAnnotationView.reuseIdentifier)
        if annotation is MKClusterAnnotation {
            return mapView.dequeueReusableAnnotationView(withIdentifier: MapClusterAnnotationView.reuseIdentifier, for: annotation)
        }
        let view = mapView.dequeueReusableAnnotationView(
            withIdentifier: MapPinAnnotationView.reuseIdentifier,
            for: annotation
        ) as? MapPinAnnotationView
            ?? MapPinAnnotationView(annotation: annotation, reuseIdentifier: MapPinAnnotationView.reuseIdentifier)
        view.annotation = annotation
        view.clustersWithBuildings = annotation is MapBuildingAnnotation
        let isSelected: Bool = {
            if let pin = annotation as? MapBuildingAnnotation { return pin.building.name == selectedBuilding?.name }
            return annotation is MapResultAnnotation
        }()
        view.setSelected(isSelected, animated: false)
        return view
    }

    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        guard !isReconcilingAnnotations, let annotation = view.annotation else { return }
        if let cluster = annotation as? MKClusterAnnotation {
            mapView.deselectAnnotation(cluster, animated: false)
            zoomIn(on: cluster)
            return
        }
        guard let pin = annotation as? MapBuildingAnnotation else { return }
        // A tap on the selected pin does nothing; any other pin selects its building without moving the camera.
        if pin.building.name == selectedBuilding?.name { return }
        selectBuilding(pin.building, moveCamera: false)
    }

    func mapView(_ mapView: MKMapView, didDeselect view: MKAnnotationView) {
        guard !isReconcilingAnnotations else { return }
        guard let pin = view.annotation as? MapBuildingAnnotation, pin.building.name == selectedBuilding?.name else { return }
        // Tapping empty map clears the selection; switching pins re-selects in didSelect.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.selectedBuilding?.name == pin.building.name,
                  !mapView.selectedAnnotations.contains(where: { $0 is MapBuildingAnnotation }) else { return }
            self.deselect()
        }
    }

    /// Android zooms a cluster in by 1.5 levels, capped at 18, centred on the cluster.
    private func zoomIn(on cluster: MKClusterAnnotation) {
        let camera = MKMapCamera(
            lookingAtCenter: cluster.coordinate,
            fromDistance: MapSheetLogic.clusterDistance(from: mapView.camera.centerCoordinateDistance),
            pitch: mapView.camera.pitch,
            heading: mapView.camera.heading
        )
        mapView.setCamera(camera, animated: true)
    }

    /// Row, result and marker taps. `moveCamera` centres on the building and keeps the zoom.
    func selectBuilding(_ building: MapBuilding, moveCamera: Bool) {
        let fromSearch = isSearchMode
        invalidateSearch()
        if fromSearch { searchBarView.textField.resignFirstResponder() }
        let enriched = cachedBuildings.first { $0.name == building.name && $0.url != nil } ?? building
        mode = .building(enriched)
        if fromSearch { listExpanded = false }
        query = ""
        search = .idle
        applyAnnotations()
        render(animated: true)
        if moveCamera {
            mapView.setCenter(CLLocationCoordinate2D(latitude: building.latitude, longitude: building.longitude), animated: true)
        }
    }

    /// A room result: that room's pin only, zoom 17, the room number in the search field.
    func selectResult(_ item: RoomItem) {
        invalidateSearch()
        searchBarView.textField.resignFirstResponder()
        mode = .result(item)
        listExpanded = false
        query = item.number
        search = .idle
        isReconcilingAnnotations = true
        mapView.removeAnnotations(mapView.annotations.filter { !($0 is MKUserLocation) })
        let annotation = MapResultAnnotation()
        annotation.coordinate = CLLocationCoordinate2D(latitude: item.latitude, longitude: item.longitude)
        annotation.title = MapSheetLogic.resultLabel(building: item.building, numberText: MapSearchLogic.roomNumberText(item.number))
        mapView.addAnnotation(annotation)
        mapView.selectAnnotation(annotation, animated: false)
        isReconcilingAnnotations = false
        render(animated: true)
        mapView.setRegion(region(center: annotation.coordinate, zoom: MapSheetLogic.resultZoom), animated: false)
    }

    /// Closing a result or "Show all buildings": back to browse with the region's pins.
    func showAllBuildings() {
        invalidateSearch()
        mode = .browse
        query = ""
        search = .idle
        isReconcilingAnnotations = true
        mapView.removeAnnotations(mapView.annotations.filter { $0 is MapResultAnnotation })
        isReconcilingAnnotations = false
        applyAnnotations()
        render(animated: true)
        reloadBuildings()
    }

    /// The guide link comes from the catalog first, so a room of a building outside the fetched region has one too;
    /// then from the region query (MapPageSearchQuery has no `url`), looked up by name.
    func guideURL(for buildingName: String) -> URL? {
        if let url = MapSheetLogic.guideURL(catalogBuilding(named: buildingName)?.url) { return url }
        return regionGuideURL(for: buildingName)
    }

    func regionGuideURL(for buildingName: String) -> URL? {
        if case .building(let building) = mode, building.name == buildingName, let url = building.guideURL { return url }
        return cachedBuildings.first { $0.name == buildingName }?.guideURL
    }

    func panelActions(for buildingName: String) -> MapPanelActions {
        MapCatalogLogic.panelActions(
            catalogLoaded: catalog != nil,
            building: catalogBuilding(named: buildingName),
            fallbackGuide: regionGuideURL(for: buildingName) != nil
        )
    }

    func openGuide() {
        let name: String
        switch mode {
        case .building(let building): name = building.name
        case .result(let item): name = item.building
        default: return
        }
        guard let url = guideURL(for: name) else { return }
        present(BuildingVC(buildingName: name, url: url), animated: true)
    }

    /// "View rooms": the building's rooms by floor, opened on the selected room when there is one.
    func openRooms() {
        let name: String
        var number: String?
        switch mode {
        case .building(let building): name = building.name
        case .result(let item):
            name = item.building
            number = item.number
        default: return
        }
        guard let building = catalogBuilding(named: name), !building.rooms.isEmpty else { return }
        let rooms = BuildingRoomsVC(building: building, selectedNumber: number)
        // Both are called once the sheet has closed.
        rooms.onSelectRoom = { [weak self] room in
            AnalyticsManager.logSelect(.mapSelectRoom, type: .listItem, destinationID: building.key)
            let item = RoomItem(MapCatalogRoomMatch(building: building, room: room))
            self?.recordRecent(room: item)
            self?.selectResult(item)
            // A room that is on the indoor drawings opens the indoor map on it; any other room stays on the campus map.
            if IndoorMapStore.shared.locate(buildingID: building.seq, room: room.number) != nil {
                self?.openIndoor(building, room: room.number)
            }
        }
        rooms.onOpenIndoor = { [weak self] in self?.openIndoor(building, room: nil) }
        present(rooms, animated: true)
    }

    /// The indoor map of a building, on a room when one is given. Does nothing for a building without drawings.
    func openIndoor(_ building: MapCatalogBuilding, room: String?) {
        guard let indoor = IndoorMapVC.make(buildingID: building.seq, buildingName: building.name, room: room) else { return }
        AnalyticsManager.logSelect(.mapOpenIndoor, destinationID: building.key)
        navigationController?.pushViewController(indoor, animated: true)
    }

    func makeRouteBarButton() -> UIBarButtonItem {
        let button = UIBarButtonItem(
            image: UIImage(systemName: "arrow.triangle.turn.up.right.diamond"),
            primaryAction: UIAction { [weak self] _ in self?.openRoute() }
        )
        button.tintColor = SettingsStyle.Color.accent
        button.accessibilityLabel = String(localized: "map.route.title")
        button.accessibilityIdentifier = "map.route"
        return button
    }

    /// Route finding, with the selected building or room as the destination. Without the server catalog the
    /// building is looked up in the bundled data.
    func openRoute() {
        var destination: IndoorPlace?
        switch mode {
        case .building(let selected):
            destination = catalogBuilding(named: selected.name).map { IndoorPlace($0) }
                ?? IndoorMapStore.shared.place(buildingNamed: selected.name)
        case .result(let item):
            destination = catalogBuilding(named: item.building).map {
                IndoorPlace($0, room: MapCatalogRoom(name: item.name, number: item.number))
            } ?? IndoorMapStore.shared.place(buildingNamed: item.building, room: item.number)
        default:
            break
        }
        AnalyticsManager.logSelect(.mapOpenRoute)
        navigationController?.pushViewController(IndoorRouteVC(destination: destination), animated: true)
    }

    func moveToCampusCenter(animated: Bool = true) {
        mapView.setRegion(region(center: Self.campusCenter, zoom: MapSheetLogic.campusZoom), animated: animated)
    }

    func region(center: CLLocationCoordinate2D, zoom: Double) -> MKCoordinateRegion {
        let span = MapSheetLogic.span(zoom: zoom, size: mapView.bounds.size, latitude: center.latitude)
        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: span.latitudeDelta, longitudeDelta: span.longitudeDelta)
        )
    }
}

// MARK: My location

extension MapVC: @preconcurrency CLLocationManagerDelegate {
    /// Asks for permission when needed, then centres on the user keeping the zoom.
    /// Denied or unavailable: a toast, then the campus centre.
    func locateMe() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            pendingLocate = true
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            showToastMessage(image: nil, message: String(localized: "map.c.location_denied"))
            moveToCampusCenter()
        default:
            pendingLocate = true
            locationManager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pendingLocate else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            return
        case .denied, .restricted:
            pendingLocate = false
            showToastMessage(image: nil, message: String(localized: "map.c.location_denied"))
            moveToCampusCenter()
        default:
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard pendingLocate, let location = locations.last else { return }
        pendingLocate = false
        mapView.showsUserLocation = true
        mapView.setCenter(location.coordinate, animated: true)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        guard pendingLocate else { return }
        pendingLocate = false
        showToastMessage(image: nil, message: String(localized: "map.c.location_error"))
        moveToCampusCenter()
    }
}
