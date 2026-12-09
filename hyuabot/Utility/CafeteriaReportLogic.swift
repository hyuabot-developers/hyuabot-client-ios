//
//  CafeteriaReportLogic.swift
//  hyuabot
//
//  What the cafeteria report button may offer: today's menus of every meal that is serving now.
//

import Foundation

/// One serving meal of one cafeteria in the report sheet.
struct CafeteriaReportGroup: Equatable {
    let cafeteriaID: Int
    let name: String
    let meal: CafeteriaMeal
    let timeText: String?
    let rows: [CafeteriaMenuRowModel]
}

/// Whether the report button opens the sheet, and if not, which tooltip it shows.
enum CafeteriaReportAvailability: Equatable {
    case available([CafeteriaReportGroup])
    /// The menus are loading, or failed to load.
    case notLoaded
    /// Another date is selected; reports are only for today.
    case notToday
    /// Today has no meal serving right now.
    case noOpenMeal

    var groups: [CafeteriaReportGroup] {
        if case let .available(groups) = self { groups } else { [] }
    }

    var tooltip: String? {
        switch self {
        case .available: nil
        case .notLoaded: String(localized: "cafeteria.report.unavailable.loading")
        case .notToday: String(localized: "cafeteria.report.unavailable.not.today")
        case .noOpenMeal: String(localized: "cafeteria.report.unavailable.closed")
        }
    }
}

extension CafeteriaDisplayLogic {
    /// Reportable menus of every meal serving at `now`, whatever meal tab is selected, in meal then cafeteria order.
    /// - Parameter reports: Today's reports; pass them only when they are for today.
    static func reportGroups(
        from sources: [CafeteriaSource],
        now: Foundation.Date,
        calendar: Calendar = seoulCalendar,
        korean: Bool = isKoreanApp,
        reports: [CafeteriaMenuReportTarget: CafeteriaMenuReportSnapshot] = [:]
    ) -> [CafeteriaReportGroup] {
        var seen = Set<CafeteriaMenuReportTarget>()
        return CafeteriaMeal.allCases.flatMap { meal in
            cards(
                from: sources, meal: meal, showsStatus: true, now: now, calendar: calendar, korean: korean,
                reports: reports, acceptsReports: true
            ).compactMap { card -> CafeteriaReportGroup? in
                // A menu type naming two meals would list its rows twice; keep the first.
                let rows = card.rows.filter { row in
                    guard row.canReport, let target = row.target else { return false }
                    return seen.insert(target).inserted
                }
                guard !rows.isEmpty else { return nil }
                return CafeteriaReportGroup(cafeteriaID: card.seq, name: card.name, meal: meal, timeText: card.timeText, rows: rows)
            }
        }
    }

    static func reportAvailability(
        sources: [CafeteriaSource],
        isToday: Bool,
        isLoaded: Bool,
        now: Foundation.Date,
        calendar: Calendar = seoulCalendar,
        korean: Bool = isKoreanApp,
        reports: [CafeteriaMenuReportTarget: CafeteriaMenuReportSnapshot] = [:]
    ) -> CafeteriaReportAvailability {
        guard isToday else { return .notToday }
        guard isLoaded else { return .notLoaded }
        let groups = reportGroups(from: sources, now: now, calendar: calendar, korean: korean, reports: reports)
        return groups.isEmpty ? .noOpenMeal : .available(groups)
    }
}
