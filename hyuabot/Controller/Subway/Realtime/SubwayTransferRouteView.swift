//
//  SubwayTransferRouteView.swift
//  hyuabot
//
import SnapKit
import UIKit

/// One fast-transfer route (Android SubwayTransferRouteRow): the first train, then (when transferring)
/// a wait line and the second train, joined by a rail of dots, line colours and a transfer ring.
final class SubwayTransferRouteView: UIView {
    private let stack = UIStackView()
    private let separator = UIView()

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
            make.height.equalTo(1 / UIScreen.main.scale)
        }
    }

    func configure(_ model: SubwayTransferRouteModel) {
        accessibilityLabel = model.accessibilityLabel
        for view in stack.arrangedSubviews {
            stack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        let second = model.second
        stack.addArrangedSubview(routeLine(
            rail: SubwayRailView(top: nil, bottom: second == nil ? nil : model.first.line.color, node: .dot(model.first.line.color)),
            content: legContent(model.first, trailing: firstTrailingLabel(model.first))
        ))
        if let second {
            stack.addArrangedSubview(routeLine(
                rail: SubwayRailView(top: model.first.line.color, bottom: second.line.color, node: .transfer),
                content: waitContent(model.waitText)
            ))
            stack.addArrangedSubview(routeLine(
                rail: SubwayRailView(top: second.line.color, bottom: nil, node: .dot(second.line.color)),
                content: legContent(second, trailing: smallLabel(second.trailingText))
            ))
        }
    }

    private func routeLine(rail: UIView, content: UIView) -> UIView {
        let row = UIView()
        row.addSubview(rail)
        row.addSubview(content)
        rail.snp.makeConstraints { make in
            make.leading.top.bottom.equalToSuperview()
            make.width.equalTo(12)
        }
        content.snp.makeConstraints { make in
            make.leading.equalTo(rail.snp.trailing).offset(12)
            make.trailing.equalToSuperview()
            make.top.bottom.equalToSuperview().inset(4)
        }
        row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(36) }
        return row
    }

    private func legContent(_ leg: SubwayTransferLegModel, trailing: UILabel) -> UIView {
        let destination = UILabel()
        destination.numberOfLines = 2
        destination.setKoreanTranslatedText(leg.destination)
        destination.attributedText = SettingsStyle.attributedText(
            destination.text ?? leg.destination,
            font: SettingsStyle.font(16, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 20,
            lineBreakMode: .byTruncatingTail
        )
        destination.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        trailing.setContentHuggingPriority(.required, for: .horizontal)
        trailing.setContentCompressionResistancePriority(.required, for: .horizontal)
        let content = UIStackView(arrangedSubviews: [destination, trailing])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 12
        return content
    }

    /// The first train's value: "5분 후" at 17pt bold (accent when departing now), or its position at 13pt.
    private func firstTrailingLabel(_ leg: SubwayTransferLegModel) -> UILabel {
        guard leg.isStrong else { return smallLabel(leg.trailingText) }
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            leg.trailingText,
            font: SettingsStyle.monospacedDigitFont(17, bold: true),
            color: leg.isSoon ? SettingsStyle.Color.accentText : SettingsStyle.Color.text,
            lineHeight: 22,
            alignment: .right
        )
        return label
    }

    private func smallLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.attributedText = SettingsStyle.attributedText(
            text,
            font: SettingsStyle.monospacedDigitFont(13),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: 18,
            alignment: .right
        )
        return label
    }

    private func waitContent(_ wait: String?) -> UIView {
        let content = UIView()
        let label = smallLabel(wait ?? "")
        content.addSubview(label)
        label.snp.makeConstraints { make in
            make.trailing.centerY.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview()
            make.top.greaterThanOrEqualToSuperview()
            make.bottom.lessThanOrEqualToSuperview()
        }
        return content
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// The 12pt rail column of a route line: top and bottom halves of a 2pt line, and a dot or a transfer ring at the centre.
final class SubwayRailView: UIView {
    enum Node: Equatable {
        case dot(UIColor)
        case transfer
    }

    private let top: UIColor?
    private let bottom: UIColor?
    private let node: Node

    init(top: UIColor?, bottom: UIColor?, node: Node) {
        self.top = top
        self.bottom = bottom
        self.node = node
        super.init(frame: .zero)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.setNeedsDisplay()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        context.setLineWidth(2)
        if let top {
            context.setStrokeColor(top.resolvedColor(with: traitCollection).cgColor)
            context.strokeLineSegments(between: [CGPoint(x: center.x, y: 0), center])
        }
        if let bottom {
            context.setStrokeColor(bottom.resolvedColor(with: traitCollection).cgColor)
            context.strokeLineSegments(between: [center, CGPoint(x: center.x, y: bounds.height)])
        }
        switch node {
        case let .dot(color):
            context.setFillColor(color.resolvedColor(with: traitCollection).cgColor)
            context.fillEllipse(in: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10))
        case .transfer:
            SubwayTransferIconView.drawTransferNode(in: context, center: center, traits: traitCollection)
        }
    }
}

/// The 34x12 fast-transfer header icon (Android SubwayTransferIcon): a dot and line in the first line's colour,
/// the transfer ring, then a line and dot in the second line's colour.
final class SubwayTransferIconView: UIView {
    static let size = CGSize(width: 34, height: 12)
    private var from: UIColor = .clear
    private var to: UIColor = .clear

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isAccessibilityElement = false
        accessibilityIdentifier = "subway.transfer.icon"
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.setNeedsDisplay()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(from: SubwayRouteLine, to: SubwayRouteLine) {
        self.from = from.color
        self.to = to.color
        setNeedsDisplay()
    }

    override var intrinsicContentSize: CGSize { Self.size }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let centerY = bounds.midY
        let fromColor = from.resolvedColor(with: traitCollection).cgColor
        let toColor = to.resolvedColor(with: traitCollection).cgColor
        context.setLineWidth(2)
        context.setStrokeColor(fromColor)
        context.strokeLineSegments(between: [CGPoint(x: 4, y: centerY), CGPoint(x: 14, y: centerY)])
        context.setStrokeColor(toColor)
        context.strokeLineSegments(between: [CGPoint(x: 20, y: centerY), CGPoint(x: 30, y: centerY)])
        context.setFillColor(fromColor)
        context.fillEllipse(in: CGRect(x: 0.5, y: centerY - 3.5, width: 7, height: 7))
        context.setFillColor(toColor)
        context.fillEllipse(in: CGRect(x: 26.5, y: centerY - 3.5, width: 7, height: 7))
        Self.drawTransferNode(in: context, center: CGPoint(x: 17, y: centerY), traits: traitCollection)
    }

    /// The transfer ring: a card-coloured r6 disc with a 2pt secondary-text ring of radius 5.
    static func drawTransferNode(in context: CGContext, center: CGPoint, traits: UITraitCollection) {
        context.setFillColor(SettingsStyle.Color.card.resolvedColor(with: traits).cgColor)
        context.fillEllipse(in: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
        context.setStrokeColor(SettingsStyle.Color.secondaryText.resolvedColor(with: traits).cgColor)
        context.setLineWidth(2)
        context.strokeEllipse(in: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10))
    }
}
