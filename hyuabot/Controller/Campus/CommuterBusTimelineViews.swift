//
//  CommuterBusTimelineViews.swift
//  hyuabot
//
//  Android CommuterScreen.kt FoldRow / StopRow / Rail / BusMarker. Columns: time 20–64, rail 76–88
//  (centre 82), body from 100, map button ending 6 from the edge.
//

import SnapKit
import UIKit

enum CommuterTimelineMetrics {
    static let screenPadding: CGFloat = 20
    static let stopRowMin: CGFloat = 60
    static let timeColumn: CGFloat = 44
    static let railColumn: CGFloat = 12
    static let rowGap: CGFloat = 12
    static let dotCenter: CGFloat = 19
    static let busOffset: CGFloat = 30
    static let mapButton: CGFloat = 48
    static var railLeading: CGFloat { screenPadding + timeColumn + rowGap }
    static var bodyLeading: CGFloat { railLeading + railColumn + rowGap }
}

/// The rows under the hero: an optional fold row, then one row per stop.
final class CommuterTimelineView: UIView {
    var onExpand: (() -> Void)?
    var onOpenMap: ((CommuterStop) -> Void)?

    private let stack = UIStackView()
    private var rows: [CommuterTimelineRow]?

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.timeline"
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Rebuilds the rows only when they change, so a minute tick with nothing new keeps VoiceOver focus in place.
    func configure(rows: [CommuterTimelineRow]) {
        guard rows != self.rows else { return }
        self.rows = rows
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for row in rows {
            switch row {
            case let .fold(hiddenCount, passed):
                let fold = CommuterFoldRowView(hiddenCount: hiddenCount, passed: passed)
                fold.addAction(UIAction { [weak self] _ in self?.onExpand?() }, for: .touchUpInside)
                stack.addArrangedSubview(fold)
            case .stop(let item):
                let view = CommuterStopRowView(item)
                view.onOpenMap = { [weak self] in self?.onOpenMap?(item.stop) }
                stack.addArrangedSubview(view)
            }
        }
        // Later rows are added on top; the bus marker reaches below its own row, so keep it above them.
        stack.arrangedSubviews.reversed().forEach { stack.bringSubviewToFront($0) }
    }
}

/// "이전 정류장 N곳 보기" with a dashed 2pt rail.
final class CommuterFoldRowView: UIControl {
    private let rail: CommuterRailView

    init(hiddenCount: Int, passed: Bool) {
        rail = CommuterRailView(fold: passed)
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.fold"
        isAccessibilityElement = true
        accessibilityTraits = .button
        let text = String(format: String(localized: "commuter.c.fold"), hiddenCount)
        accessibilityLabel = text
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            text, font: SettingsStyle.font(15, bold: true), color: SettingsStyle.Color.accent, lineHeight: 20
        )
        let chevron = UIImageView(image: UIImage(
            systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
        ))
        chevron.tintColor = SettingsStyle.Color.accent
        chevron.contentMode = .center
        chevron.snp.makeConstraints { $0.size.equalTo(14) }
        let content = UIStackView(arrangedSubviews: [label, chevron])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 4
        content.isUserInteractionEnabled = false
        addSubview(rail)
        addSubview(content)
        snp.makeConstraints { $0.height.equalTo(44) }
        rail.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.equalToSuperview().offset(CommuterTimelineMetrics.railLeading)
            $0.width.equalTo(CommuterTimelineMetrics.railColumn)
        }
        content.snp.makeConstraints {
            $0.centerY.equalToSuperview()
            $0.leading.equalToSuperview().offset(CommuterTimelineMetrics.bodyLeading)
            $0.trailing.lessThanOrEqualToSuperview().inset(CommuterTimelineMetrics.screenPadding)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// One stop: time, rail with its dot (and the bus marker), name with a tag pill, detail, map button.
final class CommuterStopRowView: UIView {
    var onOpenMap: (() -> Void)?

    private let item: CommuterStopRow
    private let separator = UIView()

    init(_ item: CommuterStopRow) {
        self.item = item
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.stop.\(item.index)"
        backgroundColor = item.isNear ? SettingsStyle.Android.brandTint : .clear
        snp.makeConstraints { $0.height.greaterThanOrEqualTo(CommuterTimelineMetrics.stopRowMin) }
        build()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func build() {
        let metrics = CommuterTimelineMetrics.self
        let stop = item.stop
        let known = stop.time != nil
        let dim = !known || (item.isPassed && !item.isNear)
        let timeColor: UIColor = dim ? SettingsStyle.Color.secondaryText
            : (stop.isCampus || item.isNear) ? SettingsStyle.Color.accent : SettingsStyle.Color.text
        // An unknown time stays blank; the note under the timeline says why.
        let time = UILabel()
        time.attributedText = SettingsStyle.attributedText(
            stop.time ?? "", font: SettingsStyle.monospacedDigitFont(15, bold: known), color: timeColor, lineHeight: 20
        )
        time.isAccessibilityElement = known
        addSubview(time)
        time.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(metrics.screenPadding)
            $0.width.equalTo(metrics.timeColumn)
            $0.top.equalToSuperview().offset(9)
        }

        let rail = CommuterRailView(row: item)
        addSubview(rail)
        rail.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.equalToSuperview().offset(metrics.railLeading)
            $0.width.equalTo(metrics.railColumn)
        }

        separator.backgroundColor = SettingsStyle.Android.outlineVariant
        separator.isHidden = !item.hasSeparator
        addSubview(separator)
        separator.snp.makeConstraints {
            $0.top.equalToSuperview()
            $0.height.equalTo(1)
            $0.leading.equalToSuperview().offset(metrics.bodyLeading)
            $0.trailing.equalToSuperview().inset(6 + 14)
        }

        let column = makeColumn()
        addSubview(column)
        let map = stop.hasCoordinate ? makeMapButton() : nil
        column.snp.makeConstraints {
            $0.top.equalToSuperview().offset(10)
            $0.bottom.lessThanOrEqualToSuperview().inset(8)
            $0.leading.equalToSuperview().offset(metrics.bodyLeading)
            if let map {
                $0.trailing.equalTo(map.snp.leading).offset(-8)
            } else {
                $0.trailing.equalToSuperview().inset(6 + 14)
            }
        }
    }

    private func makeColumn() -> UIStackView {
        let stop = item.stop
        let name = UILabel()
        name.attributedText = SettingsStyle.attributedText(
            stop.name, font: SettingsStyle.font(16, bold: true),
            color: item.isPassed && !item.isNear ? SettingsStyle.Color.secondaryText : SettingsStyle.Color.text,
            lineHeight: 20, lineBreakMode: .byTruncatingTail
        )
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let nameRow = UIStackView(arrangedSubviews: [name])
        nameRow.axis = .horizontal
        nameRow.alignment = .center
        nameRow.spacing = 6
        nameRow.snp.makeConstraints { $0.height.greaterThanOrEqualTo(20) }
        if let tag = item.tag {
            nameRow.addArrangedSubview(makeTag(tag))
        }
        // Keeps the name and pill at the leading edge instead of stretching the name.
        let spacer = UIView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        nameRow.addArrangedSubview(spacer)
        let column = UIStackView(arrangedSubviews: [nameRow])
        column.axis = .vertical
        column.spacing = 4
        if !stop.detail.isEmpty {
            let detail = UILabel()
            detail.attributedText = SettingsStyle.attributedText(
                stop.detail, font: SettingsStyle.font(13), color: SettingsStyle.Color.secondaryText, lineHeight: 18,
                lineBreakMode: .byTruncatingTail
            )
            column.addArrangedSubview(detail)
        }
        return column
    }

    private func makeTag(_ tag: CommuterStopTag) -> UIView {
        let pill = UIView()
        pill.backgroundColor = item.isNear ? SettingsStyle.Color.background : SettingsStyle.Android.brandTint
        pill.layer.cornerRadius = 11
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            String(localized: tag == .departure ? "commuter.c.tag_departure" : "commuter.c.tag_arrival"),
            font: SettingsStyle.font(12, bold: true), color: SettingsStyle.Color.accent, lineHeight: 16
        )
        pill.addSubview(label)
        label.snp.makeConstraints {
            $0.centerY.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(8)
        }
        pill.snp.makeConstraints { $0.height.equalTo(22) }
        pill.setContentHuggingPriority(.required, for: .horizontal)
        pill.setContentCompressionResistancePriority(.required, for: .horizontal)
        return pill
    }

    private func makeMapButton() -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(
            systemName: "map", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)
        ), for: .normal)
        button.tintColor = SettingsStyle.Color.accent
        button.layer.cornerRadius = CommuterTimelineMetrics.mapButton / 2
        button.accessibilityLabel = String(format: String(localized: "commuter.c.map_a11y"), item.stop.name)
        button.accessibilityIdentifier = "commuter.map.\(item.index)"
        button.addAction(UIAction { [weak self] _ in self?.onOpenMap?() }, for: .touchUpInside)
        addSubview(button)
        button.snp.makeConstraints {
            $0.size.equalTo(CommuterTimelineMetrics.mapButton)
            $0.trailing.equalToSuperview().inset(6)
            $0.centerY.equalToSuperview()
        }
        return button
    }
}

/// The 2pt rail with its dot, or the dashed rail of the fold row. Hosts the bus marker 30 below the dot.
final class CommuterRailView: UIView {
    private enum Kind {
        case stop(CommuterStopRow)
        case fold(passed: Bool)
    }

    private let kind: Kind
    private let topLayer = CAShapeLayer()
    private let bottomLayer = CAShapeLayer()
    private let splitLayer = CAShapeLayer()
    private let ringLayer = CAShapeLayer()
    private let dotLayer = CAShapeLayer()

    init(row: CommuterStopRow) {
        kind = .stop(row)
        super.init(frame: .zero)
        setUp()
        if row.hasBus {
            let marker = CommuterBusMarkerView()
            addSubview(marker)
            marker.snp.makeConstraints {
                $0.centerX.equalToSuperview()
                $0.centerY.equalTo(self.snp.top).offset(CommuterTimelineMetrics.dotCenter + CommuterTimelineMetrics.busOffset)
            }
        }
    }

    init(fold passed: Bool) {
        kind = .fold(passed: passed)
        super.init(frame: .zero)
        setUp()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setUp() {
        isUserInteractionEnabled = false
        [topLayer, bottomLayer, splitLayer, ringLayer, dotLayer].forEach { layer.addSublayer($0) }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _) in view.setNeedsLayout() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let centerX = bounds.midX
        let width: CGFloat = 2
        let brand = SettingsStyle.Color.accent.resolvedColor(with: traitCollection).cgColor
        let done = SettingsStyle.Android.railDone.resolvedColor(with: traitCollection).cgColor
        let surface = SettingsStyle.Color.background.resolvedColor(with: traitCollection).cgColor
        func rect(_ shape: CAShapeLayer, _ color: CGColor?, from: CGFloat, to: CGFloat) {
            shape.fillColor = color
            let frame = CGRect(x: centerX - width / 2, y: from, width: width, height: to - from)
            shape.path = to > from ? UIBezierPath(rect: frame).cgPath : nil
        }
        switch kind {
        case .fold(let passed):
            let path = UIBezierPath()
            path.move(to: CGPoint(x: centerX, y: 0))
            path.addLine(to: CGPoint(x: centerX, y: bounds.height))
            topLayer.path = path.cgPath
            topLayer.fillColor = nil
            topLayer.strokeColor = passed ? done : brand
            topLayer.lineWidth = width
            topLayer.lineDashPattern = [2, 2]
        case .stop(let row):
            let dotY = CommuterTimelineMetrics.dotCenter
            let radius: CGFloat = switch row.dot {
            case .near: 6
            case .passed: 4
            case .filled, .hollow: 5
            }
            switch row.railTop {
            case .hidden: rect(topLayer, nil, from: 0, to: 0)
            case .done: rect(topLayer, done, from: 0, to: dotY - radius)
            case .brand, .split: rect(topLayer, brand, from: 0, to: dotY - radius)
            }
            rect(splitLayer, nil, from: 0, to: 0)
            switch row.railBottom {
            case .hidden: rect(bottomLayer, nil, from: 0, to: 0)
            case .done: rect(bottomLayer, done, from: dotY + radius, to: bounds.height)
            case .brand: rect(bottomLayer, brand, from: dotY + radius, to: bounds.height)
            case .split:
                let split = dotY + CommuterTimelineMetrics.busOffset
                rect(bottomLayer, done, from: dotY + radius, to: split)
                rect(splitLayer, brand, from: split, to: bounds.height)
            }
            drawDot(row.dot, center: CGPoint(x: centerX, y: dotY), radius: radius, brand: brand, done: done, surface: surface)
        }
    }

    private func drawDot(_ dot: CommuterDot, center: CGPoint, radius: CGFloat, brand: CGColor, done: CGColor, surface: CGColor) {
        func circle(_ dotRadius: CGFloat) -> CGPath {
            UIBezierPath(arcCenter: center, radius: dotRadius, startAngle: 0, endAngle: .pi * 2, clockwise: true).cgPath
        }
        ringLayer.path = nil
        dotLayer.lineWidth = 0
        dotLayer.strokeColor = nil
        switch dot {
        case .near:
            ringLayer.path = circle(radius + 3)
            ringLayer.fillColor = surface
            dotLayer.path = circle(radius)
            dotLayer.fillColor = brand
        case .passed:
            dotLayer.path = circle(radius)
            dotLayer.fillColor = done
        case .filled:
            dotLayer.path = circle(radius)
            dotLayer.fillColor = brand
        case .hollow:
            ringLayer.path = circle(radius)
            ringLayer.fillColor = surface
            dotLayer.path = circle(radius - 1)
            dotLayer.fillColor = nil
            dotLayer.strokeColor = brand
            dotLayer.lineWidth = 2
        }
    }
}

/// The estimated bus: a 20 circle with a 2pt surface ring and a white bus icon, and an accent ping every 1.8 s.
final class CommuterBusMarkerView: UIView {
    private let ping = UIView()
    private let ring = UIView()
    private let core = UIView()

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.bus"
        isAccessibilityElement = true
        accessibilityTraits = .image
        accessibilityLabel = String(localized: "commuter.c.bus_a11y")
        isUserInteractionEnabled = false
        ping.backgroundColor = SettingsStyle.Android.accent
        ping.layer.cornerRadius = 10
        ring.backgroundColor = SettingsStyle.Color.background
        ring.layer.cornerRadius = 12
        core.backgroundColor = SettingsStyle.Android.commuterBusMarker
        core.layer.cornerRadius = 10
        let icon = UIImageView(image: UIImage(
            systemName: "bus.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)
        ))
        icon.tintColor = .white
        [ping, ring, core].forEach(addSubview)
        core.addSubview(icon)
        ping.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(20) }
        ring.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(24) }
        core.snp.makeConstraints { $0.edges.equalToSuperview() }
        icon.snp.makeConstraints { $0.center.equalToSuperview() }
        snp.makeConstraints { $0.size.equalTo(20) }
        startPing()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Core Animation drops animations when a view leaves the window; restart on return.
        if window != nil { startPing() }
    }

    private func startPing() {
        ping.layer.removeAllAnimations()
        guard !UIAccessibility.isReduceMotionEnabled else {
            ping.isHidden = true
            return
        }
        ping.isHidden = false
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
        group.timingFunction = CAMediaTimingFunction(controlPoints: 0, 0, 0.2, 1)
        ping.layer.opacity = 0
        ping.layer.add(group, forKey: "ping")
    }
}
