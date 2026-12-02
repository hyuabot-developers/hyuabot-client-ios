//
//  BusRealtimeContentView.swift
//  hyuabot
//
import SnapKit
import Then
import UIKit

final class BusRealtimeContentView: UIView, UIScrollViewDelegate {
    var onSelectTab: ((BusRealtimeType) -> Void)?
    var onRefresh: (() -> Void)?
    var onSettingsTap: (() -> Void)?
    var onStopInfoTap: ((BusRealtimeSectionSpec) -> Void)?
    var onTimetableTap: ((BusRealtimeSectionSpec) -> Void)?
    var onLogTap: ((BusRealtimeSectionSpec) -> Void)?

    let segmentView = SubwaySegmentView(buttonIdentifierPrefix: "viewpager.tab")
    let noticeBar = BusNoticeBarView()
    /// The two soonest buses of the tab (Android BusHero).
    let heroView = TransitHeroView(identifier: "bus.hero")
    let settingsButton = HYUHeaderButton(
        style: .capsule,
        symbolName: "slider.horizontal.3",
        title: String(localized: "bus.quick_settings.title")
    )

    let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let cardsStack = UIStackView()
    private let footnoteContainer = UIView()
    private let footnoteLabel = UILabel()
    private let refreshControl = UIRefreshControl()

    var firstCard: BusSectionCardView? { cardsStack.arrangedSubviews.first as? BusSectionCardView }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.background
        setupScrollView()
        setupSettingsButton()
        setupContent()
        setupFade()
        segmentView.onSelect = { [weak self] index in
            let tab: BusRealtimeType = [.city, .seoul, .suwon][index]
            self?.onSelectTab?(tab)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func render(
        tab: BusRealtimeType,
        specs: [BusRealtimeSectionSpec],
        contents: [BusSectionContent],
        hero: TransitHeroView.State = .hidden
    ) {
        let selected: Int
        switch tab {
        case .city: selected = 0
        case .seoul: selected = 1
        case .suwon: selected = 2
        }
        segmentView.configure(items: segmentItems, selected: selected)
        heroView.configure(hero)
        cardsStack.arrangedSubviews.forEach { view in
            cardsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        for (spec, content) in zip(specs, contents) {
            let card = BusSectionCardView()
            card.configure(content)
            card.onStopInfoTap = { [weak self] in self?.onStopInfoTap?(spec) }
            card.onTimetableTap = { [weak self] in self?.onTimetableTap?(spec) }
            card.onLogTap = { [weak self] in self?.onLogTap?(spec) }
            cardsStack.addArrangedSubview(card)
        }
    }

    func endRefreshing() {
        refreshControl.endRefreshing()
    }

    private var segmentItems: [SubwaySegmentView.Item] {
        ["bus.tab.city", "bus.tab.seoul", "bus.tab.suwon"].map {
            .init(title: String(localized: $0), dotColors: [], count: nil)
        }
    }

    private func setupSettingsButton() {
        settingsButton.accessibilityLabel = String(localized: "bus.quick_settings.title")
        settingsButton.accessibilityIdentifier = "bus.settings"
        settingsButton.addTarget(self, action: #selector(settingsTapped), for: .touchUpInside)
    }

    private func setupScrollView() {
        scrollView.alwaysBounceVertical = true
        scrollView.delegate = self
        scrollView.showsVerticalScrollIndicator = false
        scrollView.accessibilityIdentifier = "bus.scroll"
        scrollView.contentInsetAdjustmentBehavior = .automatic
        refreshControl.addTarget(self, action: #selector(refresh), for: .valueChanged)
        scrollView.refreshControl = refreshControl
        addSubview(scrollView)
        scrollView.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            // Horizontal safe-area is 0 on phones; in the Duo wide layout it carries the rail / detail pane.
            $0.leading.trailing.equalTo(safeAreaLayoutGuide)
        }
        contentStack.axis = .vertical
        scrollView.addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.top.equalTo(scrollView.contentLayoutGuide).offset(8)
            $0.bottom.equalTo(scrollView.contentLayoutGuide).offset(-HYUMetrics.Layout.screenBottom)
            $0.leading.trailing.equalTo(scrollView.frameLayoutGuide).inset(16)
        }
    }

    private func setupContent() {
        contentStack.addArrangedSubview(segmentView)
        contentStack.setCustomSpacing(HYUMetrics.Layout.controlToContent, after: segmentView)
        contentStack.addArrangedSubview(noticeBar)
        contentStack.setCustomSpacing(HYUMetrics.Layout.cardGap, after: noticeBar)
        contentStack.addArrangedSubview(heroView)
        contentStack.setCustomSpacing(HYUMetrics.Layout.cardGap, after: heroView)
        cardsStack.axis = .vertical
        cardsStack.spacing = HYUMetrics.Layout.cardGap
        contentStack.addArrangedSubview(cardsStack)
        contentStack.setCustomSpacing(HYUMetrics.Layout.contentToFootnote, after: cardsStack)
        footnoteLabel.attributedText = SettingsStyle.attributedText(
            String(localized: "bus.realtime.footnote"), font: SettingsStyle.font(12),
            color: SettingsStyle.Color.commuterFaint, lineHeight: 16,
            lineBreakMode: .byTruncatingTail
        )
        footnoteLabel.accessibilityIdentifier = "bus.realtime.footnote"
        footnoteLabel.numberOfLines = 1
        footnoteLabel.adjustsFontForContentSizeCategory = true
        footnoteContainer.addSubview(footnoteLabel)
        footnoteLabel.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)) }
        contentStack.addArrangedSubview(footnoteContainer)
        segmentView.configure(items: segmentItems, selected: 0)
    }

    private func setupFade() {
        let fade = CafeteriaBottomFadeView()
        fade.isUserInteractionEnabled = false
        addSubview(fade)
        fade.snp.makeConstraints { $0.leading.trailing.bottom.equalToSuperview(); $0.height.equalTo(120) }
    }

    @objc
    private func refresh() {
        onRefresh?()
    }

    @objc
    private func settingsTapped() {
        onSettingsTap?()
    }
}
