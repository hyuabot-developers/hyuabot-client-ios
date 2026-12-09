//
//  CafeteriaMenuCardView+Report.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Menu report controls on a cafeteria card: the row's report button, long-press menu, VoiceOver actions and report lines.
extension CafeteriaMenuCardView: UIContextMenuInteractionDelegate {
    /// Adds the report button, long-press menu and VoiceOver actions to a reportable row; returns the button.
    func addReportControls(to container: UIView, row: CafeteriaMenuRowModel, mainText: String, index: Int) -> UIButton? {
        guard row.canReport else { return nil }
        let button = makeReportButton(row, mainText: mainText)
        container.addSubview(button)
        button.snp.makeConstraints { make in
            make.trailing.equalToSuperview().offset(10); make.centerY.equalToSuperview(); make.size.equalTo(44)
        }
        container.addInteraction(UIContextMenuInteraction(delegate: self))
        container.tag = index
        container.accessibilityCustomActions = reportActions(for: row).map { action in
            UIAccessibilityCustomAction(name: action.title) { _ in action.perform(); return true }
        }
        return button
    }

    struct ReportAction {
        let title: String
        let image: String
        let destructive: Bool
        let perform: () -> Void
    }

    /// One action per kind: report it, or withdraw the caller's own report.
    func reportActions(for row: CafeteriaMenuRowModel) -> [ReportAction] {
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
            return ReportAction(title: title, image: image, destructive: withdraw) { [weak self] in
                self?.onReport?(target, kind, withdraw)
            }
        }
    }

    func reportMenu(for row: CafeteriaMenuRowModel) -> UIMenu {
        UIMenu(
            title: String(localized: "cafeteria.report.menu.title"),
            children: reportActions(for: row).map { action in
                UIAction(
                    title: action.title,
                    image: UIImage(systemName: action.image),
                    attributes: action.destructive ? .destructive : []
                ) { _ in action.perform() }
            }
        )
    }

    func makeReportButton(_ row: CafeteriaMenuRowModel, mainText: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(
            UIImage(systemName: "ellipsis.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)),
            for: .normal
        )
        button.tintColor = SettingsStyle.Color.commuterFaint
        button.accessibilityLabel = String(format: String(localized: "cafeteria.report.button.a11y.format"), mainText)
        button.accessibilityIdentifier = "cafeteria.row.report"
        button.menu = reportMenu(for: row)
        button.showsMenuAsPrimaryAction = true
        button.addAction(UIAction { _ in AnalyticsManager.logSelect(.cafeteriaReportOpen) }, for: .menuActionTriggered)
        return button
    }

    func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard let index = interaction.view?.tag, let rows = model?.rows, rows.indices.contains(index), rows[index].canReport else {
            return nil
        }
        let row = rows[index]
        AnalyticsManager.logSelect(.cafeteriaReportOpen)
        return UIContextMenuConfiguration(actionProvider: { [weak self] _ in self?.reportMenu(for: row) })
    }

    func makeReportBadge(_ badge: CafeteriaReportBadge) -> UIView {
        let (fill, text): (UIColor, UIColor) = switch badge.style {
        case .confirmed: (SettingsStyle.Color.levelFullFill, SettingsStyle.Color.levelFull)
        case .reported: (SettingsStyle.Color.levelBusyFill, SettingsStyle.Color.levelBusy)
        case .pending: (SettingsStyle.Color.segmentBackground, SettingsStyle.Color.secondaryText)
        }
        let chip = HYUPaddedLabel()
        chip.text = badge.text
        chip.font = SettingsStyle.font(12, bold: true)
        chip.textColor = text
        chip.backgroundColor = fill
        chip.layer.cornerRadius = SettingsStyle.Metric.chipRadius
        chip.clipsToBounds = true
        chip.numberOfLines = 1
        chip.padding = UIEdgeInsets(top: 0, left: 7, bottom: 0, right: 7)
        chip.accessibilityIdentifier = "cafeteria.row.report.\(badge.kind.rawValue)"
        chip.snp.makeConstraints { $0.height.equalTo(SettingsStyle.Metric.chipHeight) }
        return chip
    }
}
