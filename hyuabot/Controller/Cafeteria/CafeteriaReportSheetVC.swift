//
//  CafeteriaReportSheetVC.swift
//  hyuabot
//
//  Opened from the report FAB: the menus of every meal serving now, grouped by cafeteria.
//  Tapping a menu expands sold out / menu differs (or withdrawing the caller's own report) under it; choosing one
//  closes the sheet first, so the result toast shows on the cafeteria screen.
//

import SnapKit
import UIKit

final class CafeteriaReportSheetVC: UIViewController {
    private let groups: [CafeteriaReportGroup]
    private let onReport: CafeteriaReportMenu.Handler
    private var horizontalInsets: [Constraint] = []
    private var rows: [CafeteriaReportSheetRow] = []
    /// A second tap while the sheet closes must not send the report twice.
    private var didPick = false
    /// The grabber sits in the top safe area, so the shared 11pt title offset reads as cramped under it.
    private static let titleTop: CGFloat = 24

    init(groups: [CafeteriaReportGroup], onReport: @escaping CafeteriaReportMenu.Handler) {
        self.groups = groups
        self.onReport = onReport
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        HYUSheet.configure(self, detents: [.medium(), .large()])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        HYUSheet.applyBackground(to: view)
        view.accessibilityIdentifier = "cafeteria.report.sheet"
        let title = HYUSheet.makeTitleLabel()
        HYUSheet.setTitle(String(localized: "cafeteria.report.sheet.title"), on: title)
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = HYUMetrics.Layout.cardGap
        groups.forEach { stack.addArrangedSubview(makeGroupCard($0)) }
        [title, scrollView].forEach(view.addSubview)
        scrollView.addSubview(stack)
        let inset = HYUMetrics.Layout.sheetHorizontalInset
        title.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide.snp.top).offset(Self.titleTop)
            horizontalInsets.append($0.horizontalEdges.equalToSuperview().inset(inset).constraint)
        }
        scrollView.snp.makeConstraints {
            $0.top.equalTo(title.snp.bottom).offset(16)
            $0.leading.trailing.bottom.equalToSuperview()
        }
        stack.snp.makeConstraints { make in
            make.top.bottom.equalTo(scrollView.contentLayoutGuide).inset(UIEdgeInsets(top: 0, left: 0, bottom: 24, right: 0))
            horizontalInsets.append(make.horizontalEdges.equalTo(scrollView.frameLayoutGuide).inset(inset).constraint)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Keep the content clear of the Duo cover display's system strip (zero when unfolded).
        let safe = duoHorizontalSafeInsets
        let inset = HYUMetrics.Layout.sheetHorizontalInset
        let edges = UIEdgeInsets(top: 0, left: inset + safe.left, bottom: 0, right: inset + safe.right)
        horizontalInsets.forEach { $0.update(inset: edges) }
    }

    private func makeGroupCard(_ group: CafeteriaReportGroup) -> UIView {
        let card = UIStackView()
        card.axis = .vertical
        card.backgroundColor = SettingsStyle.Color.card
        card.layer.cornerRadius = HYUMetrics.Radius.card
        card.clipsToBounds = true
        let header = UILabel()
        header.font = SettingsStyle.font(13, bold: true)
        header.textColor = SettingsStyle.Color.secondaryText
        header.numberOfLines = 0
        header.text = [group.name, group.meal.title, group.timeText].compactMap { $0 }.joined(separator: " · ")
        header.accessibilityTraits = .header
        let headerContainer = UIView()
        headerContainer.addSubview(header)
        header.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 14, left: 16, bottom: 4, right: 16)) }
        card.addArrangedSubview(headerContainer)
        group.rows.forEach { card.addArrangedSubview(makeRow($0, cafeteria: group.name)) }
        return card
    }

    private func makeRow(_ row: CafeteriaMenuRowModel, cafeteria: String) -> UIView {
        let onReport = onReport
        let actions = CafeteriaReportMenu.actions(for: row) { [weak self] target, kind, withdraw in
            // The sheet is gone by the time the report is sent, so the handler must not hang off `self`.
            guard let self, !self.didPick else { return }
            self.didPick = true
            self.dismissOrClearDuoDetail { onReport(target, kind, withdraw) }
        }
        let view = CafeteriaReportSheetRow(row: row, cafeteria: cafeteria, actions: actions)
        view.onToggle = { [weak self] tapped in self?.toggle(tapped) }
        rows.append(view)
        return view
    }

    /// Keeps a single row open at a time, so the choices always sit under the menu last tapped.
    private func toggle(_ tapped: CafeteriaReportSheetRow) {
        let expand = !tapped.isExpanded
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseInOut]) {
            self.rows.forEach { $0.setExpanded($0 === tapped && expand) }
            self.view.layoutIfNeeded()
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
