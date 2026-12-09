//
//  CafeteriaVC+ReportFAB.swift
//  hyuabot
//

import UIKit

extension CafeteriaVC {
    /// Computed from the clock on every call: nothing re-renders the screen when a meal opens.
    func reportAvailability() -> CafeteriaReportAvailability {
        let selectedDate = CafeteriaData.shared.feedDate.value
        let dateKey = selectedDate.toLocalDateString()
        let isToday = CafeteriaDisplayLogic.seoulCalendar.isDate(selectedDate, inSameDayAs: today)
        return CafeteriaDisplayLogic.reportAvailability(
            sources: sources,
            isToday: isToday,
            isLoaded: !isLoading && !loadFailed && loadedDate == dateKey,
            now: now,
            reports: reports?.date == dateKey ? reports?.reports ?? [:] : [:]
        )
    }

    func updateReportFAB() {
        reportFAB.unavailableReason = reportAvailability().tooltip
    }

    func reportFABTapped() {
        let availability = reportAvailability()
        reportFAB.unavailableReason = availability.tooltip
        guard case let .available(groups) = availability else {
            if let tooltip = availability.tooltip { reportFAB.showTooltip(tooltip) }
            return
        }
        AnalyticsManager.logSelect(.cafeteriaReportOpen)
        let sheet = CafeteriaReportSheetVC(groups: groups) { [weak self] target, kind, withdraw in
            self?.sendReport(kind, for: target, withdraw: withdraw)
        }
        presentOrShowDuoDetail(sheet)
    }
}
