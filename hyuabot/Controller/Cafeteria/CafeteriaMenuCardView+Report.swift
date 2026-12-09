//
//  CafeteriaMenuCardView+Report.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Menu report controls on a cafeteria card: the row's long-press menu, VoiceOver actions and report lines.
/// The report button itself is the screen's FAB (`CafeteriaReportFAB`).
extension CafeteriaMenuCardView: UIContextMenuInteractionDelegate {
    /// Adds the long-press menu and VoiceOver actions to a reportable row.
    func addReportControls(to container: UIView, row: CafeteriaMenuRowModel, index: Int) {
        guard row.canReport else { return }
        container.addInteraction(UIContextMenuInteraction(delegate: self))
        container.tag = index
        container.accessibilityCustomActions = CafeteriaReportMenu.accessibilityActions(for: row) { [weak self] target, kind, withdraw in
            self?.onReport?(target, kind, withdraw)
        }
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
        return UIContextMenuConfiguration(actionProvider: { [weak self] _ in
            CafeteriaReportMenu.menu(for: row) { target, kind, withdraw in self?.onReport?(target, kind, withdraw) }
        })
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

extension NSAttributedString {
    /// Crosses out a sold-out menu; the report line under it still says why, for VoiceOver and at a glance.
    func struckThrough(_ apply: Bool) -> NSAttributedString {
        guard apply else { return self }
        let struck = NSMutableAttributedString(attributedString: self)
        struck.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(location: 0, length: length))
        return struck
    }
}
