//
//  BusSectionCardView.swift
//  hyuabot
//

import SnapKit
import Then
import UIKit

struct BusSectionContent: Equatable {
    let routeNames: [String]
    let stopName: String
    let rows: [BusArrivalRowModel]
    let isLoading: Bool
    /// Subject of the "%s 방면" subtitle; hidden when empty.
    var direction: String = ""
}

final class BusSectionCardView: UIView {
    var onStopInfoTap: (() -> Void)?
    var onTimetableTap: (() -> Void)?
    var onLogTap: (() -> Void)?
    /// A realtime arrival row was tapped (opens the bus location sheet for that row's route).
    var onArrivalTap: ((BusArrivalRowModel) -> Void)?
    let stopInfoButton = UIButton(type: .system)
    let timetableButton = BusSectionFooterButton()
    let logButton = BusSectionFooterButton()
    private let header = UIView()
    private let stopLabel = UILabel()
    private let directionLabel = UILabel()
    private let bodyStack = UIStackView()
    private var routeNames: [String] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = SettingsStyle.Metric.cardRadius
        clipsToBounds = true
        accessibilityIdentifier = "bus.section.card"
        bodyStack.axis = .vertical
        bodyStack.spacing = 0
        let footer = makeFooter()
        [header, bodyStack, footer].forEach(addSubview)
        header.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.height.greaterThanOrEqualTo(56) }
        bodyStack.snp.makeConstraints { $0.top.equalTo(header.snp.bottom); $0.leading.trailing.equalToSuperview() }
        footer.snp.makeConstraints {
            $0.top.equalTo(bodyStack.snp.bottom)
            $0.leading.trailing.bottom.equalToSuperview()
            $0.height.greaterThanOrEqualTo(44)
        }
        setupHeader()
        configureButtonTargets()
    }

    func configure(_ content: BusSectionContent) {
        routeNames = content.routeNames
        stopLabel.text = content.stopName
        stopLabel.attributedText = SettingsStyle.attributedText(
            content.stopName,
            font: SettingsStyle.font(17, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 22,
            lineBreakMode: .byTruncatingTail
        )
        let direction = content.direction.isEmpty ? "" : String(format: String(localized: "bus.c.direction"), content.direction)
        directionLabel.attributedText = SettingsStyle.attributedText(
            direction, font: SettingsStyle.font(13), color: SettingsStyle.Color.secondaryText,
            lineHeight: 18, lineBreakMode: .byTruncatingTail
        )
        directionLabel.isHidden = direction.isEmpty
        stopInfoButton.accessibilityLabel = String(format: String(localized: "bus.realtime.stop_info.%@"), content.stopName)
        timetableButton.accessibilityLabel = String(format: String(localized: "bus.c.card_timetable_a11y"), content.stopName)
        logButton.accessibilityLabel = String(format: String(localized: "bus.c.card_log_a11y"), content.stopName)
        rebuildBody(content)
    }

    /// Android BusCardHeader: min 56, padding 8/4/8/16, stop name 17/22 bold over "%s 방면" 13/18, a 48 info button
    /// tinted primary. No divider below.
    private func setupHeader() {
        stopLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        stopLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        [stopLabel, directionLabel].forEach {
            $0.adjustsFontForContentSizeCategory = true
            $0.numberOfLines = 1
            $0.lineBreakMode = .byTruncatingTail
        }
        stopLabel.accessibilityTraits = .header
        let titles = UIStackView(arrangedSubviews: [stopLabel, directionLabel])
        titles.axis = .vertical
        titles.spacing = 4
        let symbol = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        stopInfoButton.setImage(UIImage(systemName: "info.circle", withConfiguration: symbol), for: .normal)
        stopInfoButton.tintColor = SettingsStyle.Color.accent
        stopInfoButton.accessibilityIdentifier = "bus.section.stopInfo"
        stopInfoButton.accessibilityLabel = String(format: String(localized: "bus.realtime.stop_info.%@"), "")
        [titles, stopInfoButton].forEach(header.addSubview)
        titles.snp.makeConstraints {
            $0.leading.equalToSuperview().inset(16)
            $0.top.greaterThanOrEqualToSuperview().inset(8)
            $0.bottom.lessThanOrEqualToSuperview().inset(8)
            $0.centerY.equalToSuperview()
            $0.trailing.equalTo(stopInfoButton.snp.leading).offset(-10)
        }
        stopInfoButton.snp.makeConstraints { $0.trailing.equalToSuperview().inset(4); $0.centerY.equalToSuperview(); $0.size.equalTo(48) }
    }

    private func rebuildBody(_ content: BusSectionContent) {
        bodyStack.arrangedSubviews.forEach { view in bodyStack.removeArrangedSubview(view); view.removeFromSuperview() }
        if content.isLoading { addSkeleton(); return }
        if content.rows.isEmpty { bodyStack.addArrangedSubview(emptyState()); return }
        for model in content.rows {
            let row = BusArrivalRowView()
            let onTap: (() -> Void)? = BusApproachLogic.opensApproach(model) ? { [weak self] in self?.onArrivalTap?(model) } : nil
            row.configure(model, showsSeparator: true, onTap: onTap)
            bodyStack.addArrangedSubview(row)
        }
    }

    /// Android BusSkeletonRow (kept at the arrival-row height), bars of 14 and 10 (radius 6) on the left, a 44×20 bar on the right.
    private func addSkeleton() {
        let widths: [(CGFloat, CGFloat)] = [(0.46, 0.62), (0.38, 0.54), (0.52, 0.40)]
        for width in widths {
            let row = UIView()
            let first = skeletonBar(height: 14, radius: 6)
            let second = skeletonBar(height: 10, radius: 6)
            let right = skeletonBar(height: 20, radius: 6)
            [first, second, right].forEach(row.addSubview)
            first.snp.makeConstraints {
                $0.leading.equalToSuperview().inset(16)
                $0.bottom.equalTo(row.snp.centerY).offset(-4)
                $0.width.equalTo(row.snp.width).multipliedBy(width.0 * 0.75)
            }
            second.snp.makeConstraints {
                $0.leading.equalToSuperview().inset(16)
                $0.top.equalTo(row.snp.centerY).offset(4)
                $0.width.equalTo(row.snp.width).multipliedBy(width.1 * 0.75)
            }
            right.snp.makeConstraints {
                $0.trailing.equalToSuperview().inset(16)
                $0.centerY.equalToSuperview()
                $0.width.equalTo(44)
            }
            row.snp.makeConstraints { $0.height.equalTo(59) }
            addSeparator(to: row)
            bodyStack.addArrangedSubview(row)
        }
    }

    private func skeletonBar(height: CGFloat, radius: CGFloat) -> UIView {
        UIView().then {
            $0.backgroundColor = SettingsStyle.Color.segmentBackground
            $0.layer.cornerRadius = radius
            $0.snp.makeConstraints { $0.height.equalTo(height) }
        }
    }

    private func addSeparator(to row: UIView) {
        let line = UIView().then { $0.backgroundColor = SettingsStyle.Color.separator }
        row.addSubview(line)
        line.snp.makeConstraints {
            $0.top.equalToSuperview()
            $0.leading.equalToSuperview().inset(16)
            $0.trailing.equalToSuperview()
            $0.height.equalTo(1)
        }
    }

    /// Android BusEmptyRow: a divider, then one centred line (min 60, padding 16/10, 13/18 secondary).
    private func emptyState() -> UIView {
        let container = UIView()
        let label = UILabel()
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.attributedText = SettingsStyle.attributedText(
            String(localized: "bus.c.empty_title"), font: SettingsStyle.font(13),
            color: SettingsStyle.Color.secondaryText, lineHeight: 18, alignment: .center
        )
        container.addSubview(label)
        label.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(16)
            $0.top.greaterThanOrEqualToSuperview().inset(10)
            $0.bottom.lessThanOrEqualToSuperview().inset(10)
            $0.centerY.equalToSuperview()
        }
        container.snp.makeConstraints { $0.height.greaterThanOrEqualTo(60) }
        addSeparator(to: container)
        return container
    }

    private func makeFooter() -> UIView {
        let footer = UIView()
        let top = UIView().then { $0.backgroundColor = SettingsStyle.Color.separator }
        let vertical = UIView().then { $0.backgroundColor = SettingsStyle.Color.separator }
        timetableButton.accessibilityIdentifier = "bus.section.timetable"
        logButton.accessibilityIdentifier = "bus.section.log"
        setButton(timetableButton, title: String(localized: "bus.c.card_timetable"))
        setButton(logButton, title: String(localized: "bus.c.card_log"))
        footer.addSubview(top); footer.addSubview(timetableButton); footer.addSubview(logButton); footer.addSubview(vertical)
        top.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.height.equalTo(1) }
        timetableButton.snp.makeConstraints {
            $0.leading.bottom.equalToSuperview()
            $0.top.equalTo(top.snp.bottom)
            $0.trailing.equalTo(footer.snp.centerX)
        }
        logButton.snp.makeConstraints {
            $0.trailing.bottom.equalToSuperview()
            $0.top.equalTo(top.snp.bottom)
            $0.leading.equalTo(footer.snp.centerX)
        }
        vertical.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.centerY.equalTo(timetableButton)
            $0.height.equalTo(20)
            $0.width.equalTo(1)
        }
        return footer
    }

    /// Android FooterButton: text only, labelLarge 14 bold in primary, visible height 44.
    private func setButton(_ button: UIButton, title: String) {
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            title, font: SettingsStyle.font(14, bold: true), color: SettingsStyle.Color.accent,
            lineHeight: 20, alignment: .center
        )
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 2
        label.isUserInteractionEnabled = false
        label.isAccessibilityElement = false
        button.accessibilityLabel = title
        button.addSubview(label)
        label.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.top.greaterThanOrEqualToSuperview().inset(8)
            $0.bottom.lessThanOrEqualToSuperview().inset(8)
            $0.top.equalToSuperview().inset(12).priority(.high)
            $0.leading.greaterThanOrEqualToSuperview().inset(8)
            $0.trailing.lessThanOrEqualToSuperview().inset(8)
        }
        (button as? BusSectionFooterButton)?.contentView = label
    }

    private func configureButtonTargets() {
        stopInfoButton.addTarget(self, action: #selector(stopInfoTapped), for: .touchUpInside)
        timetableButton.addTarget(self, action: #selector(timetableTapped), for: .touchUpInside)
        logButton.addTarget(self, action: #selector(logTapped), for: .touchUpInside)
    }

    @objc
    private func stopInfoTapped() {
        onStopInfoTap?()
    }

    @objc
    private func timetableTapped() {
        onTimetableTap?()
    }

    @objc
    private func logTapped() {
        onLogTap?()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// Footer action button whose overlaid label dims while pressed.
final class BusSectionFooterButton: UIButton {
    weak var contentView: UIView?

    override var isHighlighted: Bool {
        didSet { contentView?.alpha = isHighlighted ? 0.4 : 1 }
    }
}
