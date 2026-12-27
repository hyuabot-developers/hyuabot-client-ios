//
//  ShuttleRealtimeListHeaderView.swift
//  hyuabot
//

import SnapKit
import UIKit

@MainActor
final class ShuttleRealtimeListHeaderView: UIView {
    let noticeBar = BusNoticeBarView()
    let favoritesButton = ShuttleFavoritesTabButton()
    let segmentView = SubwaySegmentView(buttonIdentifierPrefix: "viewpager.tab", columns: 3)
    let stopInfoButton: UIButton = HeaderHitAreaButton(type: .custom)
    var onSelectStop: ((Int) -> Void)?
    var onSelectFavorites: (() -> Void)?
    private var isManualLocation = false
    private(set) var isFavoritesMode = false
    var onStopInfoTap: (() -> Void)?
    var onReturnToNearestTap: (() -> Void)?

    private let locationLabel = UILabel()
    private let locationIcon = UIImageView()
    private let locationButton = UIButton(type: .custom)
    private let presencePill = UIView()
    private let presenceDot = UIView()
    private let presenceLabel = UILabel()
    // Overflow stacks: the 34pt stop-info pill has a 44pt hit area that reaches past the row.
    private let locationRow = HYUOverflowHitStackView()
    /// Full row width for the label when the row stacks vertically (otherwise `.leading` gives it no width).
    private var locationFullWidth: Constraint?
    private let locationTrailingStack = HYUOverflowHitStackView()
    /// Android ShuttleHero: sits under the location row, above the first direction card.
    let heroView = ShuttleHeroView()
    private let heroSkeleton = ShuttleHeroSkeletonView()
    private(set) var heroState: ShuttleHeroState = .hidden
    private let stack = UIStackView()

    init(stopTitles: [String]) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.background

        configureLocationRow()

        favoritesButton.addTarget(self, action: #selector(favoritesTapped), for: .touchUpInside)
        [noticeBar, segmentView, locationRow, heroSkeleton, heroView].forEach(stack.addArrangedSubview)
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 12
        stack.setCustomSpacing(12, after: noticeBar)
        stack.setCustomSpacing(6, after: segmentView)
        // Android: the hero is 4 below the location row (its skeleton 16).
        stack.setCustomSpacing(4, after: locationRow)
        setHero(.hidden, showsDepartureTime: false)
        stack.isLayoutMarginsRelativeArrangement = true
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }

        noticeBar.accessibilityIdentifier = "shuttle.notice.bar"
        segmentView.configure(
            items: stopTitles.map { SubwaySegmentView.Item(title: $0, dotColors: [], count: nil) },
            selected: 0
        )
        segmentView.setTopRow(favoritesButton, isHidden: true)
        segmentView.onSelect = { [weak self] index in self?.onSelectStop?(index) }
        stopInfoButton.addTarget(self, action: #selector(stopInfoTapped), for: .touchUpInside)
    }

    /// "가장 가까운 정류장", the viewer pill and the stop info button.
    private func configureLocationRow() {
        locationIcon.image = UIImage(
            systemName: "location.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)
        )
        locationIcon.tintColor = SettingsStyle.Color.commuterFaint
        locationIcon.contentMode = .scaleAspectFit
        locationIcon.setContentHuggingPriority(.required, for: .horizontal)
        locationIcon.setContentCompressionResistancePriority(.required, for: .horizontal)
        locationLabel.font = SettingsStyle.font(12)
        locationLabel.textColor = SettingsStyle.Color.commuterFaint
        locationLabel.numberOfLines = 1
        locationLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        locationLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        locationLabel.adjustsFontForContentSizeCategory = true
        let locationStack = UIStackView(arrangedSubviews: [locationIcon, locationLabel])
        locationStack.axis = .horizontal
        locationStack.alignment = .center
        locationStack.spacing = 4
        locationStack.isUserInteractionEnabled = false
        locationButton.addTarget(self, action: #selector(returnToNearestTapped), for: .touchUpInside)
        locationButton.accessibilityIdentifier = "shuttle.location.source"
        locationStack.layoutMargins = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 0)
        locationStack.isLayoutMarginsRelativeArrangement = true

        configurePresencePill()
        configureStopInfoButton()
        let locationContainer = UIView()
        locationContainer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        locationContainer.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        locationContainer.addSubview(locationStack)
        locationContainer.addSubview(locationButton)
        locationStack.snp.makeConstraints { $0.edges.equalToSuperview() }
        locationButton.snp.makeConstraints { $0.edges.equalToSuperview() }
        [presencePill, stopInfoButton].forEach(locationTrailingStack.addArrangedSubview)
        locationTrailingStack.axis = .horizontal
        locationTrailingStack.alignment = .center
        locationTrailingStack.spacing = 8
        [locationContainer, locationTrailingStack].forEach(locationRow.addArrangedSubview)
        locationRow.spacing = 8
        locationRow.snp.makeConstraints { $0.height.greaterThanOrEqualTo(36) }
        locationContainer.snp.makeConstraints { locationFullWidth = $0.width.equalTo(locationRow).constraint }
        applyLocationRowLayout()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.applyLocationRowLayout()
        }
    }

    /// At accessibility text sizes the pill and the stop info button move under the location label,
    /// which may then wrap instead of collapsing to a fragment.
    private func applyLocationRowLayout() {
        let isAccessibilitySize = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        locationRow.axis = isAccessibilitySize ? .vertical : .horizontal
        locationRow.alignment = isAccessibilitySize ? .leading : .center
        locationLabel.numberOfLines = isAccessibilitySize ? 0 : 1
        if isAccessibilitySize { locationFullWidth?.activate() } else { locationFullWidth?.deactivate() }
    }

    /// Hides the trailing group with both its controls so the row drops their spacing too.
    private func updateLocationTrailingVisibility() {
        locationTrailingStack.isHidden = presencePill.isHidden && stopInfoButton.isHidden
    }

    @objc
    private func favoritesTapped() {
        guard !isFavoritesMode else { return }
        onSelectFavorites?()
    }

    @objc
    private func returnToNearestTapped() {
        onReturnToNearestTap?()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSelectedStop(_ index: Int) {
        segmentView.setSelected(index)
    }

    /// The favourites row only shows while there is at least one favourite.
    func setFavoritesAvailable(_ available: Bool) {
        segmentView.setTopRow(favoritesButton, isHidden: !available)
    }

    /// Favourites are not a stop: no stop chip is selected, the stop info button hides and the location row
    /// becomes a way back to the nearest stop.
    func setFavoritesMode(_ isOn: Bool) {
        isFavoritesMode = isOn
        favoritesButton.isSelected = isOn
        if isOn {
            segmentView.clearSelection()
        }
        stopInfoButton.isHidden = isOn
        updateLocationTrailingVisibility()
        setLocationSource(isManual: isManualLocation)
    }

    func setLocationSource(isManual: Bool) {
        isManualLocation = isManual
        guard !isFavoritesMode else {
            locationLabel.text = String(localized: "shuttle.realtime.location.nearest")
            locationLabel.textColor = SettingsStyle.Color.commuterFaint
            locationIcon.tintColor = SettingsStyle.Color.commuterFaint
            locationButton.isEnabled = true
            locationButton.accessibilityLabel = String(localized: "shuttle.favorites.location.a11y")
            locationButton.accessibilityTraits = .button
            locationButton.isAccessibilityElement = true
            return
        }
        locationLabel.text = String(localized: isManual ? "shuttle.realtime.location.manual" : "shuttle.realtime.location.nearest")
        // The automatic nearest-stop state is tinted blue; a manual choice keeps the quiet gray.
        let tint = isManual ? SettingsStyle.Color.commuterFaint : SettingsStyle.Color.link
        locationLabel.textColor = tint
        locationIcon.tintColor = tint
        locationButton.isEnabled = isManual
        locationButton.accessibilityLabel = isManual ? locationLabel.text : nil
        locationButton.accessibilityTraits = isManual ? .button : []
        locationButton.isAccessibilityElement = isManual
    }

    func setPresence(text: String?, accessibilityLabel: String?, dotColor: UIColor?) {
        guard let text else {
            presencePill.isHidden = true
            updateLocationTrailingVisibility()
            return
        }
        presencePill.isHidden = false
        updateLocationTrailingVisibility()
        presenceLabel.text = text
        presencePill.accessibilityLabel = accessibilityLabel
        presenceDot.backgroundColor = dotColor
    }

    func setHero(_ state: ShuttleHeroState, showsDepartureTime: Bool) {
        heroState = state
        switch state {
        case .hidden:
            heroView.isHidden = true
            heroSkeleton.isHidden = true
        case .loading:
            heroView.isHidden = true
            heroSkeleton.isHidden = false
        case let .cells(cells):
            heroSkeleton.isHidden = true
            heroView.isHidden = cells.isEmpty
            heroView.configure(cells: cells, showsDepartureTime: showsDepartureTime)
        }
        // Android leaves 16 between the hero and the first direction card; without a hero the cards follow the location row.
        setBottomMargin(heroView.isHidden && heroSkeleton.isHidden ? 4 : 16)
    }

    /// Assigns every edge: the getter already includes the safe area, so changing one edge in place would write
    /// the system strip's inset (unfolded or cover iPhone Duo) back into the margins on every refresh.
    private func setBottomMargin(_ bottom: CGFloat) {
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 8, leading: HYUMetrics.Layout.screenGutter, bottom: bottom, trailing: HYUMetrics.Layout.screenGutter
        )
    }

    func setNoticeHidden(_ hidden: Bool) {
        noticeBar.isHidden = hidden
    }

    private func configurePresencePill() {
        presencePill.setContentHuggingPriority(.required, for: .horizontal)
        presencePill.setContentCompressionResistancePriority(.required, for: .horizontal)
        presencePill.backgroundColor = SettingsStyle.Color.card
        presencePill.layer.cornerRadius = 12
        presencePill.isAccessibilityElement = true
        presencePill.accessibilityTraits = .staticText
        let content = UIStackView(arrangedSubviews: [presenceDot, presenceLabel])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 6
        content.isUserInteractionEnabled = false
        presencePill.addSubview(content)
        content.setContentCompressionResistancePriority(.required, for: .horizontal)
        content.setContentHuggingPriority(.required, for: .horizontal)
        content.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 10)) }
        presenceLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        presenceLabel.setContentHuggingPriority(.required, for: .horizontal)
        presenceDot.setContentHuggingPriority(.required, for: .horizontal)
        presenceDot.layer.cornerRadius = 4
        presenceDot.snp.makeConstraints { $0.size.equalTo(8) }
        presenceLabel.font = SettingsStyle.monospacedDigitFont(12)
        presenceLabel.textColor = SettingsStyle.Color.secondaryText
        presenceLabel.adjustsFontForContentSizeCategory = true
        presencePill.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(24)
            make.height.equalTo(24).priority(.low)
        }
        presencePill.isHidden = true
    }

    private func configureStopInfoButton() {
        // Not .required: the button's own (empty) intrinsic width must not win over the title inside it.
        stopInfoButton.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        stopInfoButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        stopInfoButton.backgroundColor = .clear
        stopInfoButton.snp.makeConstraints { make in
            make.height.greaterThanOrEqualTo(32)
            make.height.equalTo(32).priority(.low)
        }
        let capsule = UIView()
        capsule.backgroundColor = SettingsStyle.Color.card
        capsule.layer.cornerRadius = 12
        capsule.isUserInteractionEnabled = false
        stopInfoButton.addSubview(capsule)
        capsule.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.leading.trailing.equalToSuperview()
            make.top.greaterThanOrEqualToSuperview()
            make.height.greaterThanOrEqualTo(24)
            make.height.equalTo(24).priority(.low)
        }
        stopInfoButton.accessibilityIdentifier = "shuttle.stop_info"
        stopInfoButton.accessibilityLabel = String(localized: "shuttle.realtime.stop_info")
        let title = UILabel()
        title.text = String(localized: "shuttle.realtime.stop_info")
        title.font = SettingsStyle.font(12, bold: true)
        title.textColor = SettingsStyle.Color.link
        let chevron = UIImageView(image: UIImage(
            systemName: "chevron.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
        ))
        chevron.tintColor = SettingsStyle.Color.link
        let content = UIStackView(arrangedSubviews: [title, chevron])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 4
        content.isUserInteractionEnabled = false
        capsule.addSubview(content)
        content.setContentCompressionResistancePriority(.required, for: .horizontal)
        content.setContentHuggingPriority(.required, for: .horizontal)
        title.setContentCompressionResistancePriority(.required, for: .horizontal)
        content.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.leading.trailing.equalToSuperview().inset(10)
            make.top.greaterThanOrEqualToSuperview().inset(2)
        }
        chevron.snp.makeConstraints { $0.size.equalTo(12) }
    }

    @objc
    private func stopInfoTapped() {
        onStopInfoTap?()
    }
}

private final class HeaderHitAreaButton: UIButton {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let minimumHitSize: CGFloat = 44
        let verticalInset = max(0, (minimumHitSize - bounds.height) / 2)
        let horizontalInset = max(0, (minimumHitSize - bounds.width) / 2)
        return bounds.insetBy(dx: -horizontalInset, dy: -verticalInset).contains(point)
    }
}

/// Full-width "Favorites" row above the stop chips, styled as a one-button segment.
final class ShuttleFavoritesTabButton: UIControl {
    /// Shared with the direction card star so both read as the same glyph.
    static let starSize: CGFloat = 16
    static let starSpacing: CGFloat = 6
    static let starConfiguration = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)

    private let pill = UIView()
    private let icon = UIImageView()
    private let titleLabel = UILabel()

    override var isSelected: Bool {
        didSet { applyStyle() }
    }

    override var isHighlighted: Bool {
        didSet { pill.alpha = isHighlighted && !isSelected ? 0.6 : 1 }
    }

    init() {
        super.init(frame: .zero)
        // A full-width row inside the stop segment box, styled like its stop buttons.
        pill.isUserInteractionEnabled = false
        pill.layer.cornerRadius = SettingsStyle.Metric.segmentRadius - SettingsStyle.Metric.segmentInset + 1
        addSubview(pill)
        pill.snp.makeConstraints { $0.edges.equalToSuperview() }
        icon.contentMode = .scaleAspectFit
        titleLabel.text = String(localized: "shuttle.favorites")
        titleLabel.adjustsFontForContentSizeCategory = true
        let content = UIStackView(arrangedSubviews: [icon, titleLabel])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = Self.starSpacing
        content.isUserInteractionEnabled = false
        pill.addSubview(content)
        content.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview().offset(4)
        }
        icon.snp.makeConstraints { $0.size.equalTo(Self.starSize) }
        accessibilityIdentifier = "shuttle.favorites.tab"
        isAccessibilityElement = true
        accessibilityLabel = titleLabel.text
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.applyStyle()
        }
        applyStyle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func applyStyle() {
        let color = isSelected ? SettingsStyle.Color.text : SettingsStyle.Color.secondaryText
        pill.backgroundColor = isSelected ? SettingsStyle.Color.segmentSelected : .clear
        titleLabel.font = SettingsStyle.font(15, bold: isSelected)
        titleLabel.textColor = color
        icon.image = UIImage(
            systemName: isSelected ? "star.fill" : "star",
            withConfiguration: Self.starConfiguration
        )
        icon.tintColor = isSelected ? SettingsStyle.Color.link : color
        accessibilityTraits = isSelected ? [.button, .selected] : .button
        pill.layer.shadowColor = SettingsStyle.Color.segmentShadow.resolvedColor(with: traitCollection).cgColor
        pill.layer.shadowOffset = CGSize(width: 0, height: 1)
        pill.layer.shadowRadius = 1.5
        pill.layer.shadowOpacity = isSelected && traitCollection.userInterfaceStyle != .dark ? 0.12 : 0
    }
}
