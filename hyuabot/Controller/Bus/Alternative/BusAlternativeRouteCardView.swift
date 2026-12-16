//
//  BusAlternativeRouteCardView.swift
//  hyuabot
//
//  Route-guidance-sign style card: one origin bar forks into a lane per option. Every lane is the same length, its
//  legs drawn as coloured arrow bars with the mode badge above and the boarding place and time below.
//

import SnapKit
import UIKit

extension BusAlternativePlace {
    var title: String {
        switch self {
        case .shuttlecock: String(localized: "bus.alternative.place.shuttlecock")
        case .dormitory: String(localized: "bus.alternative.place.dormitory")
        case .kitech: String(localized: "bus.alternative.place.kitech")
        case .convention: String(localized: "bus.alternative.place.convention")
        case .handae: String(localized: "bus.alternative.place.handae")
        case .sangnoksu: String(localized: "bus.alternative.place.sangnoksu")
        case .sadang: String(localized: "bus.alternative.place.sadang")
        case .hanyangEntrance: String(localized: "bus.alternative.place.hanyang_entrance")
        case .suwonStation: String(localized: "bus.alternative.place.suwon")
        case let .seoul(stop): stop.title
        }
    }
}

extension BusAlternativeMode {
    var title: String {
        switch self {
        case .shuttle: String(localized: "bus.alternative.mode.shuttle")
        case let .bus(name): name
        case .line4: String(localized: "bus.alternative.mode.line4")
        case .suinBundang: String(localized: "bus.alternative.mode.suin")
        case .line2: String(localized: "bus.alternative.mode.line2")
        case .walk: String(localized: "bus.alternative.mode.walk")
        }
    }

    static let line2Color = UIColor(red: 0, green: 0xA8 / 255, blue: 0x4D / 255, alpha: 1)

    var fill: UIColor {
        switch self {
        case .shuttle: SettingsStyle.Color.shuttleRouteDirect
        case let .bus(name): SettingsStyle.Android.busBadgeFill(routeName: name)
        case .line4: SettingsStyle.Android.line4
        case .suinBundang: SettingsStyle.Android.suin
        case .line2: Self.line2Color
        case .walk: SettingsStyle.Color.secondaryText
        }
    }

    /// Text on the badge; the Suin-Bundang yellow needs dark text.
    var ink: UIColor {
        self == .suinBundang ? UIColor(white: 0.1, alpha: 1) : .white
    }
}

final class BusAlternativeRouteCardView: UIView {
    private let sign = BusAlternativeSignView()
    private var rendered: ([BusAlternativeOption], Int)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = SettingsStyle.Metric.cardRadius
        clipsToBounds = true
        accessibilityIdentifier = "bus.alternative.card"
        addSubview(sign)
        sign.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// `now` only labels clock times; the options' minutes are already relative to it.
    func configure(options: [BusAlternativeOption], now: Date = .now) {
        let minuteStamp = Int(now.timeIntervalSince1970 / 60)
        if let rendered, rendered.0 == options, rendered.1 == minuteStamp {
            return
        }
        rendered = (options, minuteStamp)
        sign.configure(options: options, now: now)
    }

    static func clock(_ now: Date, plus minutes: Int) -> String {
        ShuttleDisplayLogic.clockText(now.addingTimeInterval(TimeInterval(minutes * 60)))
    }
}

/// The sign: a short origin bar with one slot per lane, from which every lane sweeps out along an S-curve in its
/// first leg's colour. Every lane runs from the same start x to the same end x, split evenly between its legs, and
/// ends in the destination name above the arrival time, the pair centred on the line.
final class BusAlternativeSignView: UIView {
    enum Metric {
        static let bar: CGFloat = 8
        static let tip: CGFloat = 6
        static let gap: CGFloat = 2
        /// Width of the origin bar; its height stacks one bar-high slot per lane, `gap` apart.
        static let originWidth: CGFloat = 6
        /// Widest the destination column may get, and its gap from the last arrow tip. The column shrinks to fit
        /// its text so the right inset matches the left one.
        static let destinationWidth: CGFloat = 56
        static let destinationGap: CGFloat = 6
        static let badgeHeight: CGFloat = 20
        static let barTop: CGFloat = 26
        static let labelLine: CGFloat = 15
        static let laneHeight: CGFloat = barTop + bar + 5 + labelLine * 2 + 1
        static let laneSpacing: CGFloat = 14
        /// Horizontal run of the S-curve between the origin and a lane.
        static let sweep: CGFloat = 58
    }

    private struct Lane {
        let option: BusAlternativeOption
        let badges: [BusAlternativeBadgeView]
        let places: [UILabel]
        let times: [UILabel]
        let destination: UILabel
        let arrival: UILabel
        let accessibility: UIAccessibilityElement
    }

    private var lanes: [Lane] = []
    private let shapes = CALayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.addSublayer(shapes)
        isAccessibilityElement = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: CGSize {
        let count = CGFloat(lanes.count)
        return CGSize(
            width: UIView.noIntrinsicMetric,
            height: count == 0 ? 0 : count * Metric.laneHeight + (count - 1) * Metric.laneSpacing
        )
    }

    func configure(options: [BusAlternativeOption], now: Date) {
        subviews.forEach { $0.removeFromSuperview() }
        lanes = options.map { option in
            let badges = option.legs.map { leg -> BusAlternativeBadgeView in
                let badge = BusAlternativeBadgeView()
                badge.configure(text: leg.mode.title, fill: leg.mode.fill, ink: leg.mode.ink)
                return badge
            }
            let places = option.legs.map { Self.label($0.from.title, bold: true, color: SettingsStyle.Color.text) }
            let times = option.legs.map {
                Self.label(
                    BusAlternativeRouteCardView.clock(now, plus: $0.depart), bold: false,
                    color: $0.isRealtime ? SettingsStyle.Color.accent : SettingsStyle.Color.secondaryText
                )
            }
            let destination = Self.label(option.destination.title, bold: true, color: SettingsStyle.Color.text)
            let arrivalText = BusAlternativeRouteCardView.clock(now, plus: option.arrive)
            let arrival = Self.label(arrivalText, bold: true, color: SettingsStyle.Color.text)
            (badges as [UIView] + places + times + [destination, arrival]).forEach(addSubview)
            let element = UIAccessibilityElement(accessibilityContainer: self)
            let via = option.legs.map(\.mode.title).joined(separator: ", ")
            let departText = option.depart <= 1
                ? String(localized: "bus.alternative.depart_now")
                : String(format: String(localized: "bus.alternative.depart_in"), option.depart)
            element.accessibilityLabel = [
                option.destination.title,
                String(format: String(localized: "bus.alternative.a11y.option"), via, arrivalText),
                departText
            ].joined(separator: ", ")
            return Lane(
                option: option, badges: badges, places: places, times: times, destination: destination,
                arrival: arrival, accessibility: element
            )
        }
        accessibilityElements = lanes.map(\.accessibility)
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    private static func label(_ text: String, bold: Bool, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = bold ? BusAlternativeSignFont.make(12, bold: true) : BusAlternativeSignFont.make(12, monospacedDigits: true)
        label.textColor = color
        label.numberOfLines = 1
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.isAccessibilityElement = false
        return label
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        setNeedsLayout()
    }

    private func laneTop(_ index: Int) -> CGFloat {
        CGFloat(index) * (Metric.laneHeight + Metric.laneSpacing)
    }

    private func barMid(_ index: Int) -> CGFloat {
        laneTop(index) + Metric.barTop + Metric.bar / 2
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        shapes.sublayers?.forEach { $0.removeFromSuperlayer() }
        shapes.frame = bounds
        guard !lanes.isEmpty else { return }
        let laneStart = Metric.originWidth + Metric.sweep
        let textWidth = lanes
            .flatMap { [$0.destination, $0.arrival] }
            .map { ceil($0.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: Metric.labelLine)).width) }
            .max() ?? 0
        let laneEnd = bounds.width - min(textWidth, Metric.destinationWidth) - 1 - Metric.destinationGap
        drawFork(laneStart: laneStart)
        let span = laneEnd - laneStart
        for (index, lane) in lanes.enumerated() {
            let top = laneTop(index)
            let mid = barMid(index)
            let labelTop = top + Metric.barTop + Metric.bar + 5
            let legWidth = span / CGFloat(lane.option.legs.count)
            for (legIndex, leg) in lane.option.legs.enumerated() {
                let x0 = laneStart + CGFloat(legIndex) * legWidth
                let x1 = x0 + legWidth
                drawLeg(
                    from: legIndex == 0 ? x0 : x0 + Metric.gap, to: x1, mid: mid, notched: legIndex > 0,
                    color: leg.mode.fill, dashed: leg.mode == .walk
                )
                let textX = legIndex == 0 ? x0 : x0 + Metric.tip
                let textWidth = max(0, x1 - textX - 4)
                let badge = lane.badges[legIndex]
                let badgeWidth = min(badge.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width, textWidth)
                badge.frame = CGRect(x: textX, y: top, width: badgeWidth, height: Metric.badgeHeight)
                lane.places[legIndex].frame = CGRect(x: textX, y: labelTop, width: textWidth, height: Metric.labelLine)
                lane.times[legIndex].frame = CGRect(
                    x: textX, y: labelTop + Metric.labelLine + 1, width: textWidth, height: Metric.labelLine
                )
            }
            // Destination stacked above the arrival time, the pair centred on the line past the last arrow tip.
            let destX = laneEnd + Metric.destinationGap
            let destWidth = bounds.width - destX
            let blockTop = mid - (Metric.labelLine * 2 + 1) / 2
            lane.destination.frame = CGRect(x: destX, y: blockTop, width: destWidth, height: Metric.labelLine)
            lane.arrival.frame = CGRect(
                x: destX, y: blockTop + Metric.labelLine + 1, width: destWidth, height: Metric.labelLine
            )
            lane.accessibility.accessibilityFrameInContainerSpace = CGRect(
                x: 0, y: top, width: bounds.width, height: Metric.laneHeight
            )
        }
    }

    /// Lane `index`'s slot on the origin bar: slots are stacked top to bottom in lane order, so the sweeps never cross.
    private func slotY(_ index: Int, center: CGFloat) -> CGFloat {
        center + (CGFloat(index) - CGFloat(lanes.count - 1) / 2) * (Metric.bar + Metric.gap)
    }

    /// S-curve with horizontal ends, so it meets the origin and the lane bar without a kink.
    private static func sweep(from start: CGPoint, to end: CGPoint) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: start)
        let half = (end.x - start.x) / 2
        path.addCurve(
            to: end, controlPoint1: CGPoint(x: start.x + half, y: start.y), controlPoint2: CGPoint(x: end.x - half, y: end.y)
        )
        return path
    }

    /// The origin bar, and every lane's first-leg colour sweeping out of its own slot into the lane. All sweeps share
    /// the same x control points, so lanes ordered at both ends stay ordered in between and never overlap.
    private func drawFork(laneStart: CGFloat) {
        let center = (barMid(0) + barMid(lanes.count - 1)) / 2
        for index in lanes.indices {
            guard let mode = lanes[index].option.legs.first?.mode else { continue }
            let path = Self.sweep(
                from: CGPoint(x: Metric.originWidth - 1, y: slotY(index, center: center)),
                to: CGPoint(x: laneStart + 1, y: barMid(index))
            )
            let shape = CAShapeLayer()
            shape.path = path.cgPath
            shape.strokeColor = mode.fill.resolvedColor(with: traitCollection).cgColor
            shape.fillColor = nil
            shape.lineWidth = Metric.bar
            shape.lineCap = .butt
            if mode == .walk {
                shape.lineDashPattern = [5, 3]
            }
            shapes.addSublayer(shape)
        }
        let count = CGFloat(lanes.count)
        let height = count * Metric.bar + (count - 1) * Metric.gap + 4
        let origin = CAShapeLayer()
        origin.path = UIBezierPath(
            roundedRect: CGRect(x: 0, y: center - height / 2, width: Metric.originWidth, height: height),
            cornerRadius: Metric.originWidth / 2
        ).cgPath
        origin.fillColor = SettingsStyle.Color.text.resolvedColor(with: traitCollection).cgColor
        shapes.addSublayer(origin)
    }

    /// One leg: a bar exactly `Metric.bar` tall whose right end comes to a point (no barbs above or below), its left
    /// end notched to take the previous leg's point. Walking legs are dashed.
    private func drawLeg(from x0: CGFloat, to x1: CGFloat, mid: CGFloat, notched: Bool, color: UIColor, dashed: Bool) {
        let half = Metric.bar / 2
        let tip = Metric.tip
        let path = UIBezierPath()
        if dashed {
            var x = x0
            while x < x1 - tip - 2 {
                path.append(UIBezierPath(rect: CGRect(x: x, y: mid - half, width: min(5, x1 - tip - 2 - x), height: Metric.bar)))
                x += 8
            }
            path.move(to: CGPoint(x: x1 - tip - 1, y: mid - half))
            path.addLine(to: CGPoint(x: x1, y: mid))
            path.addLine(to: CGPoint(x: x1 - tip - 1, y: mid + half))
            path.close()
        } else {
            path.move(to: CGPoint(x: x0, y: mid - half))
            path.addLine(to: CGPoint(x: x1 - tip, y: mid - half))
            path.addLine(to: CGPoint(x: x1, y: mid))
            path.addLine(to: CGPoint(x: x1 - tip, y: mid + half))
            path.addLine(to: CGPoint(x: x0, y: mid + half))
            if notched {
                path.addLine(to: CGPoint(x: x0 + tip, y: mid))
            }
            path.close()
        }
        let shape = CAShapeLayer()
        shape.path = path.cgPath
        shape.fillColor = color.resolvedColor(with: traitCollection).cgColor
        shapes.addSublayer(shape)
    }
}

/// Small pill whose text colour can differ from white (Suin-Bundang yellow).
private final class BusAlternativeBadgeView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 10
        layer.cornerCurve = .continuous
        label.font = BusAlternativeSignFont.make(11, bold: true, monospacedDigits: true)
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        label.textAlignment = .center
        addSubview(label)
        label.snp.makeConstraints { $0.leading.trailing.equalToSuperview().inset(7); $0.centerY.equalToSuperview() }
        isAccessibilityElement = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(text: String, fill: UIColor, ink: UIColor) {
        label.text = text
        label.textColor = ink
        backgroundColor = fill
    }
}

/// The sign's geometry is fixed, so its text keeps its base size instead of following Dynamic Type; VoiceOver reads
/// every lane in full.
enum BusAlternativeSignFont {
    static func make(_ size: CGFloat, bold: Bool = false, monospacedDigits: Bool = false) -> UIFont {
        let font = UIFont.godo(size: size, weight: bold ? .bold : .regular)
        guard monospacedDigits else { return font }
        let settings = [[
            UIFontDescriptor.FeatureKey.featureIdentifier: kNumberSpacingType,
            UIFontDescriptor.FeatureKey.typeIdentifier: kMonospacedNumbersSelector
        ]]
        return UIFont(descriptor: font.fontDescriptor.addingAttributes([.featureSettings: settings]), size: size)
    }
}
