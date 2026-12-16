//
//  RefreshFAB.swift
//  hyuabot
//
//  Circular refresh button for auto-refreshing screens (same design as the Android app).
//  The ring depletes from full to empty until the next automatic refresh (in point-sized steps on its own layer,
//  so the screen content never re-renders for it and nothing is composited between steps) and the centre shows
//  the seconds left. While a fetch is in flight the seconds give way to an arrow that spins.
//  Colours: fill = tone.selected, seconds, arrow and remaining arc = tone.onSelected, spent arc = tone.onSelected at 25%.
//  VoiceOver reads "Refresh" only; the per-second ticks are not announced.
//  Layout: the seconds and the arrow are placed by frame inside the button, so its per-second ticks stay local to it.
//  The arrow is drawn around the button's centre (the SF Symbol glyph sits off-centre and wobbles when rotated).
//

import SnapKit
import UIKit

final class RefreshFAB: UIControl {
    static let size: CGFloat = 56
    /// Gap from the trailing edge and the bottom safe area.
    static let margin: CGFloat = 16
    /// Bottom content inset that lets the last rows scroll clear of the button.
    static let contentClearance: CGFloat = size + margin + 8

    private static let ringWidth: CGFloat = 3
    private static let ringInset: CGFloat = 5
    private static let spinKey = "refreshFAB.spin"
    private static let arrowBox: CGFloat = 22
    private static let arrowRadius: CGFloat = 7
    private static let arrowWidth: CGFloat = 2.2
    /// The ring's circumference in points: it depletes in this many steps over one countdown.
    private static let ringSteps: Double = 135
    private static let minRingStep: TimeInterval = 0.05
    /// Reduce motion: the ring moves in this many steps instead.
    private static let reducedMotionSteps = 4

    var tone: SettingsStyle.Android.SegmentTone {
        didSet { applyColors() }
    }

    var onTap: (() -> Void)?

    private let fillLayer = CAShapeLayer()
    private let trackLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    /// The arrow: a stroked arc and a filled head, both centred on the layer so rotation turns it in place.
    private let arrowLayer = CALayer()
    private let arrowArc = CAShapeLayer()
    private let arrowHead = CAShapeLayer()
    private let secondsLabel = UILabel()
    /// Fires on each whole-second boundary of the countdown to update `secondsLabel`. One-shot and weakly bound, and
    /// invalidated when the button leaves the window, so it needs no cleanup in deinit.
    private var secondsTimer: Timer?
    /// Steps the ring down, one-shot per step like `secondsTimer`.
    private var ringTimer: Timer?
    private var refreshState = AutoRefreshScheduler.State(isFetching: false, nextFireDate: nil, interval: 0)

    init(tone: SettingsStyle.Android.SegmentTone = SettingsStyle.Android.brandTone) {
        self.tone = tone
        super.init(frame: CGRect(x: 0, y: 0, width: Self.size, height: Self.size))
        setupLayers()
        setupAccessibility()
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.applyColors()
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reduceMotionChanged),
            name: UIAccessibility.reduceMotionStatusDidChangeNotification,
            object: nil
        )
        applyColors()
        applyState()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: Self.size, height: Self.size)
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.8 : 1 }
    }

    /// Shows a scheduler state. Touches only this button's layers.
    func apply(_ state: AutoRefreshScheduler.State) {
        guard state != refreshState else { return }
        refreshState = state
        applyState()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let bounds = bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for shape in [fillLayer, trackLayer, progressLayer] {
            shape.frame = bounds
        }
        fillLayer.path = UIBezierPath(ovalIn: bounds).cgPath
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = min(bounds.width, bounds.height) / 2 - Self.ringInset - Self.ringWidth / 2
        // Starts at 12 o'clock and runs clockwise.
        let ring = UIBezierPath(
            arcCenter: center, radius: max(radius, 0), startAngle: -.pi / 2, endAngle: 1.5 * .pi, clockwise: true
        ).cgPath
        trackLayer.path = ring
        progressLayer.path = ring
        layer.shadowPath = fillLayer.path
        let box = Self.arrowBox
        arrowLayer.bounds = CGRect(x: 0, y: 0, width: box, height: box)
        arrowLayer.position = center
        CATransaction.commit()
        // Frame layout only (see the file header): never touches the host's Auto Layout.
        let labelWidth: CGFloat = 32
        secondsLabel.frame = CGRect(x: center.x - labelWidth / 2, y: 0, width: labelWidth, height: bounds.height)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Core Animation drops animations while the view is off screen and the timers stop there; rebuild both.
        if window != nil {
            applyState()
        } else {
            secondsTimer?.invalidate()
            secondsTimer = nil
            ringTimer?.invalidate()
            ringTimer = nil
        }
    }

    // MARK: - Setup

    private func setupLayers() {
        layer.addSublayer(fillLayer)
        for ring in [trackLayer, progressLayer] {
            ring.fillColor = UIColor.clear.cgColor
            ring.lineWidth = Self.ringWidth
            ring.lineCap = .round
            layer.addSublayer(ring)
        }
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 3)
        setupArrow()
        secondsLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 17, weight: .bold)
        secondsLabel.textAlignment = .center
        secondsLabel.adjustsFontSizeToFitWidth = true
        secondsLabel.minimumScaleFactor = 0.6
        secondsLabel.isAccessibilityElement = false
        secondsLabel.isUserInteractionEnabled = false
        secondsLabel.translatesAutoresizingMaskIntoConstraints = true
        addSubview(secondsLabel)
        snp.makeConstraints { $0.size.equalTo(Self.size) }
    }

    /// Clockwise arrow in a `arrowBox` square: an arc from 3 o'clock round to 1 o'clock, with the head at its end.
    private func setupArrow() {
        let box = Self.arrowBox
        let center = CGPoint(x: box / 2, y: box / 2)
        let radius = Self.arrowRadius
        let end = -CGFloat.pi / 3
        arrowArc.path = UIBezierPath(
            arcCenter: center, radius: radius, startAngle: 0, endAngle: end + 2 * .pi - 0.12, clockwise: true
        ).cgPath
        arrowArc.fillColor = UIColor.clear.cgColor
        arrowArc.lineWidth = Self.arrowWidth
        arrowArc.lineCap = .round
        // Head: a triangle at the arc's end, pointing along the clockwise tangent.
        let tip = CGPoint(x: center.x + radius * cos(end), y: center.y + radius * sin(end))
        let tangent = CGPoint(x: -sin(end), y: cos(end))
        let normal = CGPoint(x: cos(end), y: sin(end))
        let head = UIBezierPath()
        let length: CGFloat = 3.4
        let half: CGFloat = 3
        head.move(to: CGPoint(x: tip.x + tangent.x * length, y: tip.y + tangent.y * length))
        head.addLine(to: CGPoint(x: tip.x + normal.x * half - tangent.x * 0.6, y: tip.y + normal.y * half - tangent.y * 0.6))
        head.addLine(to: CGPoint(x: tip.x - normal.x * half - tangent.x * 0.6, y: tip.y - normal.y * half - tangent.y * 0.6))
        head.close()
        arrowHead.path = head.cgPath
        arrowHead.lineJoin = .round
        arrowLayer.addSublayer(arrowArc)
        arrowLayer.addSublayer(arrowHead)
        layer.addSublayer(arrowLayer)
    }

    private func setupAccessibility() {
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = String(localized: "common.refresh")
        accessibilityHint = String(localized: "common.refresh.hint")
        accessibilityIdentifier = "refresh.fab"
        largeContentTitle = accessibilityLabel
        showsLargeContentViewer = true
        addInteraction(UILargeContentViewerInteraction())
    }

    // MARK: - Drawing

    private func applyColors() {
        let traits = traitCollection
        let fill = tone.selected.resolvedColor(with: traits)
        let onFill = tone.onSelected.resolvedColor(with: traits)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fillLayer.fillColor = fill.cgColor
        trackLayer.strokeColor = onFill.withAlphaComponent(0.25).cgColor
        progressLayer.strokeColor = onFill.cgColor
        layer.shadowColor = UIColor.black.cgColor
        CATransaction.commit()
        arrowArc.strokeColor = onFill.cgColor
        arrowHead.fillColor = onFill.cgColor
        arrowHead.strokeColor = onFill.cgColor
        arrowHead.lineWidth = 0.6
        secondsLabel.textColor = onFill
    }

    private func applyState() {
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        applySpin(reduceMotion: reduceMotion)
        applyCountdown(reduceMotion: reduceMotion)
        applySeconds()
    }

    /// Seconds left while counting down; the arrow while fetching or stopped.
    private func applySeconds() {
        secondsTimer?.invalidate()
        secondsTimer = nil
        guard !refreshState.isFetching, let nextFireDate = refreshState.nextFireDate, window != nil else {
            secondsLabel.isHidden = true
            setArrowHidden(false)
            return
        }
        setArrowHidden(true)
        secondsLabel.isHidden = false
        tickSeconds(until: nextFireDate)
    }

    private func setArrowHidden(_ hidden: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        arrowLayer.isHidden = hidden
        CATransaction.commit()
    }

    private func tickSeconds(until nextFireDate: Date) {
        let remaining = max(nextFireDate.timeIntervalSinceNow, 0)
        // Rounded up, so a 15 s countdown reads 15 … 1. Never 0: the fetch (and the arrow) takes over at the end.
        secondsLabel.text = String(max(Int(remaining.rounded(.up)), 1))
        guard remaining > 0 else { return }
        let fraction = remaining.truncatingRemainder(dividingBy: 1)
        let wait = fraction > 0.001 ? fraction : 1
        let timer = Timer(timeInterval: wait, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tickSeconds(until: nextFireDate) }
        }
        RunLoop.main.add(timer, forMode: .common)
        secondsTimer = timer
    }

    private func applySpin(reduceMotion: Bool) {
        let iconLayer = arrowLayer
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard refreshState.isFetching else {
            iconLayer.removeAnimation(forKey: Self.spinKey)
            iconLayer.opacity = 1
            return
        }
        if reduceMotion {
            // No continuous rotation: a dimmed, static arrow marks the fetch instead.
            iconLayer.removeAnimation(forKey: Self.spinKey)
            iconLayer.opacity = 0.5
            return
        }
        iconLayer.opacity = 1
        guard iconLayer.animation(forKey: Self.spinKey) == nil else { return }
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        spin.toValue = 2 * Double.pi
        spin.duration = 0.9
        spin.repeatCount = .infinity
        spin.isRemovedOnCompletion = false
        iconLayer.add(spin, forKey: Self.spinKey)
    }

    private func applyCountdown(reduceMotion: Bool) {
        ringTimer?.invalidate()
        ringTimer = nil
        // While fetching (or stopped) the ring is full: it refills when a fetch starts and depletes after it completes.
        guard let nextFireDate = refreshState.nextFireDate, refreshState.interval > 0 else {
            setRing(1)
            return
        }
        guard window != nil else { return }
        let interval = refreshState.interval
        let steps = reduceMotion ? Double(Self.reducedMotionSteps) : Self.ringSteps
        tickRing(until: nextFireDate, interval: interval, step: max(interval / steps, Self.minRingStep))
    }

    /// Moves the ring to where the clock says it is, then waits for the next step boundary. Stepping (about one point
    /// of arc at a time) instead of a continuous animation keeps the render server from compositing every frame of
    /// the countdown while the rest of the screen is still.
    private func tickRing(until nextFireDate: Date, interval: TimeInterval, step: TimeInterval) {
        let remaining = max(nextFireDate.timeIntervalSinceNow, 0)
        // Rounded up to a whole step, so the ring starts full and only empties as the fetch takes over.
        setRing(min((remaining / step).rounded(.up) * step / interval, 1))
        guard remaining > 0 else { return }
        let fraction = remaining.truncatingRemainder(dividingBy: step)
        let timer = Timer(timeInterval: fraction > 0.001 ? fraction : step, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tickRing(until: nextFireDate, interval: interval, step: step) }
        }
        timer.tolerance = step / 4
        RunLoop.main.add(timer, forMode: .common)
        ringTimer = timer
    }

    private func setRing(_ strokeEnd: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        progressLayer.strokeEnd = strokeEnd
        CATransaction.commit()
    }

    // MARK: - Actions

    @objc
    private func tapped() {
        onTap?()
    }

    @objc
    private func reduceMotionChanged() {
        applyState()
    }
}
