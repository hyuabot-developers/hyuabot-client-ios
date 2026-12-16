//
//  BusRealtimeContentView.swift
//  hyuabot
//
import SnapKit
import Then
import UIKit

/// What sits between the segments and the cards (Android BusUiState + hero slot).
enum BusRealtimeTopState: Equatable {
    case loading
    case hero([BusHeroEntry])
    /// No card on the tab has a bus: the no-service card takes the hero slot.
    case noService
    /// The latest request failed and nothing loaded covers the current cards: only the error block shows.
    case failed

    /// Android BusUiState: a failed request shows the error block (with a retry) only while there is no data for the
    /// current cards (first launch, or after the stops changed); otherwise the last arrivals stay on screen, rather
    /// than empty cards reading as "no service".
    static func resolve(lastRequestFailed: Bool, hasData: Bool, isLoading: Bool, hero: [BusHeroEntry]) -> BusRealtimeTopState {
        if lastRequestFailed, !hasData { return .failed }
        if isLoading { return .loading }
        return hero.isEmpty ? .noService : .hero(hero)
    }

    /// Whether the last successful response covered every (route, stop) pair of the given cards.
    static func hasData(for specs: [BusRealtimeSectionSpec], loaded: Set<BusRouteStop>) -> Bool {
        specs.allSatisfy { spec in spec.routes.allSatisfy { loaded.contains(BusRouteStop(route: $0, stop: spec.stopID)) } }
    }
}

struct BusRouteStop: Hashable {
    let route: Int32
    let stop: Int32
}

final class BusRealtimeContentView: UIView, UIScrollViewDelegate {
    var onRetry: (() -> Void)?
    var onSelectTab: ((BusRealtimeType) -> Void)?
    var onRefresh: (() -> Void)?
    var onSettingsTap: (() -> Void)?
    var onStopInfoTap: ((BusRealtimeSectionSpec) -> Void)?
    var onTimetableTap: ((BusRealtimeSectionSpec) -> Void)?
    var onLogTap: ((BusRealtimeSectionSpec) -> Void)?
    var onArrivalTap: ((BusRealtimeSectionSpec, BusArrivalRowModel) -> Void)?

    let segmentView = HYUCapsuleSegmentView(buttonIdentifierPrefix: "viewpager.tab", tone: BusRealtimeContentView.tone(for: .city))
    /// Refresh button with the countdown to the next poll; its tone follows the segment's.
    let refreshButton = RefreshFAB(tone: BusRealtimeContentView.tone(for: .city))
    let noticeBar = BusNoticeBarView()
    let settingsButton = HYUHeaderButton(
        style: .capsule,
        symbolName: "slider.horizontal.3",
        title: String(localized: "bus.quick_settings.title")
    )

    let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let cardsStack = UIStackView()
    private let heroSlot = UIStackView()
    private let heroView = BusHeroView()
    private let serviceEndedCard = BusServiceEndedCardView()
    private let heroSkeleton = UIView()
    let alternativeCard = BusAlternativeRouteCardView()
    private var alternativeHasOptions = false
    let errorBlock = BusErrorBlockView(title: String(localized: "bus.c.realtime_error_title"))
    private let refreshControl = UIRefreshControl()

    var firstCard: BusSectionCardView? { cardsStack.arrangedSubviews.first as? BusSectionCardView }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.background
        // Card text sets its line height when built; a text size change rebuilds the cards at once.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _: UITraitCollection) in
            view.rerenderForTextSize()
        }
        setupScrollView()
        setupSettingsButton()
        setupContent()
        setupFade()
        setupRefreshButton()
        segmentView.onSelect = { [weak self] index in
            let tab: BusRealtimeType = [.city, .seoul, .suwon][index]
            self?.onSelectTab?(tab)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// What the last `render` drew. A 15 s poll renders three times (relay, loading flag, response), usually with
    /// the same arrivals; those calls keep the views as they are.
    private struct Rendered: Equatable {
        let tab: BusRealtimeType
        let specs: [BusRealtimeSectionSpec]
        let contents: [BusSectionContent]
        let top: BusRealtimeTopState
    }

    private var rendered: Rendered?

    private func rerenderForTextSize() {
        guard let last = rendered else { return }
        rendered = nil
        render(tab: last.tab, specs: last.specs, contents: last.contents, top: last.top)
    }

    func render(
        tab: BusRealtimeType, specs: [BusRealtimeSectionSpec], contents: [BusSectionContent],
        top: BusRealtimeTopState = .loading
    ) {
        let next = Rendered(tab: tab, specs: specs, contents: contents, top: top)
        guard next != rendered else { return }
        let previous = rendered
        rendered = next
        let selected: Int
        switch tab {
        case .city: selected = 0
        case .seoul: selected = 1
        case .suwon: selected = 2
        }
        let tone = Self.tone(for: tab)
        segmentView.tone = tone
        refreshButton.tone = tone
        segmentView.configure(items: segmentItems, selected: selected)
        if previous?.top != top { renderTop(top) }
        // Same cards as before (same tab and stops): reconfigure only the cards whose arrivals changed.
        let cards = cardsStack.arrangedSubviews.compactMap { $0 as? BusSectionCardView }
        if let previous, previous.specs == specs, cards.count == contents.count {
            for (index, content) in contents.enumerated() where previous.contents[index] != content {
                cards[index].configure(content)
            }
            return
        }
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
            card.onArrivalTap = { [weak self] in self?.onArrivalTap?(spec, $0) }
            cardsStack.addArrangedSubview(card)
        }
    }

    /// The tone follows the tab (BusScreen.kt): City is green, Gangnam and Suwon are red.
    static func tone(for tab: BusRealtimeType) -> SettingsStyle.Android.SegmentTone {
        tab == .city ? SettingsStyle.Android.busGreenTone : SettingsStyle.Android.busRedTone
    }

    private func renderTop(_ top: BusRealtimeTopState) {
        let failed = top == .failed
        errorBlock.isHidden = !failed
        cardsStack.isHidden = failed
        heroSlot.isHidden = failed
        if failed { noticeBar.isHidden = true }
        alternativeCard.isHidden = failed || !alternativeHasOptions
        heroView.isHidden = true
        serviceEndedCard.isHidden = true
        heroSkeleton.isHidden = true
        switch top {
        case .loading: heroSkeleton.isHidden = false
        case let .hero(entries):
            heroView.configure(entries)
            heroView.isHidden = false
        case .noService: serviceEndedCard.isHidden = false
        case .failed: break
        }
        // Android: 12 below the hero, 16 between cards; the skeleton sits 16 down.
        contentStack.setCustomSpacing(top == .loading ? 16 : 12, after: noticeBar)
    }

    /// The alternative-route card below the stop cards; hidden when the scenario is nil or nothing can be made.
    func renderAlternatives(scenario: BusAlternativeScenario?, options: [BusAlternativeOption], now: Date) {
        alternativeHasOptions = scenario != nil && !options.isEmpty
        if alternativeHasOptions {
            alternativeCard.configure(options: options, now: now)
        }
        alternativeCard.isHidden = rendered?.top == .failed || !alternativeHasOptions
    }

    func endRefreshing() {
        // Polls call this every time; leave an idle control alone so it never touches the scroll view.
        guard refreshControl.isRefreshing else { return }
        refreshControl.endRefreshing()
    }

    private var segmentItems: [HYUCapsuleSegmentView.Item] {
        ["bus.tab.city", "bus.tab.seoul", "bus.tab.suwon"].map { .init(title: String(localized: $0)) }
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
            // Android gutter: 20 on both sides.
            $0.leading.trailing.equalTo(scrollView.frameLayoutGuide).inset(20)
        }
    }

    private func setupContent() {
        segmentView.accessibilityLabel = String(localized: "bus.c.segment_group")
        contentStack.addArrangedSubview(segmentView)
        contentStack.setCustomSpacing(12, after: segmentView)
        contentStack.addArrangedSubview(noticeBar)
        contentStack.setCustomSpacing(12, after: noticeBar)
        heroSlot.axis = .vertical
        [heroView, serviceEndedCard, heroSkeleton].forEach(heroSlot.addArrangedSubview)
        heroSkeleton.backgroundColor = SettingsStyle.Color.segmentBackground
        heroSkeleton.layer.cornerRadius = 20
        heroSkeleton.snp.makeConstraints { $0.height.equalTo(136) }
        contentStack.addArrangedSubview(heroSlot)
        contentStack.setCustomSpacing(12, after: heroSlot)
        cardsStack.axis = .vertical
        cardsStack.spacing = 16
        contentStack.addArrangedSubview(cardsStack)
        contentStack.setCustomSpacing(16, after: cardsStack)
        alternativeCard.isHidden = true
        contentStack.addArrangedSubview(alternativeCard)
        errorBlock.isHidden = true
        errorBlock.onRetry = { [weak self] in self?.onRetry?() }
        contentStack.addArrangedSubview(errorBlock)
        segmentView.configure(items: segmentItems, selected: 0)
    }

    private func setupFade() {
        let fade = CafeteriaBottomFadeView()
        fade.isUserInteractionEnabled = false
        addSubview(fade)
        fade.snp.makeConstraints { $0.leading.trailing.bottom.equalToSuperview(); $0.height.equalTo(120) }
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

    @objc
    private func settingsTapped() {
        onSettingsTap?()
    }
}
