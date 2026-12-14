//
//  BusApproachTimelineView.swift
//  hyuabot
//
//  The "버스 위치" card: a vertical line with one dot per stop (a bus marker where a bus is), farthest stop on top
//  and the user's stop last. Rows follow the stop sheet direction rows: single line, min 44, padding 16/10.
//

import SnapKit
import Then
import UIKit

final class BusApproachTimelineView: UIView {
    enum State: Equatable {
        case loading
        case failed
        case loaded(BusApproachLayout)
    }

    var onRetry: (() -> Void)?
    private(set) var state: State?
    /// Skeleton rows while loading.
    private static let skeletonRows = 5
    /// Bus markers use this route's badge colour.
    var routeName = ""
    private let body = UIStackView()
    /// Leading of the rail column and of the inset dividers.
    private static let railCenter: CGFloat = 26
    private static let textLeading: CGFloat = 44

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Android.sheetCard
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        accessibilityIdentifier = "bus.approach.timeline"
        body.axis = .vertical
        addSubview(body)
        body.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Rebuilds the rows only when `state` differs, so a same-data refresh keeps VoiceOver focus.
    /// Returns whether anything changed; a change after the first render posts `.layoutChanged`.
    @discardableResult
    func render(_ state: State) -> Bool {
        guard state != self.state else { return false }
        let isFirst = self.state == nil
        self.state = state
        body.arrangedSubviews.forEach { view in body.removeArrangedSubview(view); view.removeFromSuperview() }
        // While loading the card is one element read as "loading"; otherwise its rows are the elements.
        isAccessibilityElement = state == .loading
        accessibilityLabel = state == .loading ? String(localized: "bus.approach.loading_a11y") : nil
        build(state)
        if !isFirst { UIAccessibility.post(notification: .layoutChanged, argument: nil) }
        return true
    }

    private func build(_ state: State) {
        switch state {
        case .loading:
            (0..<Self.skeletonRows).forEach { body.addArrangedSubview(skeletonRow(index: $0)) }
        case .failed:
            body.addArrangedSubview(errorRow())
        case let .loaded(layout):
            if !layout.hasVehicles {
                body.addArrangedSubview(messageRow(String(localized: "bus.approach.no_vehicles")))
            }
            for (index, row) in layout.rows.enumerated() {
                // The collapsed "⋮" row has no divider above or below it.
                if case .collapsed = row.kind {
                    body.addArrangedSubview(BusApproachCollapsedRowView(row: row))
                    continue
                }
                let followsCollapsed = index > 0 && layout.rows[index - 1].kind.isCollapsed
                let showsDivider = (index > 0 || !layout.hasVehicles) && !followsCollapsed
                let view = BusApproachStopRowView(
                    row: row, isFirst: index == 0, isLast: index == layout.rows.count - 1,
                    showsDivider: showsDivider, markerColor: SettingsStyle.Android.busBadgeFill(routeName: routeName)
                )
                body.addArrangedSubview(view)
            }
        }
    }

    /// Same bars as the realtime card skeleton, sized to a 44 stop row.
    private func skeletonRow(index: Int) -> UIView {
        let row = UIView()
        let dot = skeletonBar(height: 8, radius: 4)
        let name = skeletonBar(height: 14, radius: 6)
        let right = skeletonBar(height: 14, radius: 6)
        [dot, name, right].forEach(row.addSubview)
        dot.snp.makeConstraints {
            $0.centerX.equalTo(row.snp.leading).offset(Self.railCenter)
            $0.centerY.equalToSuperview()
            $0.width.equalTo(8)
        }
        name.snp.makeConstraints {
            $0.leading.equalToSuperview().inset(Self.textLeading)
            $0.centerY.equalToSuperview()
            $0.width.equalTo(row.snp.width).multipliedBy([0.42, 0.34, 0.5, 0.38, 0.3][index % 5])
        }
        right.snp.makeConstraints {
            $0.trailing.equalToSuperview().inset(16)
            $0.centerY.equalToSuperview()
            $0.width.equalTo(index.isMultiple(of: 2) ? 0 : 64)
        }
        row.snp.makeConstraints { $0.height.equalTo(44) }
        if index > 0 { BusApproachStopRowView.addDivider(to: row, leading: Self.textLeading) }
        row.isAccessibilityElement = false
        return row
    }

    private func skeletonBar(height: CGFloat, radius: CGFloat) -> UIView {
        UIView().then {
            $0.backgroundColor = SettingsStyle.Color.segmentBackground
            $0.layer.cornerRadius = radius
            $0.snp.makeConstraints { $0.height.equalTo(height) }
        }
    }

    private func messageLabel(_ text: String) -> UILabel {
        UILabel().then {
            $0.numberOfLines = 0
            $0.adjustsFontForContentSizeCategory = true
            $0.attributedText = SettingsStyle.attributedText(
                text, font: SettingsStyle.font(13), color: SettingsStyle.Color.secondaryText, lineHeight: 18, alignment: .center
            )
        }
    }

    private func messageRow(_ text: String) -> UIView {
        let row = UIView()
        let label = messageLabel(text)
        label.accessibilityIdentifier = "bus.approach.message"
        row.addSubview(label)
        label.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)) }
        row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        return row
    }

    private func errorRow() -> UIView {
        let label = messageLabel(String(localized: "bus.approach.error"))
        label.accessibilityIdentifier = "bus.approach.error"
        let retry = UIButton(type: .system)
        var configuration = UIButton.Configuration.plain()
        configuration.attributedTitle = AttributedString(
            String(localized: "bus.c.retry"), attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        configuration.baseForegroundColor = SettingsStyle.Color.accent
        retry.configuration = configuration
        retry.accessibilityIdentifier = "bus.approach.retry"
        retry.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [label, retry])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        let row = UIView()
        row.addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 20, left: 16, bottom: 12, right: 16)) }
        retry.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        return row
    }

    @objc
    private func retryTapped() {
        onRetry?()
    }
}

/// A run of omitted stops: only "⋮" on the rail. Not interactive; VoiceOver reads "정류장 N개 생략".
final class BusApproachCollapsedRowView: UIView {
    let row: BusApproachRowModel
    static let height: CGFloat = 32

    init(row: BusApproachRowModel) {
        self.row = row
        super.init(frame: .zero)
        if case let .collapsed(sequence) = row.id {
            tag = sequence
            accessibilityIdentifier = "bus.approach.collapsed.\(sequence)"
        }
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        accessibilityLabel = BusApproachLogic.accessibilityText(row)
        let dots = UIStackView(arrangedSubviews: (0..<3).map { _ in
            UIView().then {
                $0.backgroundColor = SettingsStyle.Color.chevron
                $0.layer.cornerRadius = 1.5
                $0.snp.makeConstraints { $0.size.equalTo(3) }
            }
        })
        dots.axis = .vertical
        dots.spacing = 3
        dots.accessibilityIdentifier = "bus.approach.collapsed_dots"
        addSubview(dots)
        dots.snp.makeConstraints { make in
            make.centerX.equalTo(snp.leading).offset(26)
            make.centerY.equalToSuperview()
        }
        snp.makeConstraints { $0.height.equalTo(Self.height) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// One stop: rail (line + dot or bus marker), the name on the left, "3전 · 22석" on the right.
final class BusApproachStopRowView: UIView {
    let row: BusApproachRowModel
    private let markerColor: UIColor
    private weak var marker: UIView?
    private let line = UIStackView()
    private let spacer = UIView()
    private weak var nameLabel: UILabel?
    private weak var trailingLabel: UILabel?
    private static let railCenter: CGFloat = 26
    private static let textLeading: CGFloat = 44

    init(row: BusApproachRowModel, isFirst: Bool, isLast: Bool, showsDivider: Bool, markerColor: UIColor) {
        self.row = row
        self.markerColor = markerColor
        super.init(frame: .zero)
        if case let .station(sequence) = row.id {
            tag = sequence
            accessibilityIdentifier = "bus.approach.stop.\(sequence)"
        } else {
            accessibilityIdentifier = "bus.approach.current"
        }
        isAccessibilityElement = true
        accessibilityLabel = BusApproachLogic.accessibilityText(row)
        buildRail(isFirst: isFirst, isLast: isLast)
        buildContent()
        if showsDivider { Self.addDivider(to: self, leading: Self.textLeading) }
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(44) }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.applyMarkerColors()
        }
    }

    /// Layer colours are resolved by hand so the dot rings follow light and dark mode.
    private func applyMarkerColors() {
        guard let marker else { return }
        switch row.kind {
        case .currentStop: marker.layer.borderColor = SettingsStyle.Color.accentFill.resolvedColor(with: traitCollection).cgColor
        case .stop:
            // Non-stopping stops get a lighter ring.
            let ring = SettingsStyle.Color.chevron.resolvedColor(with: traitCollection)
            marker.layer.borderColor = (row.isNonStop ? ring.withAlphaComponent(0.6) : ring).cgColor
        default: break
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func addDivider(to view: UIView, leading: CGFloat) {
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Android.sheetCardDivider
        divider.accessibilityIdentifier = "bus.approach.divider"
        view.addSubview(divider)
        divider.snp.makeConstraints { make in
            make.top.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(leading)
            make.height.equalTo(1)
        }
    }

    private func buildRail(isFirst: Bool, isLast: Bool) {
        let top = UIView().then { $0.backgroundColor = SettingsStyle.Android.sheetCardRail; $0.isHidden = isFirst }
        let bottom = UIView().then { $0.backgroundColor = SettingsStyle.Android.sheetCardRail; $0.isHidden = isLast }
        let marker = makeMarker()
        self.marker = marker
        [top, bottom, marker].forEach(addSubview)
        applyMarkerColors()
        top.snp.makeConstraints { make in
            make.centerX.equalTo(snp.leading).offset(Self.railCenter)
            make.width.equalTo(2)
            make.top.equalToSuperview()
            make.bottom.equalTo(snp.centerY)
        }
        bottom.snp.makeConstraints { make in
            make.centerX.width.equalTo(top)
            make.top.equalTo(snp.centerY)
            make.bottom.equalToSuperview()
        }
        marker.snp.makeConstraints { make in
            make.centerX.equalTo(snp.leading).offset(Self.railCenter)
            make.centerY.equalToSuperview()
        }
    }

    private func makeMarker() -> UIView {
        switch row.kind {
        case .bus:
            let symbol = UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
            let icon = UIImageView(image: UIImage(systemName: "bus.fill", withConfiguration: symbol))
            icon.tintColor = .white
            icon.contentMode = .center
            let badge = UIView()
            badge.backgroundColor = markerColor
            badge.layer.cornerRadius = 11
            badge.addSubview(icon)
            icon.snp.makeConstraints { $0.center.equalToSuperview() }
            badge.snp.makeConstraints { $0.size.equalTo(22) }
            badge.accessibilityIdentifier = "bus.approach.bus_marker"
            return badge
        case .currentStop:
            let dot = UIView()
            dot.backgroundColor = SettingsStyle.Color.accent
            dot.layer.cornerRadius = 7
            dot.layer.borderWidth = 3
            dot.snp.makeConstraints { $0.size.equalTo(14) }
            dot.accessibilityIdentifier = "bus.approach.current_dot"
            return dot
        default:
            // .stop; collapsed runs use BusApproachCollapsedRowView.
            let dot = UIView()
            dot.backgroundColor = SettingsStyle.Android.sheetCard
            dot.layer.cornerRadius = 4
            dot.layer.borderWidth = 2
            dot.snp.makeConstraints { $0.size.equalTo(8) }
            return dot
        }
    }

    private func buildContent() {
        let name = UILabel()
        name.adjustsFontForContentSizeCategory = true
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        name.accessibilityIdentifier = "bus.approach.name"
        line.addArrangedSubview(name)
        line.spacing = 6
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        line.addArrangedSubview(spacer)
        if let trailing = trailingText() {
            let label = UILabel()
            label.adjustsFontForContentSizeCategory = true
            label.setContentHuggingPriority(.required, for: .horizontal)
            label.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
            label.accessibilityIdentifier = "bus.approach.trailing"
            label.attributedText = trailing
            line.setCustomSpacing(12, after: spacer)
            line.addArrangedSubview(label)
            trailingLabel = label
        }
        nameLabel = name
        applyContentSize()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.applyContentSize()
        }
        addSubview(line)
        line.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(Self.textLeading)
            make.trailing.equalToSuperview().inset(16)
            make.top.bottom.equalToSuperview().inset(10)
        }
    }

    /// At accessibility text sizes the name and "3전 · 22석" stack and wrap; otherwise one line where the name truncates first.
    private func applyContentSize() {
        let isLarge = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        line.axis = isLarge ? .vertical : .horizontal
        line.alignment = isLarge ? .leading : .center
        spacer.isHidden = isLarge
        nameLabel?.numberOfLines = isLarge ? 0 : 1
        nameLabel?.attributedText = nameText(lineBreakMode: isLarge ? .byWordWrapping : .byTruncatingTail)
        trailingLabel?.numberOfLines = isLarge ? 0 : 1
    }

    private func nameText(lineBreakMode: NSLineBreakMode) -> NSAttributedString {
        SettingsStyle.attributedText(
            row.name, font: SettingsStyle.font(15, bold: row.kind == .currentStop),
            color: row.isNonStop ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text,
            lineHeight: 20, lineBreakMode: lineBreakMode
        )
    }

    /// "3전 · 22석" or "3전 · 2대" in one style; "0석" is bold in the error colour like the arrival rows.
    private func trailingText() -> NSAttributedString? {
        guard let parts = BusApproachLogic.trailingParts(row) else { return nil }
        let base = SettingsStyle.attributedText(
            " ", font: SettingsStyle.monospacedDigitFont(15, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 20, alignment: .right
        ).attributes(at: 0, effectiveRange: nil)
        let result = NSMutableAttributedString(string: parts.stops, attributes: base)
        if let detail = parts.detail {
            var detailAttributes = base
            if parts.isFull { detailAttributes[.foregroundColor] = SettingsStyle.Android.error }
            result.append(NSAttributedString(string: " · ", attributes: base))
            result.append(NSAttributedString(string: detail, attributes: detailAttributes))
        }
        return result
    }
}
