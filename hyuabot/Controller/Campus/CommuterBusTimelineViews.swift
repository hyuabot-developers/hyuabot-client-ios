//
//  CommuterBusTimelineViews.swift
//  hyuabot
//
//  Full-width stop list of the commuter screen (Android CommuterScreen.kt `FoldRow`, `StopRow`, `Rail`, `BusMarker`).
//  Alignment: time column 20-64, rail 76-88, body from 100.
//

import UIKit

enum CommuterBoard {
    static let screenPadding: CGFloat = 20
    static let stopRowMin: CGFloat = 60
    static let railColumn: CGFloat = 12
    static let railWidth: CGFloat = 2
    static let rowGap: CGFloat = 12
    static let dotCenter: CGFloat = 19
    static let busOffset: CGFloat = 30
    static let mapButton: CGFloat = 48

    /// 44pt at the default size, widened with the text size so "06:35" never wraps.
    static var timeColumn: CGFloat {
        let scale = UIFontMetrics(forTextStyle: .body).scaledValue(for: 1)
        return 44 * (1 + max(0, scale - 1) * 0.8)
    }

    /// Rows sit on the screen background, so rings and hollow dots use it as their "surface".
    static var surface: UIColor { SettingsStyle.Color.background }
}

/// Rail segments and the stop dot for one row.
private final class CommuterRailView: UIView {
    private let row: CommuterStopRow

    init(row: CommuterStopRow) {
        self.row = row
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        isUserInteractionEnabled = false
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: CommuterRailView, _) in
            view.setNeedsDisplay()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let centerX = bounds.midX
        let dotY = CommuterBoard.dotCenter
        let radius: CGFloat = switch row.dot {
        case .near: 6
        case .passed: 4
        case .filled, .hollow: 5
        }
        let done = SettingsStyle.Color.commuterRailDone
        let brand = SettingsStyle.Color.link
        func fill(_ color: UIColor, from start: CGFloat, to end: CGFloat) {
            guard end > start else { return }
            color.setFill()
            UIRectFill(CGRect(x: centerX - CommuterBoard.railWidth / 2, y: start, width: CommuterBoard.railWidth, height: end - start))
        }
        switch row.railTop {
        case .hidden: break
        case .done: fill(done, from: 0, to: dotY - radius)
        case .brand, .split: fill(brand, from: 0, to: dotY - radius)
        }
        switch row.railBottom {
        case .hidden: break
        case .done: fill(done, from: dotY + radius, to: bounds.height)
        case .brand: fill(brand, from: dotY + radius, to: bounds.height)
        case .split:
            let split = dotY + CommuterBoard.busOffset
            fill(done, from: dotY + radius, to: split)
            fill(brand, from: split, to: bounds.height)
        }
        let center = CGPoint(x: centerX, y: dotY)
        func circle(_ radius: CGFloat) -> UIBezierPath {
            UIBezierPath(arcCenter: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        }
        switch row.dot {
        case .near:
            CommuterBoard.surface.setFill()
            circle(radius + 3).fill()
            brand.setFill()
            circle(radius).fill()
        case .passed:
            done.setFill()
            circle(radius).fill()
        case .filled:
            brand.setFill()
            circle(radius).fill()
        case .hollow:
            CommuterBoard.surface.setFill()
            circle(radius).fill()
            let stroke = circle(radius - 1)
            stroke.lineWidth = 2
            brand.setStroke()
            stroke.stroke()
        }
    }
}

/// Bus position estimated from the timetable: a 20pt circle on a surface ring with a white bus, plus a ping.
final class CommuterBusMarkerView: UIView {
    private let ping = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "commuter.bus.accessibility")
        accessibilityTraits = .image
        accessibilityIdentifier = "commuter.bus"
        let ring = UIView()
        ring.backgroundColor = CommuterBoard.surface
        ring.layer.cornerRadius = 12
        let disc = UIView()
        disc.backgroundColor = SettingsStyle.Color.commuterBusMarker
        disc.layer.cornerRadius = 10
        let icon = UIImageView(image: UIImage(
            systemName: "bus.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
        ))
        icon.tintColor = .white
        icon.contentMode = .center
        ping.backgroundColor = SettingsStyle.Color.accentStrong
        ping.layer.cornerRadius = 10
        ping.alpha = 0
        [ping, ring, disc, icon].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.isUserInteractionEnabled = false
            addSubview($0)
        }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 24),
            heightAnchor.constraint(equalToConstant: 24),
            ring.widthAnchor.constraint(equalToConstant: 24),
            ring.heightAnchor.constraint(equalToConstant: 24),
            disc.widthAnchor.constraint(equalToConstant: 20),
            disc.heightAnchor.constraint(equalToConstant: 20),
            ping.widthAnchor.constraint(equalToConstant: 20),
            ping.heightAnchor.constraint(equalToConstant: 20),
            icon.widthAnchor.constraint(equalToConstant: 12),
            icon.heightAnchor.constraint(equalToConstant: 12)
        ])
        for view in [ring, disc, ping, icon] {
            view.centerXAnchor.constraint(equalTo: centerXAnchor).isActive = true
            view.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        ping.layer.removeAnimation(forKey: "commuterBusPing")
        // Reduce Motion skips the ping.
        guard window != nil, !UIAccessibility.isReduceMotionEnabled else { return }
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 1
        scale.toValue = 2.1
        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = 0.45
        opacity.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [scale, opacity]
        group.duration = 1.8
        group.repeatCount = .infinity
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        ping.layer.add(group, forKey: "commuterBusPing")
    }
}

/// Dashed rail for the folded "earlier stops" row.
private final class CommuterDashView: UIView {
    private let passed: Bool

    init(passed: Bool) {
        self.passed = passed
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        isUserInteractionEnabled = false
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: CommuterDashView, _) in
            view.setNeedsDisplay()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: bounds.midX, y: 0))
        path.addLine(to: CGPoint(x: bounds.midX, y: bounds.height))
        path.lineWidth = CommuterBoard.railWidth
        path.setLineDash([2, 2], count: 2, phase: 0)
        (passed ? SettingsStyle.Color.commuterRailDone : SettingsStyle.Color.link).setStroke()
        path.stroke()
    }
}

/// Full-width timeline: an optional fold row and one row per stop, no card.
final class CommuterStopListView: UIView {
    var onExpand: (() -> Void)?
    var onOpenMap: ((CommuterStop) -> Void)?
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "commuter.timeline"
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(rows: [CommuterTimelineRow]) {
        stack.arrangedSubviews.forEach {
            stack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        for row in rows {
            switch row {
            case let .fold(hiddenCount, passed): stack.addArrangedSubview(makeFold(hiddenCount: hiddenCount, passed: passed))
            case let .stop(stopRow): stack.addArrangedSubview(makeStop(stopRow))
            }
        }
    }

    private func makeFold(hiddenCount: Int, passed: Bool) -> UIView {
        let button = UIControl()
        button.accessibilityIdentifier = "commuter.fold"
        button.isAccessibilityElement = true
        button.accessibilityTraits = .button
        let title = String(localized: "commuter.fold.\(hiddenCount)")
        button.accessibilityLabel = title
        let dash = CommuterDashView(passed: passed)
        let label = CommuterText.label(title, size: 15, line: 20, color: SettingsStyle.Color.link, bold: true)
        let chevron = UIImageView(image: UIImage(
            systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        ))
        chevron.tintColor = SettingsStyle.Color.link
        let text = UIStackView(arrangedSubviews: [label, chevron])
        text.spacing = 4
        text.alignment = .center
        [dash, text].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.isUserInteractionEnabled = false
            button.addSubview($0)
        }
        let railLeading = CommuterBoard.screenPadding + CommuterBoard.timeColumn + CommuterBoard.rowGap
        NSLayoutConstraint.activate([
            button.heightAnchor.constraint(equalToConstant: 44),
            dash.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: railLeading),
            dash.widthAnchor.constraint(equalToConstant: CommuterBoard.railColumn),
            dash.topAnchor.constraint(equalTo: button.topAnchor),
            dash.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            text.leadingAnchor.constraint(equalTo: dash.trailingAnchor, constant: CommuterBoard.rowGap),
            text.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -CommuterBoard.screenPadding),
            text.centerYAnchor.constraint(equalTo: button.centerYAnchor)
        ])
        button.addAction(UIAction { [weak self] _ in self?.onExpand?() }, for: .touchUpInside)
        return button
    }

    private func makeStop(_ item: CommuterStopRow) -> UIView {
        let row = UIView()
        row.accessibilityIdentifier = "commuter.stop.\(item.index)"
        row.backgroundColor = item.isNear ? SettingsStyle.Color.brandTint : .clear
        // The bus marker hangs below its row, so that row draws above the next one.
        if item.hasBus { row.layer.zPosition = 1 }
        let time = makeTime(item)
        let rail = CommuterRailView(row: item)
        let body = makeBody(item)
        [time, rail, body].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview($0)
        }
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: CommuterBoard.stopRowMin),
            time.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: CommuterBoard.screenPadding),
            time.widthAnchor.constraint(equalToConstant: CommuterBoard.timeColumn),
            time.topAnchor.constraint(equalTo: row.topAnchor, constant: 9),
            rail.leadingAnchor.constraint(equalTo: time.trailingAnchor, constant: CommuterBoard.rowGap),
            rail.widthAnchor.constraint(equalToConstant: CommuterBoard.railColumn),
            rail.topAnchor.constraint(equalTo: row.topAnchor),
            rail.bottomAnchor.constraint(equalTo: row.bottomAnchor),
            body.leadingAnchor.constraint(equalTo: rail.trailingAnchor, constant: CommuterBoard.rowGap),
            body.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -6),
            body.topAnchor.constraint(equalTo: row.topAnchor),
            body.bottomAnchor.constraint(equalTo: row.bottomAnchor)
        ])
        if item.hasBus {
            let marker = CommuterBusMarkerView()
            marker.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(marker)
            NSLayoutConstraint.activate([
                marker.centerXAnchor.constraint(equalTo: rail.centerXAnchor),
                marker.centerYAnchor.constraint(equalTo: row.topAnchor, constant: CommuterBoard.dotCenter + CommuterBoard.busOffset)
            ])
        }
        return row
    }

    private func makeTime(_ item: CommuterStopRow) -> UILabel {
        let known = item.stop.time != nil
        let dim = !known || (item.isPassed && !item.isNear)
        let color = dim ? SettingsStyle.Color.secondaryText
            : (item.stop.isCampus || item.isNear ? SettingsStyle.Color.link : SettingsStyle.Color.text)
        let label = CommuterText.label(item.stop.time ?? "—", size: 15, line: 20, color: color, bold: known, mono: true)
        label.numberOfLines = 1
        label.isAccessibilityElement = false
        return label
    }

    private func makeBody(_ item: CommuterStopRow) -> UIView {
        let body = UIView()
        if item.hasSeparator {
            let separator = UIView()
            separator.backgroundColor = SettingsStyle.Color.separator
            separator.translatesAutoresizingMaskIntoConstraints = false
            body.addSubview(separator)
            NSLayoutConstraint.activate([
                separator.topAnchor.constraint(equalTo: body.topAnchor),
                separator.leadingAnchor.constraint(equalTo: body.leadingAnchor),
                separator.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -14),
                separator.heightAnchor.constraint(equalToConstant: 1)
            ])
        }
        let column = makeTextColumn(item)
        column.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: body.topAnchor, constant: 10),
            column.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            column.bottomAnchor.constraint(lessThanOrEqualTo: body.bottomAnchor, constant: -10)
        ])
        guard item.stop.hasCoordinate else {
            column.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -14).isActive = true
            return body
        }
        let map = makeMapButton(item)
        map.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(map)
        NSLayoutConstraint.activate([
            map.widthAnchor.constraint(equalToConstant: CommuterBoard.mapButton),
            map.heightAnchor.constraint(equalToConstant: CommuterBoard.mapButton),
            map.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            map.centerYAnchor.constraint(equalTo: body.centerYAnchor),
            column.trailingAnchor.constraint(equalTo: map.leadingAnchor, constant: -8)
        ])
        return body
    }

    private func makeTextColumn(_ item: CommuterStopRow) -> UIStackView {
        let name = CommuterText.label(
            item.stop.name, size: 16, line: 20,
            color: item.isPassed && !item.isNear ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text, bold: true
        )
        name.numberOfLines = 1
        name.setContentHuggingPriority(.defaultLow, for: .horizontal)
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let nameRow = UIStackView(arrangedSubviews: [name])
        nameRow.spacing = 6
        nameRow.alignment = .center
        var parts = [item.stop.time ?? "—", item.stop.name]
        if let tag = item.tag {
            let text = tag == .departure ? String(localized: "commuter.tag.departure") : String(localized: "commuter.tag.arrival")
            nameRow.addArrangedSubview(makePill(text, near: item.isNear))
            parts.append(text)
        }
        let spacer = UIView()
        spacer.setContentHuggingPriority(.fittingSizeLevel, for: .horizontal)
        nameRow.addArrangedSubview(spacer)
        let column = UIStackView(arrangedSubviews: [nameRow])
        column.axis = .vertical
        column.spacing = 4
        if !item.stop.detail.isEmpty {
            let detail = CommuterText.label(item.stop.detail, size: 13, line: 18, color: SettingsStyle.Color.secondaryText)
            detail.numberOfLines = 1
            column.addArrangedSubview(detail)
            parts.append(item.stop.detail)
        }
        if item.isNear { parts.append(String(localized: "commuter.near")) }
        column.isAccessibilityElement = true
        column.accessibilityLabel = parts.joined(separator: ", ")
        return column
    }

    private func makePill(_ text: String, near: Bool) -> UIView {
        let pill = UIView()
        pill.backgroundColor = near ? CommuterBoard.surface : SettingsStyle.Color.brandTint
        pill.layer.cornerRadius = 11
        let label = CommuterText.label(text, size: 12, line: 16, color: SettingsStyle.Color.link, bold: true)
        label.translatesAutoresizingMaskIntoConstraints = false
        pill.addSubview(label)
        NSLayoutConstraint.activate([
            pill.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),
            label.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -8),
            label.topAnchor.constraint(greaterThanOrEqualTo: pill.topAnchor, constant: 3),
            label.centerYAnchor.constraint(equalTo: pill.centerYAnchor)
        ])
        pill.setContentHuggingPriority(.required, for: .horizontal)
        pill.setContentCompressionResistancePriority(.required, for: .horizontal)
        return pill
    }

    private func makeMapButton(_ item: CommuterStopRow) -> UIButton {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: "map", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .regular))
        config.baseForegroundColor = SettingsStyle.Color.link
        config.cornerStyle = .capsule
        let button = UIButton(configuration: config)
        button.accessibilityLabel = String(localized: "commuter.map.accessibility.\(item.stop.name)")
        button.accessibilityIdentifier = "commuter.map.\(item.index)"
        let stop = item.stop
        button.addAction(UIAction { [weak self] _ in self?.onOpenMap?(stop) }, for: .touchUpInside)
        return button
    }
}
