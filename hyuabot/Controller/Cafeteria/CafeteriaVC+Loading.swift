//
//  CafeteriaVC+Loading.swift
//  hyuabot
//

import Api
import Apollo
import UIKit

extension CafeteriaVC {
    var campusID: Int {
        UserDefaults.standard.integer(forKey: "campusID") == 0 ? 2 : UserDefaults.standard.integer(forKey: "campusID")
    }

    func loadMenus(for feedDate: Foundation.Date, cachePolicy: CachePolicy.Query.SingleResponse) {
        // Seoul date with a fixed POSIX/ISO calendar so device locale and time zone cannot shift it.
        let date = feedDate.toLocalDateString()
        let campusID = campusID
        fetchTask?.cancel()
        menuRefreshTask?.cancel()
        fetchTask = Task {
            let response = try? await Network.shared.client.fetch(
                query: CafeteriaPageQuery(date: date, campusID: Int32(campusID)),
                cachePolicy: cachePolicy
            )
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if let data = response?.data {
                    self.sources = data.cafeteria.map(CafeteriaSource.init)
                    self.loadedDate = date
                    self.loadFailed = false
                    if response?.source == .server, date == self.today.toLocalDateString() {
                        self.menusCheckedAt = .now
                    }
                } else if self.loadedDate != date {
                    // Another day's menus must not stay on screen, so a failed load of a new day shows the error.
                    self.sources = []
                    self.loadFailed = true
                }
                CafeteriaData.shared.isLoading.accept(false)
                self.isLoading = false
                self.render()
                self.refreshMenusIfStale()
            }
        }
    }

    /// Fetches today's menus again in the background, so photos uploaded after the menus were cached appear.
    /// A failed refresh keeps what is on screen.
    func refreshMenusIfStale() {
        #if DEBUG
            guard CafeteriaDebugFixture.activeMode == nil else { return }
        #endif
        let selectedDate = CafeteriaData.shared.feedDate.value
        let date = selectedDate.toLocalDateString()
        guard !isLoading, loadedDate == date, CafeteriaDisplayLogic.seoulCalendar.isDate(selectedDate, inSameDayAs: today),
              CafeteriaDisplayLogic.shouldRefreshMenus(checkedAt: menusCheckedAt, now: .now) else { return }
        menusCheckedAt = .now
        let query = CafeteriaPageQuery(date: date, campusID: Int32(campusID))
        menuRefreshTask?.cancel()
        menuRefreshTask = Task {
            guard let data = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly).data,
                  !Task.isCancelled else { return }
            await MainActor.run {
                guard self.loadedDate == date else { return }
                self.sources = data.cafeteria.map(CafeteriaSource.init)
                self.renderIfCardsChanged()
            }
        }
    }

    func currentCards() -> [CafeteriaCardModel] {
        let selectedDate = CafeteriaData.shared.feedDate.value
        let isToday = CafeteriaDisplayLogic.seoulCalendar.isDate(selectedDate, inSameDayAs: today)
        // Reports only belong to the day the server says they are for, never to whatever date is selected.
        let dayReports = reports?.date == selectedDate.toLocalDateString() ? reports?.reports ?? [:] : [:]
        return CafeteriaDisplayLogic.cards(
            from: sources,
            meal: selectedMeal,
            showsStatus: isToday,
            now: now,
            reports: dayReports,
            acceptsReports: isToday
        )
    }

    func startClock() {
        clockTimer?.invalidate()
        clockDay = today
        clockTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.clockTicked() }
        }
    }

    private func clockTicked() {
        renderIfCardsChanged()
        refreshMenusIfStale()
        // Tomorrow picked at night becomes today at midnight; its reports were never fetched.
        guard clockDay != today else { return }
        clockDay = today
        refreshReports()
    }

    /// Refreshes the cached menus of a day that is not on screen, so the stale rows are gone when it is selected.
    func refreshCachedMenus(for day: Foundation.Date) {
        let query = CafeteriaPageQuery(date: day.toLocalDateString(), campusID: Int32(campusID))
        Task { _ = try? await Network.shared.client.fetch(query: query, cachePolicy: .networkOnly) }
    }

    func stopClock() {
        clockTimer?.invalidate()
        clockTimer = nil
    }

    /// Opening status, and with it which rows can be reported, moves with the clock; re-render when it has.
    func renderIfCardsChanged() {
        // The FAB follows every meal, not only the selected tab's cards, so it updates even when they are unchanged.
        updateReportFAB()
        guard !isLoading, currentCards() != lastRenderedCards else { return }
        render()
    }
}
