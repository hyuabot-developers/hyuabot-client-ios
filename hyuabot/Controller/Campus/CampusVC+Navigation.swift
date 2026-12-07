//
//  CampusVC+Navigation.swift
//  hyuabot
//
//  Opening a tool, the tool tiles and the tools-grid coach mark.
//

import UIKit

extension CampusVC {
    // MARK: - Navigation

    func open(_ destination: CampusDestination, animated: Bool, logSelection: Bool = true) {
        if logSelection {
            AnalyticsManager.logSelect(
                .campusSelectTool,
                type: .listItem,
                name: destination.rawValue,
                destinationID: destination.rawValue
            )
        }
        let viewController: UIViewController
        switch destination {
        case .commuterBus:
            viewController = CommuterBusVC()
        case .map:
            viewController = MapVC()
        case .readingRoom:
            viewController = ReadingRoomVC()
        case .calendar:
            viewController = CalendarVC()
        case .contact:
            viewController = ContactVC()
        case .setting:
            viewController = SettingVC()
        case .inquiry:
            viewController = InquiryChatVC()
        case .donate:
            viewController = WebViewVC(url: URL(string: "https://qr.kakaopay.com/FWxVPo8iO")!)
        }
        // Unfolded Duo layout opens the tool in the right-hand detail pane (with a close button); phones push as before.
        navigationController?.pushOrShowDuoDetail(viewController, animated: animated)
    }

    /// A tool tile that opens its destination.
    func makeTile(_ tool: CampusTool) -> CampusToolTileControl {
        let tile: CampusToolTileControl
        let destination: CampusDestination
        switch tool {
        case .map:
            destination = .map
            tile = CampusToolTileControl(title: String(localized: "campus.c.map"), symbol: "map")
        case .readingRoom:
            destination = .readingRoom
            tile = CampusToolTileControl(title: String(localized: "campus.c.reading_room"), symbol: "book")
        case .contact:
            destination = .contact
            tile = CampusToolTileControl(title: String(localized: "campus.c.contact"), symbol: "phone")
        case .commuterBus:
            destination = .commuterBus
            tile = CampusToolTileControl(title: String(localized: "campus.c.commuter"), symbol: "bus")
        case .calendar:
            destination = .calendar
            tile = CampusToolTileControl(title: String(localized: "campus.c.calendar"), symbol: "calendar")
        }
        configure(tile, for: destination)
        return tile
    }

    func configure(_ control: UIControl, for destination: CampusDestination, identifier: Bool = true) {
        if identifier { control.accessibilityIdentifier = "campus.tool.\(destination.rawValue)" }
        control.addAction(UIAction { [weak self] _ in
            self?.open(destination, animated: true)
        }, for: .touchUpInside)
    }

    // MARK: - Coach mark

    /// Android Coachmarks.MENU: the tools grid, once the hero has settled so the grid no longer moves.
    func showCoachMarkIfNeeded() {
        coachMarkPending = true
        showCoachMarkIfReady()
    }

    func showCoachMarkIfReady() {
        guard coachMarkPending, state.hero != .loading, view.window != nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, self.coachMarkPending, self.view.window != nil else { return }
            self.scrollView.layoutIfNeeded()
            let shown = self.presentCoachMarks(pageId: "root.campus", items: [
                CoachMarkItem(
                    id: "campus.tools",
                    targetView: self.toolsGrid,
                    title: String(localized: "campus.c.coach_title"),
                    message: String(localized: "campus.c.coach_desc")
                )
            ])
            if shown || !CoachMarkManager.shared.shouldShowPage("root.campus") { self.coachMarkPending = false }
        }
    }
}
