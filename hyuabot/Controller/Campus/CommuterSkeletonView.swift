//
//  CommuterSkeletonView.swift
//  hyuabot
//
//  Loading placeholders for the commuter hero and stop list.
//

import UIKit

/// Loading skeleton (Android `HeroSkeleton` / `TimelineSkeleton`): a 126pt hero block, or seven 60pt rows.
final class CommuterSkeletonView: UIView {
    enum Part { case hero, rows }
    private var shapes: [UIView] = []

    init(_ part: Part) {
        super.init(frame: .zero)
        switch part {
        case .hero:
            let hero = bar(radius: 20)
            hero.translatesAutoresizingMaskIntoConstraints = false
            addSubview(hero)
            NSLayoutConstraint.activate([
                hero.topAnchor.constraint(equalTo: topAnchor, constant: 16),
                hero.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CommuterBoard.screenPadding),
                hero.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CommuterBoard.screenPadding),
                hero.bottomAnchor.constraint(equalTo: bottomAnchor),
                hero.heightAnchor.constraint(equalToConstant: 126)
            ])
            shapes = [hero]
            accessibilityElementsHidden = true
            accessibilityIdentifier = "commuter.skeleton.hero"
        case .rows:
            let stack = UIStackView()
            stack.axis = .vertical
            stack.translatesAutoresizingMaskIntoConstraints = false
            addSubview(stack)
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: topAnchor),
                stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CommuterBoard.screenPadding),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CommuterBoard.screenPadding),
                stack.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
            let widths: [CGFloat] = [0.62, 0.48, 0.70, 0.55, 0.66, 0.44, 0.58]
            let subWidths: [CGFloat] = [0.34, 0.40, 0.28, 0.38, 0.30, 0.36, 0.26]
            for (width, subWidth) in zip(widths, subWidths) {
                let row = makeRow(width: width, subWidth: subWidth)
                stack.addArrangedSubview(row)
                shapes.append(row)
            }
            isAccessibilityElement = true
            accessibilityLabel = String(localized: "commuter.loading.accessibility")
            accessibilityIdentifier = "commuter.skeleton"
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func makeRow(width: CGFloat, subWidth: CGFloat) -> UIView {
        let row = UIView()
        let time = bar(radius: 6)
        let dot = bar(radius: 5)
        let title = bar(radius: 6)
        let detail = bar(radius: 5)
        [time, dot, title, detail].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview($0)
        }
        let textStart = CommuterBoard.timeColumn + CommuterBoard.rowGap * 2 + CommuterBoard.railColumn
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: CommuterBoard.stopRowMin),
            time.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            time.widthAnchor.constraint(equalToConstant: CommuterBoard.timeColumn),
            time.heightAnchor.constraint(equalToConstant: 14),
            time.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            dot.centerXAnchor.constraint(
                equalTo: row.leadingAnchor, constant: CommuterBoard.timeColumn + CommuterBoard.rowGap + CommuterBoard.railColumn / 2
            ),
            dot.widthAnchor.constraint(equalToConstant: 10),
            dot.heightAnchor.constraint(equalToConstant: 10),
            dot.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            title.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: textStart),
            title.heightAnchor.constraint(equalToConstant: 14),
            title.bottomAnchor.constraint(equalTo: row.centerYAnchor, constant: -3),
            detail.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            detail.heightAnchor.constraint(equalToConstant: 10),
            detail.topAnchor.constraint(equalTo: row.centerYAnchor, constant: 3),
            title.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: width, constant: -textStart * width),
            detail.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: subWidth, constant: -textStart * subWidth)
        ])
        return row
    }

    private func bar(radius: CGFloat) -> UIView {
        let view = UIView()
        view.backgroundColor = SettingsStyle.Color.separator
        view.layer.cornerRadius = radius
        return view
    }

    /// 0.8s pulse, each row starting 80ms after the previous one. Reduce Motion keeps the blocks still.
    func startPulse() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        for (index, shape) in shapes.enumerated() where shape.layer.animation(forKey: "commuterSkeletonPulse") == nil {
            let animation = CABasicAnimation(keyPath: "opacity")
            animation.fromValue = 1
            animation.toValue = 0.45
            animation.duration = 0.8
            animation.autoreverses = true
            animation.repeatCount = .infinity
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            animation.beginTime = CACurrentMediaTime() + Double(index) * 0.08
            shape.layer.add(animation, forKey: "commuterSkeletonPulse")
        }
    }

    func stopPulse() {
        shapes.forEach { $0.layer.removeAnimation(forKey: "commuterSkeletonPulse") }
    }
}
