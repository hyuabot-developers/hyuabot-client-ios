//
//  SubwayTimetableVC+Delays.swift
//  hyuabot
//

import Api
import UIKit

extension SubwayTimetableVC {
    /// The realtime arrivals carry the delay; refresh them with the realtime screen's 20 s cadence (the source's update
    /// interval) while visible.
    func startDelayRefresh() {
        delayTimer?.invalidate()
        fetchDelays()
        delayTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.fetchDelays() }
        }
    }

    func fetchDelays() {
        #if DEBUG
            if SubwayDebugFixture.activeMode != nil {
                let fixture = fixtureDelays()
                if fixture != delays {
                    delays = fixture
                    render()
                }
                return
            }
        #endif
        let keys = [(line == .line4 ? "K449" : "K251", heading == .up ? "up" : "down")] + (merged ? [("K251", "down")] : [])
        let inputs = keys.map {
            SubwayStationInput(stationID: $0.0, direction: [$0.1], weekdays: [today.apiValue], limit: .some(10))
        }
        Task {
            let response = try? await Network.shared.client.fetch(
                query: SubwayRealtimePageQuery(keys: inputs, language: LanguageManager.shared.apiLanguageTag),
                cachePolicy: .networkOnly,
                requestConfiguration: Network.pollingConfiguration
            )
            var result: [String: Int]?
            if let stations = response?.data?.subway {
                var delays: [String: Int] = [:]
                for entry in stations.flatMap({ $0.arrival.flatMap(\.entries) }) where entry.isRealtime {
                    if let number = entry.trainNumber, let delay = entry.delayMinutes { delays[number] = delay }
                }
                result = delays
            }
            await MainActor.run { self.applyDelays(result) }
        }
    }

    /// Applies a refresh and redraws only when something visible changed (the table is rebuilt on every render, which
    /// would also reset VoiceOver focus every 20 s). A failed fetch (nil) clears the delays instead of keeping stale ones,
    /// and the clock and service day keep moving: crossing 04:00 switches "today" to the new day type.
    private func applyDelays(_ result: [String: Int]?) {
        let newNow = Foundation.Date.now
        var changed = false
        let newToday = SubwayDayType.serviceDay(newNow)
        if newToday != today {
            if day == today {
                day = newToday
                expanded = false
            }
            today = newToday
            changed = true
        }
        let newDelays = result ?? [:]
        if newDelays != delays {
            delays = newDelays
            changed = true
        }
        if SubwayDisplayLogic.nowMinutes(newNow) != SubwayDisplayLogic.nowMinutes(now) { changed = true }
        now = newNow
        if changed { render() }
    }

    #if DEBUG
        /// Fixture train numbers are "F<minutes>" so the fixture delays can find their cells.
        func tagged(_ list: [SubwayTimetableDeparture]) -> [SubwayTimetableDeparture] {
            list.map {
                var departure = $0
                departure.trainNumber = "F\($0.minutes)"
                return departure
            }
        }

        /// The next four trains after "now": 17 and 12 minutes late, one on time, one late enough to cross the hour.
        func fixtureDelays() -> [String: Int] {
            let nowMinutes = SubwayDisplayLogic.nowMinutes(now)
            let list = (today == .weekdays ? weekdays : weekends).filter { $0.minutes >= nowMinutes }.prefix(4)
            return Dictionary(zip(list, [17, 12, 0, 40]).map { ("F\($0.0.minutes)", $0.1) }, uniquingKeysWith: { first, _ in first })
        }
    #endif
}
