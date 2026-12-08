//
//  SubwayRealtimeContentView.swift
//  hyuabot
//
import SnapKit
import UIKit

/// What sits between the segment and the cards (Android SubwayUiState + hero slot).
enum SubwayRealtimeTopState: Equatable {
    case loading
    case hero(SubwayHeroContent)
    /// Both directions ended: the service-ended card takes the hero slot.
    case serviceEnded
    /// The transfer tab has no hero.
    case none
    /// The latest request failed and nothing is loaded for the current language: only the error block shows.
    case failed

    /// Android SubwayUiState: a failed request shows the error block (with a retry) only while there is no data for the
    /// current keys (first launch, or after a language change cleared it); otherwise the last arrivals stay on screen,
    /// rather than an empty list reading as "service ended".
    static func resolve(
        lastRequestFailed: Bool, hasData: Bool, isTransfer: Bool, hero: SubwayHeroContent?
    ) -> SubwayRealtimeTopState {
        if lastRequestFailed, !hasData { return .failed }
        guard !isTransfer, let hero else { return .none }
        return hero.isServiceEnded ? .serviceEnded : .hero(hero)
    }
}

final class SubwayRealtimeContentView: UIView, UIScrollViewDelegate {
    var onSelectTab: ((SubwayTabType) -> Void)?
    var onRefresh: (() -> Void)?
    var onTimetableTap: ((SubwayTimetableTarget) -> Void)?
    var onRetry: (() -> Void)?

    let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    let segmentView = HYUCapsuleSegmentView(buttonIdentifierPrefix: "viewpager.tab", tone: SubwayRealtimeContentView.tone(for: .line4))
    /// Refresh button with the countdown to the next poll; its tone follows the segment's.
    let refreshButton = RefreshFAB(tone: SubwayRealtimeContentView.tone(for: .line4))
    private let skeletonList = SubwayRealtimeSkeletonListView()
    private let cardsStack = UIStackView()
    private let heroSlot = UIStackView()
    private let heroView = SubwayHeroView()
    private let serviceEndedCard = SubwayServiceEndedCardView()
    private let heroSkeleton = UIView()
    let errorBlock = SubwayErrorBlockView(title: String(localized: "subway.c.error_title"))
    private let refreshControl = UIRefreshControl()
    /// Unfolded Duo layout: the second direction's card continues in the right-hand pane.
    let duoColumn = DuoSecondaryColumnView(spacing: HYUMetrics.Layout.cardGap)
    private let secondCard = SubwaySectionCardView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.background
        // Card text sets its line height when built; a text size change rebuilds the cards at once.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.rerenderForTextSize()
        }
        accessibilityIdentifier = "subway.root"
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// What the last `render` drew. One poll renders three times (both transfer relays and the response);
    /// identical calls leave the screen alone.
    private struct Rendered: Equatable {
        let tab: SubwayTabType
        let isLoading: Bool
        let sections: [SubwaySectionContent]
        let top: SubwayRealtimeTopState
        let splitSecond: Bool
    }

    private var rendered: Rendered?

    private func rerenderForTextSize() {
        guard let last = rendered else { return }
        rendered = nil
        cardsStack.arrangedSubviews.compactMap { $0 as? SubwaySectionCardView }.forEach { $0.invalidate() }
        secondCard.invalidate()
        render(tab: last.tab, isLoading: last.isLoading, sections: last.sections, top: last.top, splitSecond: last.splitSecond)
    }

    func render(
        tab: SubwayTabType, isLoading: Bool, sections: [SubwaySectionContent], top: SubwayRealtimeTopState = .none,
        splitSecond: Bool = false
    ) {
        let next = Rendered(tab: tab, isLoading: isLoading, sections: sections, top: top, splitSecond: splitSecond)
        guard next != rendered else { return }
        rendered = next
        let selected = tab == .line4 ? 0 : tab == .lineSuin ? 1 : 2
        let tone = Self.tone(for: tab)
        segmentView.tone = tone
        refreshButton.tone = tone
        segmentView.configure(items: segmentItems, selected: selected)
        // Android disables the segment while loading and draws it at 50%.
        segmentView.isUserInteractionEnabled = !isLoading
        segmentView.alpha = isLoading ? 0.5 : 1
        let failed = top == .failed && !isLoading
        errorBlock.isHidden = !failed
        renderTop(isLoading ? (tab == .transfer ? .none : .loading) : top)
        skeletonList.isHidden = !isLoading
        skeletonList.setAnimating(isLoading)
        cardsStack.isHidden = isLoading || failed
        secondCard.isHidden = isLoading || failed || !splitSecond || sections.count < 2
        if !secondCard.isHidden { secondCard.configure(sections[1]) }
        if !isLoading {
            for (index, card) in cardsStack.arrangedSubviews.enumerated() {
                guard let card = card as? SubwaySectionCardView else { continue }
                if splitSecond, index == 1 {
                    card.isHidden = true
                } else if sections.indices.contains(index) {
                    card.isHidden = false; card.configure(sections[index])
                } else {
                    card.isHidden = true
                }
            }
        }
    }

    /// The tone follows the tab (SubwayScreen.kt): Line 4 blue, Suin yellow-brown, transfer brand.
    static func tone(for tab: SubwayTabType) -> SettingsStyle.Android.SegmentTone {
        switch tab {
        case .line4: SettingsStyle.Android.line4Tone
        case .lineSuin: SettingsStyle.Android.suinTone
        case .transfer: SettingsStyle.Android.brandTone
        }
    }

    private func renderTop(_ top: SubwayRealtimeTopState) {
        heroView.isHidden = true
        serviceEndedCard.isHidden = true
        heroSkeleton.isHidden = true
        switch top {
        case .loading: heroSkeleton.isHidden = false
        case let .hero(content):
            heroView.configure(content)
            heroView.isHidden = false
        case .serviceEnded: serviceEndedCard.isHidden = false
        case .none, .failed: break
        }
        heroSlot.isHidden = heroView.isHidden && serviceEndedCard.isHidden && heroSkeleton.isHidden
    }

    /// Aligns the right-hand card with the first card on the left.
    func updateDuoTopInset() {
        guard !cardsStack.isHidden else { return }
        // Derived from the segment (always first) rather than cardsStack.frame, which is stale while the skeleton collapses.
        let firstCardY = (heroSlot.isHidden ? segmentView.frame.maxY : heroSlot.frame.maxY) + 16
        duoColumn.setTopInset(scrollView.adjustedContentInset.top + 8 + firstCardY)
    }

    func endRefreshing() {
        // Polls call this every time; leave an idle control alone so it never touches the scroll view.
        guard refreshControl.isRefreshing else { return }
        refreshControl.endRefreshing()
    }

    private var segmentItems: [HYUCapsuleSegmentView.Item] {
        ["subway.tab.blue", "subway.tab.yellow", "subway.tab.transfer"].map { .init(title: String(localized: $0)) }
    }

    private func setupUI() {
        scrollView.alwaysBounceVertical = true
        scrollView.delegate = self
        scrollView.contentInsetAdjustmentBehavior = .automatic
        scrollView.showsVerticalScrollIndicator = false
        scrollView.accessibilityIdentifier = "subway.scroll"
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
            // Android SubwayGutter: 20 on both sides.
            $0.leading.trailing.equalTo(scrollView.frameLayoutGuide).inset(20)
        }
        segmentView.accessibilityLabel = String(localized: "subway.c.segment_group")
        contentStack.addArrangedSubview(segmentView)
        // Android: every block has 16 on top (hero, cards, skeleton).
        contentStack.setCustomSpacing(16, after: segmentView)
        heroSlot.axis = .vertical
        [heroView, serviceEndedCard, heroSkeleton].forEach(heroSlot.addArrangedSubview)
        heroSkeleton.backgroundColor = SettingsStyle.Color.segmentBackground
        heroSkeleton.layer.cornerRadius = 20
        heroSkeleton.layer.cornerCurve = .continuous
        heroSkeleton.snp.makeConstraints { $0.height.equalTo(194) }
        contentStack.addArrangedSubview(heroSlot)
        contentStack.setCustomSpacing(16, after: heroSlot)
        contentStack.addArrangedSubview(skeletonList)
        contentStack.setCustomSpacing(16, after: skeletonList)
        cardsStack.axis = .vertical
        cardsStack.spacing = 16
        for _ in 0 ..< 2 {
            let card = SubwaySectionCardView()
            card.onTimetableTap = { [weak self] in self?.onTimetableTap?($0) }
            cardsStack.addArrangedSubview(card)
        }
        contentStack.addArrangedSubview(cardsStack)
        secondCard.onTimetableTap = { [weak self] in self?.onTimetableTap?($0) }
        secondCard.isHidden = true
        duoColumn.stack.addArrangedSubview(secondCard)
        errorBlock.isHidden = true
        errorBlock.onRetry = { [weak self] in self?.onRetry?() }
        contentStack.addArrangedSubview(errorBlock)
        let fade = CafeteriaBottomFadeView()
        addSubview(fade)
        fade.snp.makeConstraints { $0.bottom.equalToSuperview(); $0.leading.trailing.equalTo(safeAreaLayoutGuide); $0.height.equalTo(120) }
        setupRefreshButton()
        segmentView.configure(items: segmentItems, selected: 0)
        segmentView.onSelect = { [weak self] index in
            guard let self else { return }
            let tab: SubwayTabType = index == 0 ? .line4 : index == 1 ? .lineSuin : .transfer
            onSelectTab?(tab)
        }
    }

    private func setupRefreshButton() {
        addSubview(refreshButton)
        refreshButton.snp.makeConstraints {
            $0.trailing.equalTo(safeAreaLayoutGuide).inset(RefreshFAB.margin)
            $0.bottom.equalTo(safeAreaLayoutGuide).inset(RefreshFAB.margin)
        }
        // Lets the last card scroll clear of the button.
        scrollView.contentInset.bottom = RefreshFAB.contentClearance - HYUMetrics.Layout.screenBottom
    }

    @objc
    private func refresh() {
        onRefresh?()
    }
}
