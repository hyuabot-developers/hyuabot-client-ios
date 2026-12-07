//
//  SubwayTransferRouteView.swift
//  hyuabot
//
import SnapKit
import UIKit

final class SubwayTransferRouteView: UIView {
    private let stack = UIStackView()
    private let separator = UIView()
    private var transferNode: UIView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        stack.axis = .vertical
        stack.spacing = 0
        addSubview(stack)
        stack.snp.makeConstraints { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16))
        }
        separator.backgroundColor = SettingsStyle.Color.separator
        addSubview(separator)
        separator.snp.makeConstraints { make in
            make.top.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.trailing.equalToSuperview()
            make.height.equalTo(1)
        }
    }

    func configure(_ model: SubwayTransferRouteModel, showsSeparator: Bool) {
        accessibilityLabel = model.accessibilityLabel
        separator.isHidden = !showsSeparator
        transferNode = nil
        for view in stack.arrangedSubviews {
            stack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        stack.addArrangedSubview(legRow(model.first, isFirst: true, hasSecond: model.second != nil))
        if let second = model.second {
            stack.addArrangedSubview(transferRow(
                station: model.transferStation ?? "",
                wait: model.waitText,
                first: model.first,
                second: second
            ))
            stack.addArrangedSubview(legRow(second, isFirst: false, hasSecond: true))
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        transferNode?.layer.borderColor = SettingsStyle.Color.secondaryText.resolvedColor(with: traitCollection).cgColor
    }

    private func legRow(_ leg: SubwayTransferLegModel, isFirst: Bool, hasSecond: Bool) -> UIView {
        let row = UIView()
        let rail = railView(line: leg.line, isFirst: isFirst, hasSecond: hasSecond)
        let destination = UILabel()
        // Android LegText: bodyLarge bold destination; the line shows only as the rail colour (name is a11y-only).
        destination.font = SettingsStyle.font(16, bold: true)
        destination.textColor = SettingsStyle.Color.text
        destination.setKoreanTranslatedText(leg.destination)
        destination.attributedText = SettingsStyle.attributedText(
            destination.text ?? leg.destination,
            font: SettingsStyle.font(16, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 20,
            lineBreakMode: .byTruncatingTail
        )
        destination.numberOfLines = 2
        destination.lineBreakMode = .byTruncatingTail
        destination.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let labels = destination
        let trailing = UILabel()
        trailing.text = leg.trailingText
        trailing.font = leg.isStrong ? SettingsStyle.monospacedDigitFont(17, bold: true) : SettingsStyle.monospacedDigitFont(13)
        trailing.textColor = leg.isStrong && leg.isSoon ? SettingsStyle.Android
            .accentText : (leg.isStrong ? SettingsStyle.Color.text : SettingsStyle.Color.secondaryText)
        trailing.setContentHuggingPriority(.required, for: .horizontal)
        trailing.setContentCompressionResistancePriority(.required, for: .horizontal)
        row.addSubview(rail)
        row.addSubview(labels)
        row.addSubview(trailing)
        rail.snp.makeConstraints { make in
            make.leading.equalToSuperview()
            make.width.equalTo(12)
            make.top.bottom.equalToSuperview()
        }
        labels.snp.makeConstraints { make in
            make.leading.equalTo(rail.snp.trailing).offset(12)
            make.centerY.equalToSuperview()
            make.top.bottom.equalToSuperview().inset(8)
        }
        trailing.snp.makeConstraints { make in
            make.leading.greaterThanOrEqualTo(labels.snp.trailing).offset(12)
            make.trailing.equalToSuperview()
            make.centerY.equalToSuperview()
        }
        row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(36) }
        return row
    }

    private func transferRow(station: String, wait: String?, first: SubwayTransferLegModel, second: SubwayTransferLegModel) -> UIView {
        let row = UIView()
        let rail = transferRailView(first: first.line, second: second.line)
        // Android shows only the right-aligned wait; the transfer station is in the accessibility label.
        let waitLabel = UILabel()
        waitLabel.attributedText = wait.map {
            SettingsStyle.attributedText(
                $0, font: SettingsStyle.monospacedDigitFont(13), color: SettingsStyle.Color.secondaryText, lineHeight: 18
            )
        }
        let content = waitLabel
        row.addSubview(rail)
        row.addSubview(content)
        rail.snp.makeConstraints { make in
            make.leading.equalToSuperview()
            make.width.equalTo(12)
            make.top.bottom.equalToSuperview()
        }
        content.snp.makeConstraints { make in
            make.leading.greaterThanOrEqualTo(rail.snp.trailing).offset(12)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview()
            make.bottom.lessThanOrEqualToSuperview()
            make.trailing.equalToSuperview()
        }
        row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(36) }
        return row
    }

    private func transferRailView(first: SubwayRouteLine, second: SubwayRouteLine) -> UIView {
        let rail = UIView()
        let top = UIView()
        top.backgroundColor = SubwaySectionCardView.railColor(first)
        let node = UIView()
        node.backgroundColor = SettingsStyle.Color.card
        node.layer.cornerRadius = 6
        node.layer.borderWidth = 2
        node.layer.borderColor = SettingsStyle.Color.secondaryText.resolvedColor(with: traitCollection).cgColor
        transferNode = node
        let bottom = UIView()
        bottom.backgroundColor = SubwaySectionCardView.railColor(second)
        [top, node, bottom].forEach(rail.addSubview)
        top.snp.makeConstraints { make in
            make.top.centerX.equalToSuperview()
            make.width.equalTo(2)
            make.bottom.equalTo(node.snp.top)
        }
        node.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(12) }
        bottom.snp.makeConstraints { make in
            make.bottom.centerX.equalToSuperview()
            make.width.equalTo(2)
            make.top.equalTo(node.snp.bottom)
        }
        return rail
    }

    private func railView(line: SubwayRouteLine, isFirst: Bool, hasSecond: Bool) -> UIView {
        let rail = UIView()
        let top = UIView()
        top.backgroundColor = isFirst ? .clear : SubwaySectionCardView.railColor(line)
        let dot = UIView()
        dot.backgroundColor = SubwaySectionCardView.railColor(line)
        dot.layer.cornerRadius = 5
        let bottom = UIView()
        bottom.backgroundColor = isFirst && hasSecond ? SubwaySectionCardView.railColor(line) : .clear
        [top, dot, bottom].forEach(rail.addSubview)
        top.snp.makeConstraints { make in
            make.top.centerX.equalToSuperview()
            make.width.equalTo(2)
            make.bottom.equalTo(dot.snp.top)
        }
        dot.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(10) }
        bottom.snp.makeConstraints { make in
            make.bottom.centerX.equalToSuperview()
            make.width.equalTo(2)
            make.top.equalTo(dot.snp.bottom)
        }
        return rail
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
