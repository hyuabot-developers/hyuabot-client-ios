//
//  CommuterBusStateViews.swift
//  hyuabot
//
//  Android CommuterScreen.kt HeroSkeleton / TimelineSkeleton / CommuterError.
//

import SnapKit
import UIKit

/// First load: the hero placeholder (126 tall) and seven pulsing timeline rows.
final class CommuterSkeletonView: UIView {
    private var pulsing: [(view: UIView, row: Int)] = []

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.skeleton"
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "commuter.c.loading_a11y")
        let metrics = CommuterTimelineMetrics.self
        let hero = bar(radius: 20)
        addSubview(hero)
        hero.snp.makeConstraints {
            $0.top.equalToSuperview().offset(16)
            $0.leading.trailing.equalToSuperview().inset(metrics.screenPadding)
            $0.height.equalTo(126)
        }
        pulsing.append((hero, 0))
        let widths: [CGFloat] = [0.62, 0.48, 0.70, 0.55, 0.66, 0.44, 0.58]
        let subWidths: [CGFloat] = [0.34, 0.40, 0.28, 0.38, 0.30, 0.36, 0.26]
        var previous: UIView = hero
        for index in widths.indices {
            let row = UIView()
            addSubview(row)
            row.snp.makeConstraints {
                $0.top.equalTo(previous.snp.bottom).offset(index == 0 ? 16 : 0)
                $0.leading.trailing.equalToSuperview()
                $0.height.equalTo(metrics.stopRowMin)
                if index == widths.count - 1 { $0.bottom.equalToSuperview() }
            }
            addBars(to: row, index: index, width: widths[index], subWidth: subWidths[index])
            previous = row
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func addBars(to row: UIView, index: Int, width: CGFloat, subWidth: CGFloat) {
        let metrics = CommuterTimelineMetrics.self
        let time = bar(radius: 6)
        let dot = bar(radius: 5)
        let name = bar(radius: 6)
        let sub = bar(radius: 6)
        [time, dot, name, sub].forEach(row.addSubview)
        time.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(metrics.screenPadding)
            $0.width.equalTo(metrics.timeColumn)
            $0.height.equalTo(14)
            $0.centerY.equalToSuperview()
        }
        dot.snp.makeConstraints {
            $0.centerX.equalTo(row.snp.leading).offset(metrics.railLeading + metrics.railColumn / 2)
            $0.centerY.equalToSuperview()
            $0.size.equalTo(10)
        }
        let body = UILayoutGuide()
        row.addLayoutGuide(body)
        body.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.equalToSuperview().offset(metrics.bodyLeading)
            $0.trailing.equalToSuperview().inset(metrics.screenPadding)
        }
        name.snp.makeConstraints {
            $0.leading.equalTo(body)
            $0.width.equalTo(body).multipliedBy(width)
            $0.height.equalTo(14)
            $0.bottom.equalTo(row.snp.centerY).offset(-1)
        }
        sub.snp.makeConstraints {
            $0.leading.equalTo(name)
            $0.width.equalTo(name).multipliedBy(subWidth / width)
            $0.height.equalTo(10)
            $0.top.equalTo(name.snp.bottom).offset(6)
        }
        pulsing += [(time, index), (dot, index), (name, index), (sub, index)]
    }

    private func bar(radius: CGFloat) -> UIView {
        let view = UIView()
        view.backgroundColor = SettingsStyle.Android.outlineVariant
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        return view
    }

    /// 0.8 s pulse between 1 and 0.55, each row starting 80 ms after the one above.
    func startPulse() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let now = CACurrentMediaTime()
        for (view, row) in pulsing {
            let animation = CABasicAnimation(keyPath: "opacity")
            animation.fromValue = 1
            animation.toValue = 0.55
            animation.duration = 0.8
            animation.autoreverses = true
            animation.repeatCount = .infinity
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            animation.beginTime = now + Double(row) * 0.08
            view.layer.add(animation, forKey: "commuterSkeletonPulse")
        }
    }

    func stopPulse() {
        pulsing.forEach { $0.view.layer.removeAnimation(forKey: "commuterSkeletonPulse") }
    }
}

/// MessageBlock in place of the whole body: the error mascot, a 17 bold title, a 15 body and an outlined retry button.
final class CommuterErrorView: UIView {
    var onRetry: (() -> Void)?

    init() {
        super.init(frame: .zero)
        accessibilityIdentifier = "commuter.error"
        let mascot = MascotImageView(.error)
        let title = UILabel()
        title.numberOfLines = 0
        title.accessibilityTraits = .header
        title.attributedText = SettingsStyle.attributedText(
            String(localized: "commuter.c.error"), font: SettingsStyle.font(17, bold: true),
            color: SettingsStyle.Color.text, lineHeight: 22, alignment: .center
        )
        let body = UILabel()
        body.numberOfLines = 0
        body.attributedText = SettingsStyle.attributedText(
            String(localized: "commuter.c.error_message"), font: SettingsStyle.font(15),
            color: SettingsStyle.Color.secondaryText, lineHeight: 20, alignment: .center
        )
        let retry = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "commuter.c.retry"),
            attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 24, bottom: 10, trailing: 24)
        config.background.cornerRadius = 20
        config.background.strokeWidth = 1
        config.background.strokeColor = SettingsStyle.Android.outline
        config.cornerStyle = .fixed
        retry.configuration = config
        retry.accessibilityIdentifier = "commuter.retry"
        retry.addAction(UIAction { [weak self] _ in self?.onRetry?() }, for: .touchUpInside)
        retry.snp.makeConstraints { $0.height.equalTo(40) }
        let stack = UIStackView(arrangedSubviews: [mascot, title, body, retry])
        stack.axis = .vertical
        stack.alignment = .center
        stack.setCustomSpacing(16, after: mascot)
        stack.setCustomSpacing(4, after: title)
        stack.setCustomSpacing(20, after: body)
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(72)
            $0.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(32)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
