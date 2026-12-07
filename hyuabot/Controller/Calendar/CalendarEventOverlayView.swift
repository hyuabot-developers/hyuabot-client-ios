//
//  CalendarEventOverlayView.swift
//  hyuabot
//

import UIKit

final class CalendarEventOverlayView: UIView {
    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func render(weeks: [CalendarWeekLayout], titlesByID: [Int: String], width: CGFloat) {
        subviews.forEach { $0.removeFromSuperview() }
        let columnWidth = width / 7
        var weekTop: CGFloat = 0
        for week in weeks {
            for segment in week.bars {
                let bar = makeBar(segment, title: titlesByID[segment.spanID] ?? "", columnWidth: columnWidth, weekTop: weekTop)
                addSubview(bar)
            }
            weekTop += CalendarGridCell.weekHeight(rows: week.rows)
        }
    }

    private func makeBar(_ segment: CalendarBarSegment, title: String, columnWidth: CGFloat, weekTop: CGFloat) -> UIView {
        let colors = SettingsStyle.Color.calendarEventBarColors(categoryID: segment.categoryID, dimmed: segment.dimmed)
        let left: CGFloat = segment.roundLeft ? 2 : 0
        let right: CGFloat = segment.roundRight ? 2 : 0
        let width = CGFloat(segment.endCol - segment.startCol + 1) * columnWidth - left - right
        let bar = UIView(frame: CGRect(
            x: CGFloat(segment.startCol) * columnWidth + left,
            y: weekTop + CalendarGridCell.barTop + CGFloat(segment.slot) * CalendarGridCell.barStep,
            width: width, height: 15
        ))
        bar.backgroundColor = colors.fill
        bar.clipsToBounds = true
        bar.isAccessibilityElement = false
        bar.accessibilityElementsHidden = true
        var corners: CACornerMask = []
        if segment.roundLeft { corners.formUnion([.layerMinXMinYCorner, .layerMinXMaxYCorner]) }
        if segment.roundRight { corners.formUnion([.layerMaxXMinYCorner, .layerMaxXMaxYCorner]) }
        bar.layer.maskedCorners = corners
        bar.layer.cornerRadius = corners.isEmpty ? 0 : 4
        if segment.showsLabel {
            let label = UILabel(frame: CGRect(x: 4, y: 0, width: max(0, width - 8), height: 15))
            label.text = title
            label.font = SettingsStyle.font(10, bold: true)
            label.textColor = colors.text
            label.numberOfLines = 1
            label.lineBreakMode = .byTruncatingTail
            label.isAccessibilityElement = false
            bar.addSubview(label)
        }
        return bar
    }
}
