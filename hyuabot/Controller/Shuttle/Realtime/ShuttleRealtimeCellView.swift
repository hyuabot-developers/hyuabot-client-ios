//
//  ShuttleRealtimeCellView.swift
//  hyuabot
//

import Api
import RxSwift
import UIKit

/// One departure row (Android ShuttleDepartureLine): chip and flags on the left, the time values on the right, then the expand indicator.
class ShuttleRealtimeCellView: UITableViewCell {
    static let reuseIdentifier = "ShuttleRealtimeCellView"
    static let informationRowHeight: CGFloat = 64
    private let cardBackground = UIView().then { $0.backgroundColor = SettingsStyle.Color.card }
    private let routeChipLabel = UILabel().then {
        $0.font = SettingsStyle.monospacedDigitFont(16, bold: true)
        $0.numberOfLines = 1
        $0.accessibilityIdentifier = "shuttle.row.chip"
        $0.setContentHuggingPriority(.required, for: .horizontal)
        $0.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    private let alarmFlag = ShuttleRowFlagView(
        text: String(localized: "shuttle.row.flag.alarm_on"),
        symbolName: nil,
        fill: SettingsStyle.Color.brandTint,
        textColor: SettingsStyle.Color.link
    )
    private let lastRunFlag = ShuttleRowFlagView(
        text: String(localized: "shuttle.last_run"),
        symbolName: "exclamationmark.circle",
        fill: SettingsStyle.Color.shuttleLastFill,
        textColor: SettingsStyle.Color.shuttleLastText
    )
    private let boardingCheckButton = UIButton(type: .system).then {
        $0.setImage(
            UIImage(systemName: "exclamationmark.triangle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18)),
            for: .normal
        )
        $0.tintColor = SettingsStyle.Color.shuttleWarnInk
        $0.accessibilityLabel = String(localized: "shuttle.location.alert")
        $0.accessibilityIdentifier = "shuttle.row.boarding_check"
        $0.isHidden = true
    }

    private let trailingLabel = UILabel().then {
        $0.font = SettingsStyle.monospacedDigitFont(20, bold: true)
        $0.textColor = SettingsStyle.Color.text
        $0.textAlignment = .right
        $0.numberOfLines = 1
    }

    private let subtitleLabel = UILabel().then {
        $0.font = SettingsStyle.monospacedDigitFont(13)
        $0.textColor = SettingsStyle.Color.secondaryText
        $0.textAlignment = .right
        $0.numberOfLines = 1
    }

    private var chipText: String?
    private var rowTimes: ShuttleDisplayLogic.RowTimes?
    private let disposeBag = DisposeBag()
    private var showsRemainingTime = UserDefaults.standard.bool(forKey: "showRemainingTime")
    private var departureDate: Foundation.Date?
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

    private lazy var leftStack = UIStackView(arrangedSubviews: [routeChipLabel, alarmFlag, lastRunFlag, boardingCheckButton]).then {
        $0.axis = .horizontal
        $0.alignment = .center
        $0.spacing = 6
    }

    private lazy var timeStack = UIStackView(arrangedSubviews: [trailingLabel, subtitleLabel]).then {
        $0.axis = .vertical
        $0.alignment = .trailing
        $0.spacing = 2
    }

    /// The row's single VoiceOver element; the boarding-check button stays separately reachable.
    private let accessibilityRow = UIView().then {
        $0.isAccessibilityElement = true
        $0.isUserInteractionEnabled = false
    }

    private let expandIndicator = UIView().then {
        $0.layer.cornerRadius = 14
        $0.isUserInteractionEnabled = false
    }

    private let chevronView = UIImageView(
        image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
    ).then {
        $0.contentMode = .center
    }

    var itemByOrder: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order?
    var itemByDestination: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry?
    private var isBoardingAlarmActive = false {
        didSet {
            alarmFlag.isHidden = !isBoardingAlarmActive
            updateAccessibilityLabel()
        }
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
        cardBackground.addSubview(timeStack)
        cardBackground.addSubview(expandIndicator)
        expandIndicator.addSubview(chevronView)
        cardBackground.addSubview(topSeparator)
        cardBackground.isAccessibilityElement = false
        cardBackground.accessibilityElements = [accessibilityRow, boardingCheckButton]
        selectionStyle = .none
        alarmFlag.isHidden = true
        lastRunFlag.isHidden = true
        trailingLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        subtitleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        boardingCheckButton.addTarget(self, action: #selector(showBoardingCheck), for: .touchUpInside)
        setupConstraints()
        observeSubjects()
        setExpanded(false)
    }

    private func setupConstraints() {
        cardBackground.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(16)
        }
        accessibilityRow.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        leftStack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
            make.trailing.lessThanOrEqualTo(timeStack.snp.leading).offset(-10)
        }
        boardingCheckButton.snp.makeConstraints { make in
            make.size.equalTo(24)
        }
        timeStack.snp.makeConstraints { make in
            make.trailing.equalTo(expandIndicator.snp.leading).offset(-10)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
        }
        trailingLabel.snp.makeConstraints { make in
            make.width.greaterThanOrEqualTo(52)
        }
        expandIndicator.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(12)
            make.centerY.equalToSuperview()
            make.size.equalTo(28)
        }
        chevronView.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.size.equalTo(16)
        }
        topSeparator.snp.makeConstraints { make in
            make.top.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.height.equalTo(1 / UIScreen.main.scale)
        }
    }

    func setExpanded(_ expanded: Bool) {
        let changed = isRowExpanded != expanded
        isRowExpanded = expanded
        let apply = {
            self.expandIndicator.backgroundColor = expanded ? SettingsStyle.Color.brandTint : SettingsStyle.Color.background
            self.chevronView.tintColor = expanded ? SettingsStyle.Color.link : SettingsStyle.Color.secondaryText
            self.chevronView.transform = expanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        }
        if changed, window != nil, !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.2, animations: apply)
        } else {
            apply()
        }
        accessibilityRow.accessibilityTraits = .button
        accessibilityRow.accessibilityHint = String(localized: expanded ? "shuttle.row.collapse.hint" : "shuttle.row.expand.hint")
    }

    func setupUI(
        stopID: ShuttleStopEnum,
        indexPath: IndexPath,
        item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Order,
        isBoardingAlarmActive: Bool = false
    ) {
        boardingCheckButton.isHidden = stopID != .shuttlecockOut || item.route.tag != "DY"
        lastRunFlag.isHidden = !isLastRun(stopID: stopID, indexPath: indexPath, item: item)
        itemByDestination = nil
        self.isBoardingAlarmActive = isBoardingAlarmActive
        itemByOrder = item
        applyRouteChip(ShuttleDisplayLogic.realtimeChip(
            stopID: ShuttleDisplayLogic.stopKey(stopID),
            destinationKey: nil,
            routeTag: item.route.tag,
            routeName: item.route.name
        ))
        setUITimeLabel(time: item.time)
    }

    func setupUI(
        stopID: ShuttleStopEnum,
        indexPath: IndexPath,
        item: ShuttleRealtimePageQuery.Data.Shuttle.Stop.Timetable.Destination.Entry,
        isBoardingAlarmActive: Bool = false
    ) {
        boardingCheckButton.isHidden = stopID != .shuttlecockOut || item.route.tag != "DY"
        lastRunFlag.isHidden = !isLastRun(stopID: stopID, indexPath: indexPath, item: item)
        itemByOrder = nil
        self.isBoardingAlarmActive = isBoardingAlarmActive
        itemByDestination = item
        let stopKey = ShuttleDisplayLogic.stopKey(stopID)
        applyRouteChip(ShuttleDisplayLogic.realtimeChip(
            stopID: stopKey,
            destinationKey: ShuttleDisplayLogic.destinationKey(stopID: stopKey, section: indexPath.section),
            routeTag: item.route.tag,
            routeName: item.route.name
        ))
        setUITimeLabel(time: item.time)
    }

    func setUITimeLabel(time: LocalTime) {
        guard let date = ShuttleDisplayLogic.departureDate(time: time, now: .now) else {
            departureDate = nil
            rowTimes = nil
            trailingLabel.text = String(localized: "shuttle.time.remaining.0")
            trailingLabel.textColor = SettingsStyle.Color.text
            subtitleLabel.text = nil
            subtitleLabel.isHidden = true
            updateAccessibilityLabel()
            return
        }
        departureDate = date
        renderTimes()
    }

    private func renderTimes() {
        guard let departureDate else { return }
        let times = ShuttleDisplayLogic.rowTimes(departure: departureDate, now: .now, showsRemainingTime: showsRemainingTime)
        rowTimes = times
        trailingLabel.text = times.trailing
        trailingLabel.textColor = times.isSoon ? SettingsStyle.Color.accentText : SettingsStyle.Color.text
        subtitleLabel.text = times.subtitle
        subtitleLabel.isHidden = false
        updateAccessibilityLabel()
    }

    private func applyRouteChip(_ chip: ShuttleDisplayLogic.RouteChip) {
        chipText = chip.label.text
        routeChipLabel.text = chip.label.text
        routeChipLabel.textColor = chip.kind.inkColor
    }

    /// "직행 08:30 출발, 5분 후" plus the visible flags (Android shuttle_c_item_a11y).
    private func updateAccessibilityLabel() {
        var parts: [String] = []
        if let rowTimes {
            let departs = String(format: String(localized: "shuttle.row.departs_at.%@"), rowTimes.clock)
            parts.append([chipText, departs].compactMap { $0 }.joined(separator: " ") + ", " + rowTimes.afterText)
        } else {
            parts.append([chipText, trailingLabel.text].compactMap { $0 }.joined(separator: " "))
        }
        if !alarmFlag.isHidden {
            parts.append(alarmFlag.text)
        }
        if !lastRunFlag.isHidden {
            parts.append(lastRunFlag.text)
        }
        if !boardingCheckButton.isHidden, let text = boardingCheckButton.accessibilityLabel {
            parts.append(text)
        }
        accessibilityRow.accessibilityLabel = parts.joined(separator: ", ")
    }

    func observeSubjects() {
        ShuttleRealtimeData.shared.showRemainingTime.subscribe(onNext: { [weak self] showRemainingTime in
            self?.showsRemainingTime = showRemainingTime
            self?.renderTimes()
        }).disposed(by: disposeBag)
    }
}

/// A small rounded flag on a departure row ("알림 켜짐", "막차"): 22pt tall, 11pt radius, 12pt bold.
final class ShuttleRowFlagView: UIView {
    let text: String
    private let label = UILabel()

    init(text: String, symbolName: String?, fill: UIColor, textColor: UIColor) {
        self.text = text
        super.init(frame: .zero)
        backgroundColor = fill
        layer.cornerRadius = 11
        layer.cornerCurve = .continuous
        label.text = text
        label.font = SettingsStyle.font(12, bold: true)
        label.textColor = textColor
        label.numberOfLines = 1
        let stack = UIStackView(arrangedSubviews: [label])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 4
        if let symbolName {
            let icon = UIImageView(image: UIImage(
                systemName: symbolName,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
            ))
            icon.tintColor = textColor
            icon.setContentHuggingPriority(.required, for: .horizontal)
            stack.insertArrangedSubview(icon, at: 0)
        }
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(8)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview()
            make.bottom.lessThanOrEqualToSuperview()
        }
        snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(22)
        }
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        isAccessibilityElement = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

extension ShuttleRealtimeCellView {
    @objc
    fileprivate func showBoardingCheck() {
        let alert = UIAlertController(
            title: String(localized: "shuttle.location.alert"),
            message: String(localized: "shuttle.row.boarding_check.body"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "shuttle.row.boarding_check.ok"), style: .default))
        presentingController?.present(alert, animated: true)
    }

    private var presentingController: UIViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController {
                return controller
            }
            responder = current.next
        }
        return nil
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
