//
//  BusLogVC.swift
//  hyuabot
//
//  Android BusSheets.kt BusDepartureLogSheet: "출발 기록" with an X, the route badges and stop name, a centred
//  fold button, then three columns (7, 2 and 1 days ago) of departure times.
//

import Api
import SnapKit
import UIKit

class BusLogVC: UIViewController {
    let stopID: Int32
    let routes: [Int32]
    private let routeNames: [String]
    private let stopName: String
    private var logs: [[String]] = [[], [], []]
    private var expanded = false
    private var layout = BusDepartureLogLayout(columns: [[], [], []], hiddenPastCount: 0)
    private let sheetView = BusSheetFrameView(
        title: String(localized: "bus.c.log_sheet_title"), titleIdentifier: "bus.log.title", closeIdentifier: "bus.log.close"
    )
    private let foldButton = BusLogFoldButton()
    private let foldRow = UIView()
    private let columns = UIStackView()
    private var tables: [UITableView] = []
    private var tableHeights: [Constraint] = []
    private var emptyLabels: [UILabel] = []
    private var loading = true
    private var failed = false
    private let columnsRow = UIView()
    private let errorBlock = BusErrorBlockView(title: String(localized: "bus.c.log_load_error"))
    private let dates = [-7, -2, -1].map { offset in
        BusDisplayLogic.serviceCalendar.date(byAdding: .day, value: offset, to: .now) ?? .now
    }

    static let rowHeight: CGFloat = 36

    required init(stopID: Int32, routes: [Int32], routeNames: [String] = [], stopName: String = "") {
        self.stopID = stopID
        self.routes = routes
        self.routeNames = routeNames
        self.stopName = stopName
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.busDepartureLog)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        fetchLog()
    }

    private func setupUI() {
        view.addSubview(sheetView)
        sheetView.snp.makeConstraints { $0.edges.equalToSuperview() }
        sheetView.closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        let stack = sheetView.contentStack
        if let routeRow = makeRouteRow() { stack.addArrangedSubview(routeRow) }
        foldButton.accessibilityIdentifier = "bus.log.expand"
        foldButton.addTarget(self, action: #selector(toggleExpanded), for: .touchUpInside)
        foldRow.addSubview(foldButton)
        foldButton.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.top.equalToSuperview().inset(8)
            make.bottom.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview()
        }
        stack.addArrangedSubview(foldRow)
        columns.axis = .horizontal
        columns.alignment = .top
        columns.distribution = .fillEqually
        columns.spacing = 8
        columnsRow.addSubview(columns)
        columns.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(8)
            make.leading.trailing.bottom.equalToSuperview()
        }
        stack.addArrangedSubview(columnsRow)
        errorBlock.isHidden = true
        errorBlock.onRetry = { [weak self] in
            guard let self else { return }
            failed = false
            loading = true
            updateLayout()
            fetchLog()
        }
        stack.addArrangedSubview(errorBlock)
        configureColumns()
        updateLayout()
    }

    /// Android: padding 4 left/right, the badges (spacing 4), then the stop name at 15 bold, one line.
    private func makeRouteRow() -> UIView? {
        guard !routeNames.isEmpty || !stopName.isEmpty else { return nil }
        let badges = UIStackView()
        badges.spacing = 4
        badges.alignment = .center
        for route in routeNames {
            let badge = BusRouteBadgeView(size: .capsule)
            badge.configure(route: route)
            badges.addArrangedSubview(badge)
        }
        let name = UILabel()
        name.font = SettingsStyle.font(15, bold: true)
        name.textColor = SettingsStyle.Color.text
        name.adjustsFontForContentSizeCategory = true
        name.numberOfLines = 1
        name.lineBreakMode = .byTruncatingTail
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        name.setKoreanTranslatedText(stopName)
        let row = UIStackView(arrangedSubviews: [badges, name])
        row.spacing = 8
        row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4)
        return row
    }

    private func configureColumns() {
        let monthDay = DateFormatter()
        monthDay.calendar = BusDisplayLogic.serviceCalendar
        monthDay.timeZone = BusDisplayLogic.serviceCalendar.timeZone
        monthDay.locale = Locale(identifier: "en_US_POSIX")
        monthDay.dateFormat = "MM/dd"
        // The weekday and the column's spoken label use the same KST service calendar as "MM/dd".
        var weekdayStyle = Date.FormatStyle.dateTime.weekday(.wide)
        weekdayStyle.calendar = BusDisplayLogic.serviceCalendar
        weekdayStyle.timeZone = BusDisplayLogic.serviceCalendar.timeZone
        var columnLabelStyle = Date.FormatStyle.dateTime.month().day().weekday(.wide)
        columnLabelStyle.calendar = BusDisplayLogic.serviceCalendar
        columnLabelStyle.timeZone = BusDisplayLogic.serviceCalendar.timeZone
        for (index, date) in dates.enumerated() {
            let heading = UILabel()
            heading.attributedText = SettingsStyle.attributedText(
                monthDay.string(from: date), font: SettingsStyle.monospacedDigitFont(15, bold: true),
                color: SettingsStyle.Color.text, lineHeight: 20, alignment: .center
            )
            let weekday = date.formatted(weekdayStyle)
            let day = UILabel()
            day.attributedText = SettingsStyle.attributedText(
                weekday, font: SettingsStyle.font(12), color: SettingsStyle.Color.secondaryText,
                lineHeight: 16, alignment: .center
            )
            [heading, day].forEach { $0.adjustsFontForContentSizeCategory = true }
            let header = UIStackView(arrangedSubviews: [heading, day])
            header.axis = .vertical
            header.alignment = .center
            header.isLayoutMarginsRelativeArrangement = true
            header.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
            header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(52) }
            let empty = UILabel()
            empty.numberOfLines = 0
            empty.textAlignment = .center
            empty.adjustsFontForContentSizeCategory = true
            empty.snp.makeConstraints { $0.height.greaterThanOrEqualTo(Self.rowHeight) }
            emptyLabels.append(empty)
            let table = UITableView()
            table.backgroundColor = .clear
            table.separatorStyle = .none
            table.rowHeight = Self.rowHeight
            table.isScrollEnabled = false
            table.dataSource = self
            table.register(BusLogCell.self, forCellReuseIdentifier: BusLogCell.reuseIdentifier)
            table.accessibilityIdentifier = "bus.log.column.\(index)"
            table.accessibilityLabel = String(format: String(localized: "bus.log.column.%@"),
                                              date.formatted(columnLabelStyle))
            table.snp.makeConstraints { tableHeights.append($0.height.equalTo(0).constraint) }
            tables.append(table)
            let column = UIStackView(arrangedSubviews: [header, empty, table])
            column.axis = .vertical
            column.isLayoutMarginsRelativeArrangement = true
            column.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 6, bottom: 6, trailing: 6)
            column.backgroundColor = SettingsStyle.Android.sheetCard
            column.layer.cornerRadius = 12
            column.layer.cornerCurve = .continuous
            columns.addArrangedSubview(column)
        }
    }

    @objc
    private func closeTapped() {
        dismissOrClearDuoDetail()
    }

    @objc
    private func toggleExpanded() {
        expanded.toggle()
        updateLayout()
    }

    private func updateLayout() {
        layout = BusDisplayLogic.departureLogs(columns: logs, nowMinutes: BusDisplayLogic.serviceMinutes(of: .now), expanded: expanded)
        let title = expanded ? String(localized: "bus.c.log_fold_hide")
            : String(format: String(localized: "bus.c.log_fold_show"), layout.hiddenPastCount)
        foldButton.configure(title: title, expanded: expanded)
        // A failed load shows the error block with a retry instead of "no records" in every column.
        errorBlock.isHidden = !failed
        columnsRow.isHidden = failed
        foldRow.isHidden = failed || (!expanded && layout.hiddenPastCount == 0)
        for (index, table) in tables.enumerated() {
            let rows = layout.columns[index]
            emptyLabels[index].isHidden = !rows.isEmpty
            emptyLabels[index].attributedText = SettingsStyle.attributedText(
                String(localized: loading ? "bus.log.loading" : "bus.c.log_empty"), font: SettingsStyle.font(13),
                color: SettingsStyle.Color.secondaryText, lineHeight: 18, alignment: .center
            )
            tableHeights[index].update(offset: CGFloat(rows.count) * Self.rowHeight)
            table.isHidden = rows.isEmpty
            table.reloadData()
        }
    }

    private func fetchLog() {
        let formatter = DateFormatter()
        formatter.calendar = BusDisplayLogic.serviceCalendar
        formatter.timeZone = BusDisplayLogic.serviceCalendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let dateStrings = dates.map(formatter.string(from:))
        Task {
            let response = try? await Network.shared.client.fetch(query: BusDepartureLogDialogQuery(
                routeStops: routes.map { BusRouteStopInput(route: $0, stop: stopID, dates: .some(dateStrings)) }
            ))
            if let data = response?.data {
                let entries = data.bus.flatMap(\.log)
                logs = dateStrings.map { date in entries.filter { $0.date == date }.map(\.time).sorted() }
                failed = false
            } else {
                failed = true
            }
            loading = false
            updateLayout()
        }
    }
}

extension BusLogVC: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let index = tables.firstIndex(of: tableView) else { return 0 }
        return layout.columns[index].count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let index = tables.firstIndex(of: tableView),
              let cell = tableView.dequeueReusableCell(withIdentifier: BusLogCell.reuseIdentifier,
                                                       for: indexPath) as? BusLogCell else { return UITableViewCell() }
        cell.configure(layout.columns[index][indexPath.row])
        return cell
    }
}

/// Android BusFoldButton: visible 44, radius 22, padding 16, 15 bold primary text, 6 gap, a 14 chevron
/// (rotated 180° when expanded). The tap area is at least 48 tall.
private final class BusLogFoldButton: UIControl {
    private let label = UILabel()
    private let chevron = UIImageView(image: UIImage(
        systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
    ))

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .button
        layer.cornerRadius = 22
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 2
        chevron.tintColor = SettingsStyle.Color.accent
        chevron.contentMode = .center
        let stack = UIStackView(arrangedSubviews: [label, chevron])
        stack.spacing = 6
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(16)
            make.top.bottom.equalToSuperview().inset(12)
        }
        chevron.snp.makeConstraints { $0.size.equalTo(14) }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, expanded: Bool) {
        label.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(15, bold: true), color: SettingsStyle.Color.accent, lineHeight: 20
        )
        accessibilityLabel = title
        UIView.animate(withDuration: UIView.areAnimationsEnabled ? 0.2 : 0) {
            self.chevron.transform = expanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.5 : 1 }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: 0, dy: -max(0, (48 - bounds.height) / 2)).contains(point)
    }
}
