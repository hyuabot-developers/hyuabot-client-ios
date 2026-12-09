//
//  CafeteriaReportService.swift
//  hyuabot
//

import Api
import Apollo
import Foundation

/// Today's cafeteria menu reports over GraphQL. Reports are always fetched from the network; they change minute to minute.
enum CafeteriaReportService {
    enum Failure: Error, Equatable {
        case menuNotFound
        case rateLimited
        case failed
    }

    struct Reports: Equatable {
        /// The service date (`yyyy-MM-dd`, Seoul) the reports belong to.
        let date: String
        let reports: [CafeteriaMenuReportTarget: CafeteriaMenuReportSnapshot]
    }

    /// The anonymous installation ID the app already shares with shuttle presence and inquiries.
    static var installationID: String {
        let key = "shuttlePresence.anonymousInstallationId"
        if let stored = UserDefaults.standard.string(forKey: key) {
            return stored
        }
        let generated = UUID().uuidString.lowercased()
        UserDefaults.standard.set(generated, forKey: key)
        return generated
    }

    static func fetch(campusID: Int) async -> Reports? {
        let query = CafeteriaReportsQuery(campusID: Int32(campusID), installationID: .some(installationID))
        guard let data = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly).data else { return nil }
        let entries = data.cafeteriaReports.reports.map { ($0.fragments.cafeteriaMenuReportFields) }
        return Reports(
            date: data.cafeteriaReports.date,
            reports: Dictionary(entries.map { (target(of: $0), snapshot(of: $0)) }, uniquingKeysWith: { first, _ in first })
        )
    }

    static func send(
        _ kind: CafeteriaReportKind,
        for target: CafeteriaMenuReportTarget,
        withdraw: Bool
    ) async -> Result<CafeteriaMenuReportSnapshot, Failure> {
        let input = CafeteriaMenuReportInput(
            installationId: installationID,
            cafeteriaId: Int32(target.cafeteriaID),
            type: target.type,
            food: target.food,
            kind: .init(kind == .soldOut ? .soldOut : .changed)
        )
        let payload: (report: CafeteriaMenuReportFields?, error: GraphQLEnum<CafeteriaMenuReportError>?)?
        if withdraw {
            let data = try? await Network.shared.client.perform(mutation: WithdrawCafeteriaMenuReportMutation(input: input)).data
            let result = data?.withdrawCafeteriaMenuReport
            payload = result.map { ($0.report?.fragments.cafeteriaMenuReportFields, $0.error) }
        } else {
            let data = try? await Network.shared.client.perform(mutation: ReportCafeteriaMenuMutation(input: input)).data
            let result = data?.reportCafeteriaMenu
            payload = result.map { ($0.report?.fragments.cafeteriaMenuReportFields, $0.error) }
        }
        return result(report: payload?.report.map(snapshot(of:)), error: payload?.error?.value)
    }

    static func result(report: CafeteriaMenuReportSnapshot?, error: CafeteriaMenuReportError?) -> Result<CafeteriaMenuReportSnapshot, Failure> {
        if let report { return .success(report) }
        switch error {
        case .menuNotFound: return .failure(.menuNotFound)
        case .rateLimited: return .failure(.rateLimited)
        default: return .failure(.failed)
        }
    }

    private static func target(of fields: CafeteriaMenuReportFields) -> CafeteriaMenuReportTarget {
        CafeteriaMenuReportTarget(cafeteriaID: fields.cafeteriaId, type: fields.type, food: fields.food)
    }

    private static func snapshot(of fields: CafeteriaMenuReportFields) -> CafeteriaMenuReportSnapshot {
        let soldOut = fields.soldOut, changed = fields.changed
        return CafeteriaMenuReportSnapshot(
            soldOut: CafeteriaReportKindState(visible: soldOut.visible, confirmed: soldOut.confirmed, count: soldOut.count),
            changed: CafeteriaReportKindState(visible: changed.visible, confirmed: changed.confirmed, count: changed.count),
            mine: Set(fields.mine.compactMap { CafeteriaReportKind(rawValue: $0.rawValue) })
        )
    }
}
