//
//  ShuttleTimetableData.swift
//  hyuabot
//

import Api
import Foundation
import RxRelay
import RxSwift

@MainActor
class ShuttleTimetableData {
    static let shared = ShuttleTimetableData()
    private init() {}
    // Shuttle Timetable Query
    let timetable = BehaviorRelay<[ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order]>(value: [])
    let weekdays = BehaviorRelay<[ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order]>(value: [])
    let weekends = BehaviorRelay<[ShuttleTimetablePageQuery.Data.Shuttle.Stop.Timetable.Order]>(value: [])
    let options = BehaviorRelay<ShuttleTimetableOptions?>(value: nil)
    let isLoading = BehaviorRelay<Bool>(value: false)
    /// Why the timetable is empty: Android ShuttleTimetableUi Failed / NoPeriod. `.ready` covers loaded data.
    let status = BehaviorRelay<ShuttleTimetableStatus>(value: .ready)
}

enum ShuttleTimetableStatus: Equatable {
    case ready
    case failed
    case noPeriod(Foundation.Date)
}
