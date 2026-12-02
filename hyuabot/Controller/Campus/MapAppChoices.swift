//
//  MapAppChoices.swift
//  hyuabot
//
//  Map apps offered by `CommuterMapChooserVC` (commuter stop sheet and inquiry office map).
//

import CoreLocation
import MapKit
import UIKit

@MainActor
enum MapAppChoices {
    /// Stable, non-localized identifiers passed to `onSelect` (used as the analytics `item_name`).
    enum App: String {
        case apple
        case naver
        case kakao
        case google
    }

    private struct Candidate {
        let app: App
        let name: String
        let symbol: String
        let color: UIColor
        let url: URL?
    }

    /// Apple Maps first, then the installed Naver, Kakao and Google map apps.
    /// `onSelect` runs before the chosen app opens.
    static func choices(
        name: String,
        coordinate: CLLocationCoordinate2D,
        onSelect: ((App) -> Void)? = nil
    ) -> [CommuterMapChoice] {
        let coordinateString = "\(coordinate.latitude),\(coordinate.longitude)"
        let openAppleMaps: @MainActor @Sendable () -> Void = {
            let appleItem = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
            appleItem.name = name
            guard !appleItem.openInMaps() else { return }
            var components = URLComponents(string: "http://maps.apple.com/")
            components?.queryItems = [
                URLQueryItem(name: "ll", value: coordinateString),
                URLQueryItem(name: "q", value: name),
            ]
            if let url = components?.url { UIApplication.shared.open(url) }
        }
        var choices = [CommuterMapChoice(
            name: String(localized: "commuter.map.apple"), symbol: "map.fill",
            brandColor: SettingsStyle.Color.link
        ) {
            onSelect?(.apple)
            openAppleMaps()
        }]

        var naver = URLComponents(string: "nmap://route/public")
        naver?.queryItems = [
            URLQueryItem(name: "dlat", value: String(coordinate.latitude)),
            URLQueryItem(name: "dlng", value: String(coordinate.longitude)),
            URLQueryItem(name: "dname", value: name),
            URLQueryItem(name: "appname", value: "net.jaram.hyuabot"),
        ]
        let candidates = [
            Candidate(
                app: .naver, name: String(localized: "commuter.map.naver"), symbol: "N",
                color: UIColor(red: 3 / 255, green: 199 / 255, blue: 90 / 255, alpha: 1), url: naver?.url
            ),
            Candidate(
                app: .kakao, name: String(localized: "commuter.map.kakao"), symbol: "K",
                color: UIColor(red: 254 / 255, green: 229 / 255, blue: 0, alpha: 1),
                url: URL(string: "kakaomap://route?ep=\(coordinateString)&by=PUBLICTRANSIT")
            ),
            Candidate(
                app: .google, name: String(localized: "commuter.map.google"), symbol: "G",
                color: UIColor(red: 66 / 255, green: 133 / 255, blue: 244 / 255, alpha: 1),
                url: URL(string: "comgooglemaps://?daddr=\(coordinateString)&directionsmode=transit")
            )
        ]
        choices += candidates.compactMap { candidate in
            guard let url = candidate.url, UIApplication.shared.canOpenURL(url) else { return nil }
            return CommuterMapChoice(name: candidate.name, symbol: candidate.symbol, brandColor: candidate.color) {
                onSelect?(candidate.app)
                UIApplication.shared.open(url) { success in
                    if !success { openAppleMaps() }
                }
            }
        }
        return choices
    }
}
