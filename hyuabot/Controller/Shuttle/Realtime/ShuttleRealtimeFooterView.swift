//
//  ShuttleRealtimeFooterView.swift
//  hyuabot
//

import SnapKit
import Then
import UIKit

private final class ExtendedHitAreaButton: UIButton {
    var minimumHitArea = CGSize(width: 44, height: 44)

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let widthInset = min(0, bounds.width - minimumHitArea.width) / 2
        let heightInset = min(0, bounds.height - minimumHitArea.height) / 2
        return bounds.insetBy(dx: widthInset, dy: heightInset).contains(point)
    }
}

// swiftlint:disable:next type_body_length
class ShuttleRealtimeFooterView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "ShuttleRealtimeFooterView"
    static let timetableButtonHeight: CGFloat = 44
    /// Android ShuttleAltRowView: minimum 60.
    static let alternativeRowHeight: CGFloat = 60
    /// Divider (1) plus the "다른 교통편" label: 12 top, 13/18 text, 4 bottom.
    static let alternativeSectionLabelHeight: CGFloat = 1 + 12 + 18 + 4

    /// Footer height: the "다른 교통편" block (label and rows, when there are rows), the link divider and the link.
    static func height(alternativeCount: Int) -> CGFloat {
        let alternatives = alternativeCount > 0
            ? alternativeSectionLabelHeight + alternativeRowHeight * CGFloat(alternativeCount)
            : 0
        return cardGap + alternatives + 1 + timetableButtonHeight
    }
    static let cardGap: CGFloat = HYUMetrics.Layout.cardGap
    static let connectorSpacing: CGFloat = 8
    private var showEntireTimetable: ((_ stop: ShuttleStopEnum, _ section: Int) -> Void)?
    private var showBusAlternativeStop: ((_ alternative: ShuttleBusAlternativeDisplayData) -> Void)?
    private var stopID: ShuttleStopEnum?
    private var section: Int?
    private var alternatives: [ShuttleBusAlternativeDisplayData] = []
    private weak var transferView: ShuttleTransferInfoView?

    private let transferContainer = UIView()
    let busAlternativeContainer = UIView()
    private let transferConnectorSpacer = UIView()
    private let busAlternativeStackView = UIStackView().then {
        $0.axis = .vertical
        $0.spacing = 0
        $0.alignment = .fill
    }

    let showEntireTimeTableButton = UIButton(type: .system)
    private let cardContainer = UIView()
    private let timetableSeparator = UIView()
    private let alternativeSectionDivider = UIView()
    private let alternativeSectionLabel = UILabel()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        backgroundView = UIView()
        backgroundView?.backgroundColor = .clear
        contentView.backgroundColor = .clear
        setupLayout()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupLayout() {
        contentView.clipsToBounds = false
        transferContainer.backgroundColor = .clear
        busAlternativeContainer.backgroundColor = .clear
        setupAlternativeSection()
        showEntireTimeTableButton.snp.makeConstraints { make in
            make.height.equalTo(Self.timetableButtonHeight)
        }
        transferConnectorSpacer.snp.makeConstraints { make in
            make.height.equalTo(Self.connectorSpacing)
        }

        configureTimetableButton()
        setupCard()
        showEntireTimeTableButton.addTarget(self, action: #selector(showEntireTimeTable), for: .touchUpInside)
        transferContainer.isHidden = true
        busAlternativeContainer.isHidden = true
        transferConnectorSpacer.isHidden = true
    }

    /// The "other ways" section: a divider, its title, then the alternative rows.
    private func setupAlternativeSection() {
        busAlternativeContainer.addSubview(alternativeSectionDivider)
        busAlternativeContainer.addSubview(alternativeSectionLabel)
        busAlternativeContainer.addSubview(busAlternativeStackView)
        alternativeSectionDivider.backgroundColor = SettingsStyle.Color.separator
        alternativeSectionDivider.snp.makeConstraints { make in
            make.top.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.height.equalTo(1)
        }
        alternativeSectionLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "shuttle.c.other_title"),
            font: SettingsStyle.font(13, bold: true),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: 18
        )
        alternativeSectionLabel.accessibilityTraits = .header
        alternativeSectionLabel.snp.makeConstraints { make in
            make.top.equalTo(alternativeSectionDivider.snp.bottom).offset(12)
            make.leading.trailing.equalToSuperview().inset(16)
            make.height.equalTo(18)
        }
        busAlternativeStackView.snp.makeConstraints { make in
            make.top.equalTo(alternativeSectionLabel.snp.bottom).offset(4)
            make.leading.trailing.bottom.equalToSuperview()
        }
    }

    /// The card's bottom half: alternatives, transfers, then the full-timetable link.
    private func setupCard() {
        cardContainer.backgroundColor = SettingsStyle.Color.card
        cardContainer.layer.cornerRadius = 16
        cardContainer.layer.cornerCurve = .continuous
        cardContainer.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardContainer.clipsToBounds = true
        contentView.addSubview(cardContainer)
        cardContainer.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(HYUMetrics.Layout.screenGutter)
            make.top.equalToSuperview()
            make.bottom.equalToSuperview().offset(-Self.cardGap)
        }

        // Android ShuttleCardLink: a full-width divider right above the link.
        timetableSeparator.backgroundColor = SettingsStyle.Color.separator
        timetableSeparator.snp.makeConstraints { make in
            make.height.equalTo(1)
        }

        let stackView = UIStackView(arrangedSubviews: [
            busAlternativeContainer,
            transferConnectorSpacer,
            transferContainer,
            timetableSeparator,
            showEntireTimeTableButton
        ]).then {
            $0.axis = .vertical
            $0.spacing = 0
            $0.alignment = .fill
        }
        cardContainer.addSubview(stackView)
        stackView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
    }

    private func configureTimetableButton() {
        var configuration = UIButton.Configuration.plain()
        var title = AttributedString(String(localized: "shuttle.c.timetable"))
        title.font = SettingsStyle.font(14, bold: true)
        title.foregroundColor = SettingsStyle.Color.link
        configuration.attributedTitle = title
        configuration.baseForegroundColor = SettingsStyle.Color.link
        configuration.contentInsets = .zero
        showEntireTimeTableButton.configuration = configuration
    }

    func setupUI(
        stopID: ShuttleStopEnum,
        section: Int,
        transferView: ShuttleTransferInfoView?,
        busAlternatives: [ShuttleBusAlternativeDisplayData],
        forceShow: Bool = false,
        showEntireTimetable: @escaping (_ stop: ShuttleStopEnum, _ section: Int) -> Void,
        showBusAlternativeStop: @escaping (_ alternative: ShuttleBusAlternativeDisplayData) -> Void
    ) {
        self.stopID = stopID
        self.section = section
        self.showEntireTimetable = showEntireTimetable
        self.showBusAlternativeStop = showBusAlternativeStop
        setTransferView(transferView)

        let alternatives = forceShow && busAlternatives.isEmpty
            ? [ShuttleBusAlternativeDisplayData(
                routeName: String(localized: String
                    .LocalizationValue(stopID == .station ? "shuttle.bus.alternative.route.campus" : "shuttle.bus.alternative.route")),
                minutes: nil,
                color: .busGreen,
                busStopName: "",
                busStopLatitude: 0,
                busStopLongitude: 0
            )]
            : busAlternatives
        let isUnchanged = self.stopID == stopID
            && self.section == section
            && self.alternatives == alternatives
            && busAlternativeContainer.isHidden == alternatives.isEmpty
        if isUnchanged {
            return
        }

        for arrangedSubview in busAlternativeStackView.arrangedSubviews {
            busAlternativeStackView.removeArrangedSubview(arrangedSubview)
            arrangedSubview.removeFromSuperview()
        }

        self.alternatives = alternatives

        guard !alternatives.isEmpty else {
            busAlternativeContainer.isHidden = true
            return
        }

        let numberWidth = Self.routeNumberWidth(alternatives)
        for (index, alternative) in alternatives.enumerated() {
            let row = makeAlternativeRow(alternative: alternative, index: index, numberWidth: numberWidth)
            busAlternativeStackView.addArrangedSubview(row)
            row.snp.makeConstraints { make in
                make.height.equalTo(Self.alternativeRowHeight)
            }
        }
        busAlternativeContainer.isHidden = false
    }

    private func setTransferView(_ transferView: ShuttleTransferInfoView?) {
        if self.transferView === transferView, transferView?.superview === transferContainer {
            transferContainer.isHidden = transferView?.preferredHeight == 0
            return
        }
        transferContainer.subviews.forEach { $0.removeFromSuperview() }
        self.transferView = transferView
        guard let transferView, transferView.preferredHeight > 0 else {
            transferContainer.isHidden = true
            return
        }
        transferContainer.addSubview(transferView)
        transferView.snp.remakeConstraints { make in
            make.edges.equalToSuperview()
        }
        transferContainer.isHidden = false
    }

    /// Android: "%d분" at 20/24 — bold `onSurface` when realtime, regular `onSurfaceVariant` when not —
    /// or "도착 정보 없음" in bodySmall when there is no arrival.
    private func makeAlternativeTimeLabel(_ alternative: ShuttleBusAlternativeDisplayData) -> UILabel {
        UILabel().then {
            $0.numberOfLines = 1
            guard let minutes = alternative.minutes else {
                $0.attributedText = SettingsStyle.attributedText(
                    String(localized: "shuttle.c.alt_none"), font: SettingsStyle.font(13),
                    color: SettingsStyle.Color.secondaryText, lineHeight: 18, alignment: .right
                )
                return
            }
            $0.attributedText = SettingsStyle.attributedText(
                String(format: String(localized: "shuttle.c.minutes_value"), minutes),
                font: SettingsStyle.monospacedDigitFont(20, bold: alternative.isRealtime),
                color: alternative.isRealtime ? SettingsStyle.Color.text : SettingsStyle.Color.secondaryText,
                lineHeight: 24,
                alignment: .right
            )
        }
    }

    private static func routeNumber(_ alternative: ShuttleBusAlternativeDisplayData) -> String {
        alternative.routeName.components(separatedBy: " (").first ?? alternative.routeName
    }

    private static var routeNumberFont: UIFont {
        SettingsStyle.monospacedDigitFont(17, bold: true)
    }

    /// Android sizes the number column to the widest number so the text columns line up.
    private static func routeNumberWidth(_ alternatives: [ShuttleBusAlternativeDisplayData]) -> CGFloat {
        let widths = alternatives.map {
            ceil((routeNumber($0) as NSString).size(withAttributes: [.font: routeNumberFont]).width)
        }
        return max(widths.max() ?? 0, 36)
    }

    /// Android ShuttleAltTone ink: trunk (blue) or general (green) bus number as text.
    private static func routeInk(_ alternative: ShuttleBusAlternativeDisplayData) -> UIColor {
        let light = UITraitCollection(userInterfaceStyle: .light)
        let blue = (UIColor(named: "busBlue") ?? .systemBlue).resolvedColor(with: light)
        return alternative.color.resolvedColor(with: light) == blue
            ? SettingsStyle.Android.shuttleAltInkTrunk
            : SettingsStyle.Android.shuttleAltInkGeneral
    }

    private func addAlternativeSeparator(to row: UIView) {
        let separator = UIView()
        separator.backgroundColor = SettingsStyle.Color.separator
        row.addSubview(separator)
        separator.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.trailing.top.equalToSuperview()
            make.height.equalTo(1)
        }
    }

    /// Wraps a route's direction ("상록수역") in the localized "To %@" / "%@ 방면" pattern, unless the
    /// localized route name already carries it ("to Sangnoksu Stn.", "상록수역 방면") — otherwise "To to …".
    static func directionText(for raw: String) -> String {
        let format = String(localized: "shuttle.bus.alternative.direction.%@")
        let parts = format.components(separatedBy: "%@")
        // Keep the prefix's trailing space so "To " never matches a destination like "Town Hall".
        let prefix = parts.first ?? ""
        let suffix = (parts.count > 1 ? parts[1] : "").trimmingCharacters(in: .whitespaces)
        let hasPrefix = !prefix.trimmingCharacters(in: .whitespaces).isEmpty
            && raw.range(of: prefix, options: [.anchored, .caseInsensitive]) != nil
        let hasSuffix = !suffix.isEmpty && raw.hasSuffix(suffix)
        guard hasPrefix || hasSuffix || raw.hasSuffix("방면") else {
            return String(format: format, locale: Locale.current, raw)
        }
        return hasPrefix ? prefix + raw.dropFirst(prefix.count) : raw
    }

    /// Android ShuttleAltRowView: number as coloured text, the bus stop (titleSmall) over the direction (bodySmall),
    /// minutes, then a primary ⓘ.
    private func makeAlternativeRow(alternative: ShuttleBusAlternativeDisplayData, index: Int, numberWidth: CGFloat) -> UIView {
        let row = UIView()
        row.backgroundColor = .clear
        let nameParts = alternative.routeName.components(separatedBy: " (")
        let routeNumber = Self.routeNumber(alternative)
        let direction = nameParts.count > 1 ? nameParts[1].trimmingCharacters(in: CharacterSet(charactersIn: ")")) : nil
        let directionText = direction.map(Self.directionText(for:))
        let stopText = alternative.busStopName.isEmpty ? nil : alternative.busStopName
        let titleText = stopText ?? directionText ?? alternative.routeName
        let subtitleText = stopText == nil ? nil : directionText
        let number = UILabel().then {
            $0.attributedText = SettingsStyle.attributedText(
                routeNumber, font: Self.routeNumberFont, color: Self.routeInk(alternative), lineHeight: 22
            )
            $0.numberOfLines = 1
            $0.setContentHuggingPriority(.required, for: .horizontal)
            $0.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        let textStack = makeAlternativeTextStack(title: titleText, subtitle: subtitleText)
        let time = makeAlternativeTimeLabel(alternative)
        time.setContentHuggingPriority(.required, for: .horizontal)
        time.setContentCompressionResistancePriority(.required, for: .horizontal)
        let infoButton = makeAlternativeInfoButton(alternative: alternative, index: index)

        row.addSubview(number)
        row.addSubview(textStack)
        row.addSubview(time)
        row.addSubview(infoButton)
        if index > 0 {
            addAlternativeSeparator(to: row)
        }
        row.isAccessibilityElement = false
        number.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.width.greaterThanOrEqualTo(numberWidth)
        }
        textStack.snp.makeConstraints { make in
            make.leading.equalTo(number.snp.trailing).offset(12)
            make.centerY.equalToSuperview()
        }
        infoButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(4)
            make.centerY.equalToSuperview()
            make.size.equalTo(44)
        }
        time.snp.makeConstraints { make in
            make.trailing.equalTo(infoButton.snp.leading).offset(-4)
            make.centerY.equalToSuperview()
            make.leading.greaterThanOrEqualTo(textStack.snp.trailing).offset(12)
            make.width.greaterThanOrEqualTo(alternative.minutes == nil ? 0 : 52)
        }
        return row
    }

    /// The bus stop (titleSmall) over the direction (bodySmall); the subtitle hides when there is none.
    private func makeAlternativeTextStack(title titleText: String, subtitle subtitleText: String?) -> UIStackView {
        let title = UILabel().then {
            $0.attributedText = SettingsStyle.attributedText(
                titleText,
                font: SettingsStyle.font(15, bold: true),
                color: SettingsStyle.Color.text,
                lineHeight: 20,
                lineBreakMode: .byTruncatingTail
            )
            $0.numberOfLines = 1
        }
        let subtitle = UILabel().then {
            $0.attributedText = SettingsStyle.attributedText(
                subtitleText ?? "",
                font: SettingsStyle.font(13),
                color: SettingsStyle.Color.secondaryText,
                lineHeight: 18,
                lineBreakMode: .byTruncatingTail
            )
            $0.numberOfLines = 1
            $0.isHidden = subtitleText == nil
        }
        let textStack = UIStackView(arrangedSubviews: [title, subtitle]).then {
            $0.axis = .vertical
            $0.spacing = 4
        }
        textStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return textStack
    }

    private func makeAlternativeInfoButton(alternative: ShuttleBusAlternativeDisplayData, index: Int) -> UIButton {
        ExtendedHitAreaButton(type: .system).then {
            $0.tag = index
            let symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
            $0.setImage(UIImage(systemName: "info.circle", withConfiguration: symbolConfiguration), for: .normal)
            $0.tintColor = SettingsStyle.Color.link
            $0.accessibilityLabel = String(format: String(localized: "shuttle.c.alt_info_a11y"), Self.routeNumber(alternative))
            $0.addTarget(self, action: #selector(showAlternativeStop(_:)), for: .touchUpInside)
            let hasStopInfo = alternative.busStopLatitude != 0 && alternative.busStopLongitude != 0
            $0.isEnabled = hasStopInfo
            $0.alpha = hasStopInfo ? 1 : 0.38
        }
    }

    @objc
    private func showAlternativeStop(_ sender: UIButton) {
        guard alternatives.indices.contains(sender.tag) else { return }
        showBusAlternativeStop?(alternatives[sender.tag])
    }

    @objc
    func showEntireTimeTable() {
        AnalyticsManager.logSelect(.shuttleShowEntireTimetable)
        guard let stopID, let section else { return }
        showEntireTimetable?(stopID, section)
    }
}
