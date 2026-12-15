//
//  SubwayTransferItem.swift
//  hyuabot
//

import Api

struct SubwayTransferItem {
    let take: SubwayRealtimePageQuery.Data.Subway.Arrival.Entry
    let transfer: SubwayRealtimePageQuery.Data.Subway.Arrival.Entry?
    let transferWaitMinutes: Int?
}

extension SubwayTransferItem {
    init(route: SubwayOidoTransfer.Route<SubwayRealtimePageQuery.Data.Subway.Arrival.Entry>) {
        self.init(take: route.take, transfer: route.transfer, transferWaitMinutes: route.waitMinutes)
    }
}
