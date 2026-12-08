//
//  SubwaySectionCardView.swift
//  hyuabot
//
//  Android SubwayCard + SubwayDirectionHeader / SubwayTransferHeader + SubwayTimetableFooter:
//  a 48-high header with no divider under it, rows that each start with an inset divider,
//  and a "전체 시간표" footer link with a clock icon. iOS keeps its white card on the grey page.
//
import SnapKit
import UIKit

final class SubwaySectionCardView: UIView {
    static let headerHeight: CGFloat = 48
    static let footerHeight: CGFloat = 44
    static let emptyLineHeight: CGFloat = 60

    var onTimetableTap: ((SubwayTimetableTarget) -> Void)?
    private let badgeView = SubwayLineBadgeView(size: .regular)
    private let transferIcon = SubwayTransferIconView()
    private let titleLabel = UILabel()
    private let header = UIView()
    private let bodyStack = UIStackView()
    private let footer = UIView()
    private let footerButton = UIButton(type: .system)
    private var timetableTarget: SubwayTimetableTarget?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        titleLabel.numberOfLines = 2
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        bodyStack.axis = .vertical
        bodyStack.spacing = 0
        let stack = UIStackView(arrangedSubviews: [header, bodyStack, footer])
        stack.axis = .vertical
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
        header.snp.makeConstraints { $0.height.greaterThanOrEqualTo(Self.headerHeight) }
        let leading = UIStackView(arrangedSubviews: [badgeView, transferIcon])
        leading.axis = .horizontal
        leading.alignment = .center
        header.addSubview(leading)
        header.addSubview(titleLabel)
        leading.snp.makeConstraints { $0.leading.equalToSuperview().inset(16); $0.centerY.equalToSuperview() }
        titleLabel.snp.makeConstraints { make in
            make.leading.equalTo(leading.snp.trailing).offset(10)
            make.trailing.lessThanOrEqualToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(8)
            make.bottom.lessThanOrEqualToSuperview().inset(8)
        }
        setupFooter()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The content on screen. Polls render the same trains several times a tick; those keep the rows as they are.
    private var configured: SubwaySectionContent?

    /// Makes the next `configure` rebuild even with the same content (after a text size change).
    func invalidate() {
        configured = nil
    }

    func configure(_ content: SubwaySectionContent) {
        guard content != configured else { return }
        configured = content
        switch content.badge {
        case let .line(route):
            badgeView.isHidden = false
            transferIcon.isHidden = true
            badgeView.configure(.line(route))
        case let .transfer(from, to):
            badgeView.isHidden = true
            transferIcon.isHidden = false
            transferIcon.colors = (Self.railColor(from), Self.railColor(to))
        }
        titleLabel.attributedText = SettingsStyle.attributedText(
            content.title, font: SettingsStyle.font(17, bold: true), color: SettingsStyle.Color.text,
            lineHeight: 22, lineBreakMode: .byTruncatingTail
        )
        timetableTarget = content.timetable
        footer.isHidden = content.timetable == nil
        footerButton.accessibilityLabel = content.timetable?.accessibilityLabel
        for view in bodyStack.arrangedSubviews {
            bodyStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        if content.isEmpty {
            bodyStack.addArrangedSubview(Self.emptyLine(content.emptyMessage))
            return
        }
        switch content.rows {
        case let .arrivals(rows):
            for model in rows {
                let row = SubwayArrivalRowView()
                row.configure(model, showsSeparator: true)
                bodyStack.addArrangedSubview(row)
            }
            // A lone train that is not the last one: say no later train is known yet.
            if rows.count == 1, rows.first?.isLast == false {
                bodyStack.addArrangedSubview(Self.emptyLine(String(localized: "subway.c.empty_no_more")))
            }
        case let .transfers(rows):
            for model in rows {
                let row = SubwayTransferRouteView()
                row.configure(model, showsSeparator: true)
                bodyStack.addArrangedSubview(row)
            }
        }
    }

    static func railColor(_ line: SubwayRouteLine) -> UIColor {
        line == .line4 ? SettingsStyle.Android.line4 : SettingsStyle.Android.suin
    }

    /// Android SubwayEmptyRow: an inset divider, then one centred bodySmall line at least 60 high.
    static func emptyLine(_ text: String) -> UIView {
        let container = UIView()
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Color.separator
        let label = UILabel()
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.attributedText = SettingsStyle.attributedText(
            text, font: SettingsStyle.font(13), color: SettingsStyle.Color.secondaryText, lineHeight: 18, alignment: .center
        )
        container.addSubview(divider)
        container.addSubview(label)
        divider.snp.makeConstraints { make in
            make.top.trailing.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            make.height.equalTo(1)
        }
        label.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview().inset(10)
            make.bottom.lessThanOrEqualToSuperview().inset(10)
        }
        container.snp.makeConstraints { $0.height.greaterThanOrEqualTo(emptyLineHeight) }
        return container
    }

    private func setupFooter() {
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Color.separator
        footer.addSubview(divider)
        footer.addSubview(footerButton)
        divider.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.height.equalTo(1) }
        footerButton.snp.makeConstraints { make in
            make.top.equalTo(divider.snp.bottom)
            make.leading.trailing.bottom.equalToSuperview()
            make.height.greaterThanOrEqualTo(Self.footerHeight)
        }
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "subway.c.full_timetable"),
            attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        config.baseForegroundColor = SettingsStyle.Color.link
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        footerButton.configuration = config
        footerButton.accessibilityIdentifier = "subway.card.timetable"
        footerButton.addTarget(self, action: #selector(timetableTapped), for: .touchUpInside)
    }

    @objc
    private func timetableTapped() {
        guard let timetableTarget else { return }
        onTimetableTap?(timetableTarget)
    }
}
