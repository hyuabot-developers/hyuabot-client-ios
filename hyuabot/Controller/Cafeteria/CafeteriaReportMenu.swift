//
//  CafeteriaReportMenu.swift
//  hyuabot
//
//  The report choices for one menu row, shared by the row's long-press menu, its VoiceOver actions and the report sheet.
//

import UIKit

@MainActor
enum CafeteriaReportMenu {
    typealias Handler = (CafeteriaMenuReportTarget, CafeteriaReportKind, Bool) -> Void

    struct Action {
        let title: String
        let image: String
        let destructive: Bool
        let perform: () -> Void
    }

    /// One action per kind: report it, or withdraw the caller's own report.
    static func actions(for row: CafeteriaMenuRowModel, handler: @escaping Handler) -> [Action] {
        guard let target = row.target else { return [] }
        let mine = row.report?.mine ?? []
        return CafeteriaReportKind.allCases.map { kind in
            let withdraw = mine.contains(kind)
            let title: String = switch (kind, withdraw) {
            case (.soldOut, false): String(localized: "cafeteria.report.action.soldout")
            case (.changed, false): String(localized: "cafeteria.report.action.changed")
            case (.soldOut, true): String(localized: "cafeteria.report.action.withdraw.soldout")
            case (.changed, true): String(localized: "cafeteria.report.action.withdraw.changed")
            }
            let image = withdraw ? "arrow.uturn.backward" : (kind == .soldOut ? "xmark.circle" : "arrow.triangle.2.circlepath")
            return Action(title: title, image: image, destructive: withdraw) { handler(target, kind, withdraw) }
        }
    }

    static func menu(for row: CafeteriaMenuRowModel, title: String? = nil, handler: @escaping Handler) -> UIMenu {
        UIMenu(
            title: title ?? String(localized: "cafeteria.report.menu.title"),
            children: actions(for: row, handler: handler).map { action in
                UIAction(
                    title: action.title,
                    image: UIImage(systemName: action.image),
                    attributes: action.destructive ? .destructive : []
                ) { _ in action.perform() }
            }
        )
    }

    static func accessibilityActions(for row: CafeteriaMenuRowModel, handler: @escaping Handler) -> [UIAccessibilityCustomAction] {
        actions(for: row, handler: handler).map { action in
            UIAccessibilityCustomAction(name: action.title) { _ in action.perform(); return true }
        }
    }
}
