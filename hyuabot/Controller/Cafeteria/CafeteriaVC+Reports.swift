//
//  CafeteriaVC+Reports.swift
//  hyuabot
//

import UIKit

extension CafeteriaVC {
    @objc
    func refreshReportsOnForeground() {
        renderIfCardsChanged()
        refreshReports()
        refreshMenusIfStale()
    }

    /// Reports exist only for today; a failed fetch keeps the menu as it is and shows no report lines.
    func refreshReports() {
        #if DEBUG
            guard CafeteriaDebugFixture.activeMode == nil else { return }
        #endif
        let selectedDate = CafeteriaData.shared.feedDate.value
        guard CafeteriaDisplayLogic.seoulCalendar.isDate(selectedDate, inSameDayAs: today) else { return }
        let campusID = campusID
        let generation = reportGeneration
        reportTask?.cancel()
        reportTask = Task {
            let fetched = await CafeteriaReportService.fetch(campusID: campusID)
            guard !Task.isCancelled, let fetched else { return }
            await MainActor.run {
                // A report was sent or applied meanwhile, so this may predate it: fetch again instead.
                guard generation == self.reportGeneration else { return self.refreshReports() }
                self.apply(reports: fetched)
            }
        }
    }

    private func apply(reports updated: CafeteriaReportService.Reports) {
        // Rebuilding the cards restarts row translation, so an unchanged poll must not render.
        guard updated != reports else { return }
        reports = updated
        renderIfCardsChanged()
    }

    func sendReport(_ kind: CafeteriaReportKind, for target: CafeteriaMenuReportTarget, withdraw: Bool) {
        let reported: AnalyticsItem = kind == .soldOut ? .cafeteriaReportSoldOut : .cafeteriaReportChanged
        let event: AnalyticsItem = withdraw ? .cafeteriaReportWithdraw : reported
        AnalyticsManager.logSelect(event)
        let container: UIView = navigationController?.view ?? view
        // A fetch that started before this report would land with the row's old state; the reply below is newer.
        reportTask?.cancel()
        reportGeneration += 1
        let todayKey = today.toLocalDateString()
        Task {
            let result = await CafeteriaReportService.send(kind, for: target, withdraw: withdraw)
            await MainActor.run {
                switch result {
                case let .success(snapshot):
                    if let current = reports, current.date == todayKey {
                        var entries = current.reports
                        entries[target] = snapshot
                        reportGeneration += 1
                        apply(reports: CafeteriaReportService.Reports(date: current.date, reports: entries))
                    } else {
                        refreshReports()
                    }
                    SettingsToastView.show(
                        message: String(localized: withdraw ? "cafeteria.report.toast.withdrawn" : "cafeteria.report.toast.sent"),
                        in: container
                    )
                case .failure(.menuNotFound):
                    // The menu changed since it was cached; load the current one so the stale row disappears.
                    SettingsToastView.show(message: String(localized: "cafeteria.report.toast.menu.changed"), in: container, icon: .none)
                    let selected = CafeteriaData.shared.feedDate.value
                    if CafeteriaDisplayLogic.seoulCalendar.isDate(selected, inSameDayAs: today) {
                        loadMenus(for: selected, cachePolicy: .networkOnly)
                    } else {
                        refreshCachedMenus(for: today)
                    }
                    refreshReports()
                case .failure(.rateLimited):
                    SettingsToastView.show(message: String(localized: "cafeteria.report.toast.rate.limited"), in: container, icon: .none)
                case .failure(.failed):
                    SettingsToastView.show(message: String(localized: "cafeteria.report.toast.failed"), in: container, icon: .none)
                }
            }
        }
    }
}
