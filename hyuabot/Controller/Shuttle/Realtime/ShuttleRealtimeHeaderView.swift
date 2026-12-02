//
//  ShuttleRealtimeHeaderView.swift
//  hyuabot
//

import UIKit

class ShuttleRealtimeHeaderView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "ShuttleRealtimeHeaderView"
    static let headerHeight: CGFloat = 48

    var onToggle: ((Bool) -> Void)?
    private(set) var isExpanded: Bool = false
    private var routeAdapter: ShuttleRouteAdapter?

    private let titleLabel = UILabel().then {
        $0.textColor = SettingsStyle.Color.text
        $0.textAlignment = .left
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
        $0.accessibilityTraits = .header
    }

    let routeToggleButton = UIButton(type: .system)
    /// The star right after the title; hidden when the card cannot be a favorite (order mode).
    let favoriteButton: UIButton = FavoriteStarButton(type: .system)
    private var onToggleFavorite: (() -> Void)?
    var helpImageView: UIView {
        routeToggleButton
    }

    private let titleRow = UIView()
    private let routeTopSeparator = UIView()
    private let routeBottomSeparator = UIView()
    private let routeAdapterContainer = UIView()
    private let cardContainer = UIView()
    private let foldableView = UIStackView()

    var routeAdapterHeight: CGFloat {
        guard let routeAdapter else { return 0 }
        let width = max((superview?.bounds.width ?? UIScreen.main.bounds.width) - 32 - 32, 0)
        let fitted = routeAdapter.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        return fitted + 12 + 14 + 1
    }

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        backgroundView = UIView()
        backgroundView?.backgroundColor = .clear
        contentView.backgroundColor = .clear

        cardContainer.backgroundColor = SettingsStyle.Color.card
        cardContainer.layer.cornerRadius = 16
        cardContainer.layer.cornerCurve = .continuous
        cardContainer.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        cardContainer.clipsToBounds = true
        contentView.addSubview(cardContainer)
        cardContainer.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(16)
            make.top.bottom.equalToSuperview()
        }

        foldableView.axis = .vertical
        foldableView.spacing = 0
        cardContainer.addSubview(foldableView)
        foldableView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        let font = SettingsStyle.font(15, bold: true)
        titleLabel.attributedText = SettingsStyle.attributedText("", font: font, color: SettingsStyle.Color.text, lineHeight: 20)
        foldableView.addArrangedSubview(titleRow)
        titleRow.snp.makeConstraints { make in
            make.height.equalTo(Self.headerHeight)
        }
        // The star follows the title; a long title truncates first so the star always stays visible.
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        configureFavoriteButton()
        let titleStack = UIStackView(arrangedSubviews: [titleLabel, favoriteButton])
        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 2
        titleRow.addSubview(titleStack)

        configureRouteToggleButton()
        routeToggleButton.accessibilityIdentifier = "shuttle.section.route_toggle"
        routeToggleButton.addTarget(self, action: #selector(toggleRouteAdapter), for: .touchUpInside)
        titleRow.addSubview(routeToggleButton)

        titleStack.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.trailing.lessThanOrEqualTo(routeToggleButton.snp.leading).offset(-8)
            make.centerY.equalToSuperview()
        }
        routeToggleButton.snp.makeConstraints { make in
            make.trailing.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.height.greaterThanOrEqualTo(44)
            make.leading.greaterThanOrEqualTo(titleStack.snp.trailing).offset(8)
        }

        routeTopSeparator.backgroundColor = SettingsStyle.Color.separator
        routeBottomSeparator.backgroundColor = SettingsStyle.Color.separator
        routeAdapterContainer.backgroundColor = SettingsStyle.Color.inset
        routeAdapterContainer.addSubview(routeTopSeparator)
        routeAdapterContainer.addSubview(routeBottomSeparator)
        foldableView.addArrangedSubview(routeAdapterContainer)
        routeAdapterContainer.isHidden = true
    }

    private func configureRouteToggleButton() {
        var configuration = UIButton.Configuration.plain()
        configuration.title = String(localized: "shuttle.realtime.route_map")
        configuration.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        )
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 4
        configuration.contentInsets = .zero
        var title = AttributedString(String(localized: "shuttle.realtime.route_map"))
        title.font = SettingsStyle.font(13, bold: true)
        title.foregroundColor = SettingsStyle.Color.link
        configuration.attributedTitle = title
        routeToggleButton.configuration = configuration
    }

    private func configureFavoriteButton() {
        favoriteButton.accessibilityIdentifier = "shuttle.section.favorite"
        favoriteButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        favoriteButton.setContentHuggingPriority(.required, for: .horizontal)
        favoriteButton.addTarget(self, action: #selector(favoriteTapped), for: .touchUpInside)
        favoriteButton.snp.makeConstraints { make in
            make.width.equalTo(24)
            make.height.equalTo(44)
        }
        favoriteButton.isHidden = true
    }

    /// - Parameters:
    ///   - favorite: the star state and the bare direction name it reads out; nil hides the star.
    ///   - titleAccessibilityLabel: what VoiceOver reads for the title instead of its text.
    func setupUI(
        title: String,
        stop: ShuttleStopEnum,
        section: Int,
        isExpanded: Bool = false,
        favorite: (isOn: Bool, spokenName: String)? = nil,
        titleAccessibilityLabel: String? = nil,
        onToggleFavorite: (() -> Void)? = nil
    ) {
        self.isExpanded = isExpanded
        routeAdapter?.removeFromSuperview()
        routeAdapter = nil

        let routeAdapter = ShuttleRealtimeHeaderRoutes.adapter(stop: stop, section: section)
        self.routeAdapter = routeAdapter
        routeAdapter.isHidden = false
        routeAdapterContainer.addSubview(routeAdapter)
        routeAdapter.snp.makeConstraints { make in
            make.top.equalTo(routeTopSeparator.snp.bottom).offset(12)
            make.leading.trailing.equalToSuperview().inset(16)
            make.bottom.equalTo(routeBottomSeparator.snp.top).offset(-14)
        }
        routeTopSeparator.snp.remakeConstraints { make in
            make.top.leading.trailing.equalToSuperview()
            make.height.equalTo(1 / UIScreen.main.scale)
        }
        routeBottomSeparator.snp.remakeConstraints { make in
            make.leading.trailing.bottom.equalToSuperview()
            make.height.equalTo(1 / UIScreen.main.scale)
        }
        routeAdapterContainer.isHidden = !isExpanded
        updateToggleImage()
        titleLabel.attributedText = SettingsStyle.attributedText(
            title,
            font: SettingsStyle.font(15, bold: true),
            color: SettingsStyle.Color.text,
            lineHeight: 20,
            lineBreakMode: .byTruncatingTail
        )
        titleLabel.accessibilityLabel = titleAccessibilityLabel
        self.onToggleFavorite = favorite == nil ? nil : onToggleFavorite
        if let favorite {
            setFavorite(isOn: favorite.isOn, spokenName: favorite.spokenName)
        } else {
            favoriteButton.isHidden = true
        }
    }

    /// Updates the star without rebuilding the header.
    func setFavorite(isOn: Bool, spokenName: String) {
        favoriteButton.isHidden = false
        favoriteButton.setImage(
            UIImage(
                systemName: isOn ? "star.fill" : "star",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)
            ),
            for: .normal
        )
        favoriteButton.tintColor = isOn ? SettingsStyle.Color.link : SettingsStyle.Color.secondaryText
        favoriteButton.accessibilityLabel = String(
            format: String(localized: isOn ? "shuttle.realtime.favorite.remove.a11y.%@" : "shuttle.realtime.favorite.add.a11y.%@"),
            spokenName
        )
        favoriteButton.accessibilityTraits = isOn ? [.button, .selected] : .button
    }

    @objc
    private func favoriteTapped() {
        onToggleFavorite?()
    }

    func collapse() {
        guard isExpanded, let routeAdapter else { return }
        isExpanded = false
        routeAdapterContainer.isHidden = true
        routeAdapter.isHidden = true
        updateToggleImage()
        onToggle?(false)
    }

    @objc
    private func toggleRouteAdapter() {
        AnalyticsManager.logSelect(.shuttleRouteToggle)
        guard let routeAdapter else { return }
        isExpanded.toggle()
        routeAdapterContainer.isHidden = !isExpanded
        routeAdapter.isHidden = false
        updateToggleImage()
        onToggle?(isExpanded)
        if let tableView = superview as? UITableView {
            UIView.performWithoutAnimation {
                tableView.beginUpdates()
                tableView.endUpdates()
            }
        }
    }

    private func updateToggleImage() {
        routeToggleButton.configuration?.image = UIImage(
            systemName: isExpanded ? "chevron.up" : "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        )
    }
}

/// A narrow star that still takes taps across a 44×44 area.
private final class FavoriteStarButton: UIButton {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let horizontalInset = max(0, (44 - bounds.width) / 2)
        let verticalInset = max(0, (44 - bounds.height) / 2)
        return bounds.insetBy(dx: -horizontalInset, dy: -verticalInset).contains(point)
    }
}
