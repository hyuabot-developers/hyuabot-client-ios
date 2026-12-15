//
//  SubwayOidoTransfer.swift
//  hyuabot
//

import Foundation

/// 빠른 환승 경로 계산. Android `SubwayTransferLogic`과 같은 규칙이다(바꿀 때는 두 플랫폼을 함께 바꾼다).
///
/// 왕십리 ↔ 인천 직통은 배차가 길고, 수인분당선 인천 ↔ 오이도 · 4호선 오이도 ↔ 서울은 자주 다닌다.
/// 직통을 기다리는 대신 오이도에서 갈아타 더 일찍 닿는 경로를 직통 경로와 함께 보여 준다.
///
/// 공통 규칙
/// - 목록에 직통으로 보이는 열차는 실시간뿐이다. 환승이 직통보다 빠른지 따질 때는 시간표 직통도 쓴다.
/// - 환승 경로는 둘째 열차가 다음 직통보다 오이도를 먼저 떠날 때만 남긴다.
/// - 같은 둘째 열차로 이어지는 환승 경로는 가장 늦게 타는 하나만 남긴다.
/// - 탑승 시각 순으로 `maxRoutes`개까지.
enum SubwayOidoTransfer {
    static let oidoStationID = "K258"
    static let oidoLine4StationID = "K456"
    static let hanyangStationID = "K251"
    /// 한대앞 ↔ 오이도 승차 시간(시간표 기준). 두 역의 분(分) 값을 비교할 때 더한다.
    static let hanyangOidoRideMinutes = 19
    /// 오이도에서 갈아타는 여유. 4호선과 수인분당선이 같은 승강장 건너편이라 두지 않는다.
    static let transferBufferMinutes = 0
    /// 한 방향에 보여 줄 경로 수(Android `SubwayDisplayLogic.MAX_TRANSFER_ROUTES`와 같다).
    static let maxRoutes = 4

    struct Route<Entry> {
        let take: Entry
        let transfer: Entry?
        let waitMinutes: Int?
    }

    /// API 항목에서 계산에 필요한 값을 꺼내는 방법.
    struct Fields<Entry> {
        let minutes: (Entry) -> Int
        let terminalID: (Entry) -> String
        let originID: (Entry) -> String?
        let isRealtime: (Entry) -> Bool
        let trainNumber: (Entry) -> String?
    }

    /// 한대앞 출발 → 인천 방면.
    /// 직통: 한대앞(K251) 수인분당선 하행 중 오이도 너머(K2xx > K258)까지 가는 열차.
    /// 환승: 4호선(K449) 하행 오이도(K456)행 → 오이도(K258) 수인분당선 하행 중 오이도 너머까지 가는 열차.
    /// 둘째 열차는 오이도에서 출발하는 열차다(직통은 따라잡을 수 없으니 둘째 열차가 될 수 없다).
    /// 시간표 항목은 출발역(K258)으로 고른다. 실시간 항목은 출발역이 없으니, 한대앞 직통과 열차번호가 같으면 빼고
    /// 나머지는 "다음 직통보다 먼저" 규칙에 맡긴다.
    static func toIncheon<Entry>(
        campusLine4Down: [Entry],
        campusSuinDown: [Entry],
        oidoSuinDown: [Entry],
        fields: Fields<Entry>
    ) -> [Route<Entry>] {
        let minutes = fields.minutes
        let directs = sortedByMinutes(campusSuinDown, fields).filter { goesPastOido(fields.terminalID($0)) }
        let directTrainNumbers = Set(directs.compactMap(fields.trainNumber))
        let secondLegs = sortedByMinutes(oidoSuinDown, fields).filter {
            guard goesPastOido(fields.terminalID($0)) else { return false }
            guard fields.isRealtime($0) else { return fields.originID($0) == oidoStationID }
            guard let number = fields.trainNumber($0) else { return true }
            return !directTrainNumbers.contains(number)
        }
        let transfers: [Route<Entry>] = campusLine4Down
            .filter { fields.terminalID($0) == oidoLine4StationID }
            .compactMap { take in
                let atOido = minutes(take) + hanyangOidoRideMinutes
                guard let leg = secondLegs.first(where: { minutes($0) >= atOido + transferBufferMinutes }) else { return nil }
                // 같은 분에 오는 직통도 '다음 직통'으로 본다(그 직통 자신이 둘째 열차로 짝지어지지 않게).
                if let nextDirect = directs.first(where: { minutes($0) >= minutes(take) }),
                   minutes(leg) >= minutes(nextDirect) + hanyangOidoRideMinutes {
                    return nil
                }
                return Route(take: take, transfer: leg, waitMinutes: minutes(leg) - atOido)
            }
        return merge(directs: directs.filter(fields.isRealtime), transfers: transfers, fields: fields)
    }

    /// 인천 출발 → 한대앞 방면. 오이도(K258) 수인분당선 상행 기준이다.
    /// 직통: 종착이 한대앞(K251) 이하인 열차. 오이도에서 출발하는 열차(시간표상 출발역 K258)는 인천 쪽에서 탈 수 없으니 뺀다.
    /// 환승: 오이도 종착 열차(실시간) → 4호선 오이도(K456) 상행.
    static func toHanyang<Entry>(
        oidoSuinUp: [Entry],
        oidoLine4Up: [Entry],
        fields: Fields<Entry>
    ) -> [Route<Entry>] {
        let minutes = fields.minutes
        let arrivals = sortedByMinutes(oidoSuinUp, fields)
        let directs = arrivals.filter {
            reachesHanyang(fields.terminalID($0)) && fields.originID($0) != oidoStationID
        }
        let departures = sortedByMinutes(oidoLine4Up, fields)
        let transfers: [Route<Entry>] = arrivals
            .filter { fields.isRealtime($0) && fields.terminalID($0) == oidoStationID }
            .compactMap { take in
                guard let leg = departures.first(where: { minutes($0) >= minutes(take) + transferBufferMinutes }) else {
                    return nil
                }
                if let nextDirect = directs.first(where: { minutes($0) >= minutes(take) }),
                   minutes(leg) >= minutes(nextDirect) {
                    return nil
                }
                return Route(take: take, transfer: leg, waitMinutes: minutes(leg) - minutes(take))
            }
        return merge(directs: directs.filter(fields.isRealtime), transfers: transfers, fields: fields)
    }

    private static func goesPastOido(_ terminalID: String) -> Bool {
        terminalID.hasPrefix("K2") && terminalID > oidoStationID
    }

    private static func reachesHanyang(_ terminalID: String) -> Bool {
        terminalID.hasPrefix("K2") && terminalID <= hanyangStationID
    }

    /// 분 순으로 정렬하되 같은 분이면 API 순서를 지킨다.
    private static func sortedByMinutes<Entry>(_ entries: [Entry], _ fields: Fields<Entry>) -> [Entry] {
        entries.enumerated()
            .sorted { lhs, rhs in
                let lhsMinutes = fields.minutes(lhs.element)
                let rhsMinutes = fields.minutes(rhs.element)
                return lhsMinutes == rhsMinutes ? lhs.offset < rhs.offset : lhsMinutes < rhsMinutes
            }
            .map(\.element)
    }

    /// 같은 둘째 열차로 이어지면 늦게 타는 경로가 기다림이 적으므로 그것만 남기고, 직통과 합쳐 탑승 순으로 `maxRoutes`개까지 고른다.
    /// 같은 열차인지는 분 · 종착 · 열차번호로 가린다(Android의 data class 비교와 같은 효과).
    private static func merge<Entry>(directs: [Entry], transfers: [Route<Entry>], fields: Fields<Entry>) -> [Route<Entry>] {
        var latestByLeg: [String: Route<Entry>] = [:]
        var order: [String] = []
        for route in transfers {
            guard let leg = route.transfer else { continue }
            let key = "\(fields.minutes(leg))|\(fields.terminalID(leg))|\(fields.trainNumber(leg) ?? "")"
            if let existing = latestByLeg[key] {
                if fields.minutes(route.take) > fields.minutes(existing.take) { latestByLeg[key] = route }
            } else {
                latestByLeg[key] = route
                order.append(key)
            }
        }
        let routes = directs.map { Route(take: $0, transfer: nil, waitMinutes: nil) } + order.compactMap { latestByLeg[$0] }
        return routes.enumerated()
            .sorted { lhs, rhs in
                let lhsMinutes = fields.minutes(lhs.element.take)
                let rhsMinutes = fields.minutes(rhs.element.take)
                return lhsMinutes == rhsMinutes ? lhs.offset < rhs.offset : lhsMinutes < rhsMinutes
            }
            .prefix(maxRoutes)
            .map(\.element)
    }
}
