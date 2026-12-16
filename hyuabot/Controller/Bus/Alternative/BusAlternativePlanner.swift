//
//  BusAlternativePlanner.swift
//  hyuabot
//

import Foundation

/// Builds each leg from the snapshot; every time is in whole minutes from now.
struct BusAlternativePlanner {
    typealias Step = (Int) -> BusAlternativeLeg?

    let snapshot: BusAlternativeSnapshot

    /// Runs the steps in order; each gets the previous leg's arrival. Nil when any leg has no service.
    func chain(to destination: BusAlternativePlace, _ steps: [Step]) -> BusAlternativeOption? {
        var legs: [BusAlternativeLeg] = []
        var arrival = 0
        for step in steps {
            guard let leg = step(arrival) else { return nil }
            legs.append(leg)
            arrival = leg.arrive
        }
        return legs.isEmpty ? nil : BusAlternativeOption(legs: legs, destination: destination)
    }

    func shuttle(query: String, board: String, alight: String, from: BusAlternativePlace, earliest: Int) -> BusAlternativeLeg? {
        let trips = (snapshot.shuttle[query] ?? []).compactMap { trip -> (Int, Int)? in
            guard let depart = trip.stops[board], let arrive = trip.stops[alight], arrive > depart, depart >= earliest else { return nil }
            return (depart, arrive)
        }
        // A later direct trip can beat an earlier circulating one, so pick by arrival.
        guard let soonest = trips.min(by: { ($0.1, $0.0) < ($1.1, $1.0) }) else { return nil }
        let (depart, arrive) = soonest
        return BusAlternativeLeg(mode: .shuttle, from: from, depart: depart, arrive: arrive, isRealtime: false, isEstimated: false)
    }

    func subway(
        _ mode: BusAlternativeMode, _ station: String, _ direction: String, to target: String,
        from: BusAlternativePlace, earliest: Int
    ) -> BusAlternativeLeg? {
        let departures = snapshot.subway[BusAlternativeSnapshot.subwayKey(station, direction)] ?? []
        guard let start = minutes(of: station), let end = minutes(of: target) else { return nil }
        let candidate = departures
            .filter { $0.minutes >= earliest }
            .filter { BusAlternativeRoute.reaches(terminalID: $0.terminalID, target: target, direction: direction) }
            .min { $0.minutes < $1.minutes }
        guard let train = candidate else { return nil }
        return BusAlternativeLeg(
            mode: mode, from: from, depart: train.minutes, arrive: train.minutes + abs(end - start),
            isRealtime: train.isRealtime, isEstimated: false
        )
    }

    func bus(
        _ routes: [(Int32, String)], at stop: Int32, from: BusAlternativePlace, to destination: Int32?,
        estimatedRide: Int? = nil, earliest: Int
    ) -> BusAlternativeLeg? {
        struct Pick {
            let name: String
            let departure: BusAlternativeSnapshot.BusDeparture
            let ride: Int
            var arrive: Int {
                departure.minutes + ride
            }
        }
        var best: Pick?
        for (route, name) in routes {
            let departures = (snapshot.bus[BusAlternativeSnapshot.busKey(route: route, stop: stop)] ?? [])
                .filter { $0.minutes >= earliest }
            for departure in departures {
                guard let ride = destination.flatMap({ departure.travel[$0] }) ?? estimatedRide else { continue }
                let pick = Pick(name: name, departure: departure, ride: ride)
                if let current = best, current.arrive <= pick.arrive {
                    continue
                }
                best = pick
            }
        }
        guard let best else { return nil }
        return BusAlternativeLeg(
            mode: .bus(best.name), from: from, depart: best.departure.minutes, arrive: best.arrive,
            isRealtime: best.departure.isRealtime, isEstimated: estimatedRide != nil
        )
    }

    func line2(from: BusAlternativePlace, to stop: BusSeoulTargetStop, earliest: Int) -> BusAlternativeLeg? {
        let depart = earliest + BusAlternativeRoute.line2Wait
        return BusAlternativeLeg(
            mode: .line2, from: from, depart: depart, arrive: depart + BusAlternativeRoute.line2RideMinutes(to: stop),
            isRealtime: false, isEstimated: true
        )
    }

    func walk(from: BusAlternativePlace, minutes: Int, earliest: Int) -> BusAlternativeLeg {
        BusAlternativeLeg(mode: .walk, from: from, depart: earliest, arrive: earliest + minutes, isRealtime: false, isEstimated: false)
    }

    private func minutes(of station: String) -> Int? {
        snapshot.stationMinutes[station] ?? BusAlternativeRoute.fallbackStationMinutes[station]
    }
}
