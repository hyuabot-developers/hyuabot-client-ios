//
//  MapData.swift
//  hyuabot
//

import Api
import Foundation
import CoreGraphics
import RxRelay
import RxSwift

/// A building on the map. Region results carry the guide URL; search results do not (MapPageSearchQuery has no `url`).
struct MapBuilding: Equatable, Hashable {
    let name: String
    let latitude: Double
    let longitude: Double
    let url: String?

    init(name: String, latitude: Double, longitude: Double, url: String? = nil) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.url = url
    }

    init(_ building: MapPageQuery.Data.Building) {
        self.init(name: building.name, latitude: building.latitude, longitude: building.longitude, url: building.url)
    }

    var guideURL: URL? { MapSheetLogic.guideURL(url) }
}

/// Search results inside the sheet: buildings whose name contains the query, then the rooms the server returned.
struct MapSearchResults: Equatable {
    let buildings: [MapBuilding]
    let rooms: [RoomItem]

    var isEmpty: Bool { buildings.isEmpty && rooms.isEmpty }
}

enum MapSearchState: Equatable {
    case idle
    case loading
    case done(MapSearchResults)
    case failed
}

/// Sheet heights and search helpers shared with Android's MapLogic.kt.
enum MapSheetLogic {
    static let collapsedHeight: CGFloat = 260
    static let expandedTopGap: CGFloat = 8
    static let searchDebounceMilliseconds = 300
    static let skeletonRowCount = 5
    /// Android opens on, and falls back to, the campus centre at zoom 16; a room result uses zoom 17.
    static let campusZoom: Double = 16
    static let resultZoom: Double = 17
    /// Kept only as the initial camera before the map has a size; replaced by the zoom-16 region on first layout.
    static let campusDistance: Double = 4000
    /// Android caps the cluster zoom at 18, which is one step (half the distance) past the room zoom.
    static let minimumClusterDistance: Double = 500
    /// Android zooms a tapped cluster in by 1.5 levels.
    static let clusterZoomStep: Double = 1.5

    static func expandedHeight(containerHeight: CGFloat, topInset: CGFloat) -> CGFloat {
        max(collapsedHeight + 1, containerHeight - topInset - expandedTopGap)
    }

    /// Empty → nil (button disabled); no scheme → https.
    static func guideURL(_ raw: String?) -> URL? {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else { return nil }
        let full = trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") ? trimmed : "https://\(trimmed)"
        return URL(string: full)
    }

    static func matchBuildings(keyword: String, in buildings: [MapBuilding]) -> [MapBuilding] {
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return [] }
        var seen = Set<String>()
        return buildings.filter { building in
            guard seen.insert(building.name).inserted else { return false }
            return building.name.range(of: key, options: .caseInsensitive) != nil
        }
    }

    /// Points per world width at zoom 0. Measured side by side, Naver's zoom 16 shows half the width a 256pt
    /// Web-Mercator tile would (one level closer), so 512 makes iOS show the same area as Android.
    static let tileSize: Double = 512

    /// Naver zoom → span for a map of `size` points, so iOS shows the same area as Android.
    static func span(zoom: Double, size: CGSize, latitude: Double) -> (latitudeDelta: Double, longitudeDelta: Double) {
        guard size.width > 0, size.height > 0 else { return (0, 0) }
        let longitudeDelta = 360 / pow(2, zoom) * Double(size.width) / tileSize
        let latitudeDelta = longitudeDelta * Double(size.height / size.width) * cos(latitude * .pi / 180)
        return (latitudeDelta, longitudeDelta)
    }

    static func clusterDistance(from current: Double) -> Double {
        max(minimumClusterDistance, current / pow(2, clusterZoomStep))
    }

    static func resultLabel(building: String, numberText: String) -> String {
        "\(building.trimmingCharacters(in: .whitespacesAndNewlines)) \(numberText)".trimmingCharacters(in: .whitespaces)
    }
}

@MainActor
class MapData {
    static let shared = MapData()
    /// Buildings in the last fetched map region.
    let buildingResult = BehaviorRelay<[MapBuilding]>(value: [])
}
