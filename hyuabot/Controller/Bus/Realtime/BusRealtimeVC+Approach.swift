//
//  BusRealtimeVC+Approach.swift
//  hyuabot
//
//  Opens the "버스 위치" sheet for a tapped realtime arrival row.
//

import UIKit

extension BusRealtimeVC {
    /// Only rows with a route ID are tappable (`BusApproachLogic.opensApproach`).
    func openApproachSheet(spec: BusRealtimeSectionSpec, row: BusArrivalRowModel) {
        guard let routeID = row.routeID else { return }
        presentOrShowDuoDetail(BusApproachVC(routeID: routeID, stopID: spec.stopID, routeName: row.route, stopName: spec.stopName))
    }

    #if DEBUG
        /// hyuabot://debug/bus-approach-sheet?routeID=&stopID=&route=&stop=&fixture=data|empty|error|loading.
        /// A fixture shows fake data; without one the live sheet opens (10-1 at the dormitory by default).
        func presentDebugApproach(query: (String) -> String?) {
            let routeID = query("routeID").flatMap(Int32.init) ?? 216_000_068
            let stopID = query("stopID").flatMap(Int32.init) ?? 216_000_383
            let vc = BusApproachVC(
                routeID: routeID, stopID: stopID, routeName: query("route") ?? "10-1",
                stopName: query("stop") ?? BusStopName.title(for: stopID)
            )
            vc.debugFixture = query("fixture").flatMap(BusApproachDebugFixture.Mode.init(rawValue:))
            presentOrShowDuoDetail(vc)
        }
    #endif
}
