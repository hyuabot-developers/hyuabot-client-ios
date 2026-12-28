//
//  ShuttleRealtimeCellView.swift
//  hyuabot
//

import Api
import RxSwift
import UIKit

// swiftlint:disable:next type_body_length
class ShuttleRealtimeCellView: UITableViewCell {
    static let reuseIdentifier = "ShuttleRealtimeCellView"
    /// Value column: the big time (20pt on a 22pt line), 1pt gap, then the "09:55 출발" line (13pt on a 16pt line).
    static let valueTitleLineHeight: CGFloat = 22
    static let valueDetailLineHeight: CGFloat = 16
    static let valueSpacing: CGFloat = 1
    static let rowVerticalPadding: CGFloat = 10
    /// 10 + 22 + 1 + 16 + 10 = 59pt (was 64: Android's 24 + 2 + 18 column). User feedback asked for a tighter
    /// title/subtitle pair, so the row is sized from the value column instead of Android's 64 minimum.
    static let informationRowHeight: CGFloat =
        rowVerticalPadding * 2 + valueTitleLineHeight + valueSpacing + valueDetailLineHeight
    static let expandedRowHeight: CGFloat = informationRowHeight
    private let cardBackground = UIView().then { $0.backgroundColor = SettingsStyle.Color.card }

    /// Holds the route name ("직행"); the visible copy is `routeLabel`, coloured by route.
    private let shuttleTypeLabel = UILabel().then { $0.isHidden = true }
    /// Route name as plain coloured text (titleMedium 17/22 bold tnum), not a filled badge.
    private let routeLabel = UILabel().then {
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
    }

    private let trailingLabel = UILabel().then {
        $0.font = SettingsStyle.monospacedDigitFont(20, bold: true)
        $0.textColor = SettingsStyle.Color.text
        $0.textAlignment = .right
        $0.numberOfLines = 1
    }

    /// Second line under the value: "22:05 출발", or "%d분 후" when the clock time is the value.
    private let detailLabel = UILabel().then {
        $0.textAlignment = .right
        $0.numberOfLines = 1
    }

    private var arrivalText: String?
    private var titleText: String?
    private let disposeBag = DisposeBag()
    private var showsRemainingTime = UserDefaults.standard.bool(forKey: "showRemainingTime")
    private var departureDate: Foundation.Date?
    /// Opens Android's "탑승 위치 확인" dialog; set by the table that owns the row.
    var onBoardingCheck: (() -> Void)?

    /// Rounds the card's outer corners when the row is the first/last row of a standalone card (time-ordered list).
    func setCardCorners(isFirst: Bool, isLast: Bool) {
        var corners: CACornerMask = []
        if isFirst {
            corners.formUnion([.layerMinXMinYCorner, .layerMaxXMinYCorner])
        }
        if isLast {
            corners.formUnion([.layerMinXMaxYCorner, .layerMaxXMaxYCorner])
        }
        cardBackground.layer.cornerRadius = corners.isEmpty ? 0 : 16
        cardBackground.layer.cornerCurve = .continuous
        cardBackground.layer.maskedCorners = corners
        cardBackground.clipsToBounds = !corners.isEmpty
    }

    var showsTopSeparator = false {
        didSet { topSeparator.isHidden = !showsTopSeparator }
    }

    private let topSeparator = UIView().then {
        $0.backgroundColor = SettingsStyle.Color.separator
        $0.isHidden = true
    }

    /// "알림 켜짐" flag (brandTint fill, primary text) in place of the old bell icon.
    private let alarmFlag = ShuttleFlagView(
        text: String(localized: "shuttle.c.flag_alarm_on"),
        fill: SettingsStyle.Android.brandTint,
        ink: SettingsStyle.Color.link
    )

    /// "임시" flag for a trip that runs on certain dates only.
    private let temporaryFlag = ShuttleFlagView(
        text: String(localized: "shuttle.c.flag_temporary"),
        fill: SettingsStyle.Color.background,
        ink: SettingsStyle.Color.secondaryText
    )

    /// "막차" flag with an alert-circle icon.
    private let lastRunView = ShuttleFlagView(
        text: String(localized: "shuttle.c.flag_last"),
        fill: SettingsStyle.Android.shuttleLastFill,
        ink: SettingsStyle.Android.shuttleLastText,
        systemImage: "exclamationmark.circle"
    )

    /// Warning triangle (Shuttlecock departures on the DY route); tapping it opens the boarding-check dialog.
    private lazy var shuttleAlertView = UIButton(type: .system).then {
        $0.setImage(UIImage(
            systemName: "exclamationmark.triangle",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        ), for: .normal)
        $0.tintColor = SettingsStyle.Android.shuttleWarnText
        $0.isHidden = true
        $0.accessibilityLabel = String(localized: "shuttle.c.flag_boarding_check")
        $0.accessibilityIdentifier = "shuttle.row.boarding_check"
        $0.addTarget(self, action: #selector(boardingCheckTapped), for: .touchUpInside)
        $0.setContentCompressionResistancePriority(.required, for: .horizontal)
        $0.setContentHuggingPriority(.required, for: .horizontal)
    }

    private lazy var leftStack = UIStackView(
        arrangedSubviews: [routeLabel, temporaryFlag, alarmFlag, lastRunView, shuttleAlertView]
    ).then {
        $0.axis = .horizontal
        $0.alignment = .center
        $0.spacing = 6
    }

    private lazy var valueStack = UIStackView(arrangedSubviews: [trailingLabel, detailLabel]).then {
        $0.axis = .vertical
        $0.alignment = .trailing
        $0.spacing = ShuttleRealtimeCellView.valueSpacing
    }

    /// Whole-row VoiceOver element (the row toggles its expanded panel).
    private let accessibilityRow = UIView().then {
        $0.isAccessibilityElement = true
        $0.isUserInteractionEnabled = false
    }

    private let chevronView = UIImageView().then {
        $0.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        )
        $0.tintColor = SettingsStyle.Color.secondaryText
        $0.contentMode = .center
        $0.isUserInteractionEnabled = false
        $0.setContentHuggingPriority(.required, for: .horizontal)
        $0.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    var itemByOrder: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order?
    var itemByDestination: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry?
    private var isBoardingAlarmActive = false {
        didSet { renderSubtitle() }
    }

    private(set) var isRowExpanded = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        onBoardingCheck = nil
        setExpanded(false)
    }

    func setupUI() {
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        clipsToBounds = false
        contentView.clipsToBounds = false
        contentView.addSubview(cardBackground)
        cardBackground.addSubview(accessibilityRow)
        cardBackground.addSubview(leftStack)
        cardBackground.addSubview(valueStack)
        cardBackground.addSubview(chevronView)
        cardBackground.addSubview(topSeparator)
        cardBackground.isAccessibilityElement = false
        cardBackground.accessibilityElements = [accessibilityRow, shuttleAlertView]
        selectionStyle = .none
        routeLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        temporaryFlag.setContentCompressionResistancePriority(.required, for: .horizontal)
        alarmFlag.setContentCompressionResistancePriority(.required, for: .horizontal)
        lastRunView.setContentCompressionResistancePriority(.required, for: .horizontal)
        valueStack.setContentCompressionResistancePriority(.required, for: .horizontal)
        trailingLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        detailLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        temporaryFlag.isHidden = true
        alarmFlag.isHidden = true
        lastRunView.isHidden = true
        setupConstraints()
        observeSubjects()
        setExpanded(false)
    }

    private func setupConstraints() {
        cardBackground.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.screenGutter)
        }
        accessibilityRow.snp.makeConstraints { $0.edges.equalToSuperview() }
        // Android: padding 16 left / 12 right, items 10 apart, chevron in a 28 box.
        leftStack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.trailing.lessThanOrEqualTo(valueStack.snp.leading).offset(-10)
        }
        shuttleAlertView.snp.makeConstraints { $0.size.equalTo(24) }
        valueStack.snp.makeConstraints { make in
            make.trailing.equalTo(chevronView.snp.leading).offset(-10)
            make.centerY.equalToSuperview()
            make.width.greaterThanOrEqualTo(52)
        }
        chevronView.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(12)
            make.centerY.equalToSuperview()
            make.size.equalTo(28)
        }
        topSeparator.snp.makeConstraints { make in
            make.top.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.height.equalTo(1)
        }
    }

    func setExpanded(_ expanded: Bool) {
        isRowExpanded = expanded
        chevronView.transform = expanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        chevronView.tintColor = expanded ? SettingsStyle.Color.link : SettingsStyle.Color.secondaryText
        accessibilityRow.accessibilityTraits = .button
        accessibilityRow.accessibilityHint = String(localized: expanded ? "shuttle.row.collapse.hint" : "shuttle.row.expand.hint")
    }

    @objc
    private func boardingCheckTapped() {
        onBoardingCheck?()
    }

    /// Android boarding-check dialog: warning icon, "탑승 위치 확인", the body and "확인".
    static func makeBoardingCheckAlert() -> UIAlertController {
        let alert = UIAlertController(
            title: String(localized: "shuttle.c.flag_boarding_check"),
            message: String(localized: "shuttle.c.boarding_check_body"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "shuttle.c.tt_date_ok"), style: .default))
        return alert
    }

    /// Presents the boarding-check dialog from the view controller that shows `view`.
    static func presentBoardingCheck(from view: UIView) {
        var responder: UIResponder? = view
        while let current = responder, !(current is UIViewController) {
            responder = current.next
        }
        (responder as? UIViewController)?.present(makeBoardingCheckAlert(), animated: true)
    }

    func setupUI(
        stopID: ShuttleStopEnum,
        indexPath: IndexPath,
        item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order,
        isBoardingAlarmActive: Bool = false
    ) {
        shuttleTypeLabel.text = nil
        shuttleAlertView.isHidden = true
        temporaryFlag.isHidden = !item.temporary
        lastRunView.isHidden = !isLastRun(stopID: stopID, indexPath: indexPath, item: item)
        itemByDestination = nil
        self.isBoardingAlarmActive = isBoardingAlarmActive
        setTypeText(stopID: stopID, item: item)
        itemByOrder = item
        let stopKey = ShuttleDisplayLogic.stopKey(stopID)
        applyRouteBadge(stopKey: stopKey, destinationKey: nil, routeTag: item.route.tag)
        let stops = item.stops.map { ShuttleDisplayLogic.StopTime(stop: $0.stop, time: $0.time) }
        titleText = ShuttleDisplayLogic.orderRowText(boardingStopID: stopKey, boardingTime: item.time, stops: stops)
        arrivalText = nil
        renderSubtitle()
        setUITimeLabel(time: item.time)
    }

    func setupUI(
        stopID: ShuttleStopEnum,
        indexPath: IndexPath,
        item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry,
        isBoardingAlarmActive: Bool = false
    ) {
        shuttleTypeLabel.text = nil
        shuttleAlertView.isHidden = true
        temporaryFlag.isHidden = !item.temporary
        lastRunView.isHidden = !isLastRun(stopID: stopID, indexPath: indexPath, item: item)
        itemByOrder = nil
        self.isBoardingAlarmActive = isBoardingAlarmActive
        setTypeText(stopID: stopID, indexPath: indexPath, item: item)
        itemByDestination = item
        let stopKey = ShuttleDisplayLogic.stopKey(stopID)
        let destinationKey = ShuttleDisplayLogic.destinationKey(stopID: stopKey, section: indexPath.section)
        applyRouteBadge(stopKey: stopKey, destinationKey: destinationKey, routeTag: item.route.tag)
        let stops = item.stops.map { ShuttleDisplayLogic.StopTime(stop: $0.stop, time: $0.time) }
        titleText = destinationKey.flatMap {
            ShuttleDisplayLogic.destinationRowText(destinationKey: $0, boardingTime: item.time, stops: stops)
        }
        arrivalText = nil
        #if DEBUG
            // `-shuttleDebugFlags` shows every flag on the first row of each card for screenshot checks.
            if indexPath.row == 0, ProcessInfo.processInfo.arguments.contains("-shuttleDebugFlags") {
                lastRunView.isHidden = false
                shuttleAlertView.isHidden = false
                self.isBoardingAlarmActive = true
            }
        #endif
        renderSubtitle()
        setUITimeLabel(time: item.time)
    }

    func setUITimeLabel(time: LocalTime) {
        guard let date = ShuttleDisplayLogic.departureDate(time: time, now: ShuttleDisplayLogic.now) else {
            departureDate = nil
            trailingLabel.text = String(localized: "shuttle.c.soon")
            detailLabel.attributedText = nil
            updateAccessibilityLabel()
            return
        }
        departureDate = date
        renderTimes()
    }

    private func renderTimes() {
        guard let departureDate else { return }
        let times = ShuttleDisplayLogic.rowTimes(
            departure: departureDate, now: ShuttleDisplayLogic.now, showsRemainingTime: showsRemainingTime
        )
        trailingLabel.attributedText = SettingsStyle.attributedText(
            times.trailing,
            font: SettingsStyle.monospacedDigitFont(20, bold: true),
            color: times.isSoon ? SettingsStyle.Android.accentText : SettingsStyle.Color.text,
            lineHeight: Self.valueTitleLineHeight,
            alignment: .right
        )
        detailLabel.attributedText = SettingsStyle.attributedText(
            times.detail,
            font: SettingsStyle.monospacedDigitFont(13),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: Self.valueDetailLineHeight,
            alignment: .right
        )
        detailLabel.isHidden = times.detail.isEmpty
        updateAccessibilityLabel()
    }

    private func applyRouteBadge(stopKey: String, destinationKey: String?, routeTag: String) {
        let text = shuttleTypeLabel.text ?? ""
        routeLabel.isHidden = text.isEmpty
        let kind = ShuttleDisplayLogic.routeChipKind(stopID: stopKey, destinationKey: destinationKey, routeTag: routeTag)
        routeLabel.attributedText = SettingsStyle.attributedText(
            text,
            font: SettingsStyle.monospacedDigitFont(17, bold: true),
            color: SettingsStyle.Android.shuttleInk(kind),
            lineHeight: 22,
            lineBreakMode: .byTruncatingTail
        )
    }

    private func renderSubtitle() {
        alarmFlag.isHidden = !isBoardingAlarmActive
        updateAccessibilityLabel()
    }

    private func updateAccessibilityLabel() {
        var parts = [shuttleTypeLabel.text, titleText, trailingLabel.attributedText?.string, detailLabel.attributedText?.string]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        if let arrivalText, !arrivalText.isEmpty {
            parts.append(arrivalText)
        }
        if !temporaryFlag.isHidden {
            parts.append(String(localized: "shuttle.c.flag_temporary"))
        }
        if isBoardingAlarmActive {
            parts.append(String(localized: "shuttle.c.flag_alarm_on"))
        }
        if !lastRunView.isHidden {
            parts.append(String(localized: "shuttle.c.flag_last"))
        }
        if !shuttleAlertView.isHidden {
            parts.append(String(localized: "shuttle.c.flag_boarding_check"))
        }
        accessibilityRow.accessibilityLabel = parts.joined(separator: ", ")
        // A hidden boarding-check button must not stay in the accessibility tree.
        cardBackground.accessibilityElements = shuttleAlertView.isHidden
            ? [accessibilityRow] : [accessibilityRow, shuttleAlertView]
    }

    private func setTypeText(stopID: ShuttleStopEnum, item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order) {
        shuttleTypeLabel.text = ShuttleRouteText.orderName(stopID: stopID, item: item)
        if stopID == .dormiotryOut || stopID == .shuttlecockOut, item.route.tag == "DY" {
            shuttleAlertView.isHidden = stopID != .shuttlecockOut
        }
    }

    func observeSubjects() {
        ShuttleRealtimeData.shared.showRemainingTime.subscribe(onNext: { [weak self] showRemainingTime in
            self?.showsRemainingTime = showRemainingTime
            self?.renderTimes()
        }).disposed(by: disposeBag)
    }
}

extension ShuttleRealtimeCellView {
    private func setTypeText(
        stopID: ShuttleStopEnum,
        indexPath: IndexPath,
        item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry
    ) {
        shuttleTypeLabel.text = ShuttleRouteText.name(stopID: stopID, section: indexPath.section, item: item)
        if stopID == .dormiotryOut || stopID == .shuttlecockOut {
            shuttleAlertView.isHidden = stopID != .shuttlecockOut || item.route.tag != "DY"
        }
    }

    private func isLastRun(
        stopID: ShuttleStopEnum,
        indexPath _: IndexPath,
        item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order
    ) -> Bool {
        let data: [ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order]? = switch stopID {
        case .dormiotryOut:
            ShuttleRealtimeData.shared.shuttleDormitoryData.value
        case .shuttlecockOut:
            ShuttleRealtimeData.shared.shuttleShuttlecockData.value
        case .station:
            ShuttleRealtimeData.shared.shuttleStationData.value
        case .terminal:
            ShuttleRealtimeData.shared.shuttleTerminalData.value
        case .jungangStation:
            ShuttleRealtimeData.shared.shuttleJungangStationData.value
        case .shuttlecockIn:
            ShuttleRealtimeData.shared.shuttleShuttlecockInData.value
        }
        return data?.last?.seq == item.seq
    }

    private func isLastRun(
        stopID: ShuttleStopEnum,
        indexPath: IndexPath,
        item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry
    ) -> Bool {
        let data: [ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry]? = switch (stopID, indexPath.section) {
        case (.dormiotryOut, 0):
            ShuttleRealtimeData.shared.shuttleDormitoryToStationData.value
        case (.dormiotryOut, 1):
            ShuttleRealtimeData.shared.shuttleDormitoryToTerminalData.value
        case (.dormiotryOut, 2):
            ShuttleRealtimeData.shared.shuttleDormitoryToJungangStationData.value
        case (.shuttlecockOut, 0):
            ShuttleRealtimeData.shared.shuttleShuttlecockToStationData.value
        case (.shuttlecockOut, 1):
            ShuttleRealtimeData.shared.shuttleShuttlecockToTerminalData.value
        case (.shuttlecockOut, 2):
            ShuttleRealtimeData.shared.shuttleShuttlecockToJungangStationData.value
        case (.station, 0):
            ShuttleRealtimeData.shared.shuttleStationToCampusData.value
        case (.station, 1):
            ShuttleRealtimeData.shared.shuttleStationToTerminalData.value
        case (.station, 2):
            ShuttleRealtimeData.shared.shuttleStationToJungangStationData.value
        case (.terminal, 0):
            ShuttleRealtimeData.shared.shuttleTerminalToCampusData.value
        case (.jungangStation, 0):
            ShuttleRealtimeData.shared.shuttleJungangStationToCampusData.value
        case (.shuttlecockIn, 0):
            ShuttleRealtimeData.shared.shuttleShuttlecockInToDormitoryData.value
        default:
            nil
        }
        return data?.last?.seq == item.seq
    }
}
