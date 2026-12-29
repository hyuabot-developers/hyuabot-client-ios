//
//  MapSheetView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// The map's persistent bottom sheet (Android `BottomSheetScaffold` content): a tappable handle, the search row,
/// then either the list table (browse and search) or the selection panel. It cannot be dismissed; `MapVC`
/// owns its height and the pan gesture.
final class MapSheetView: UIView {
    static let handleHeight: CGFloat = 44
    static let searchRowHeight: CGFloat = MapSearchBarView.height + 8

    let handleButton = UIButton(type: .custom)
    let searchBarView = MapSearchBarView()
    let cancelButton = UIButton(type: .system)
    let tableView = UITableView(frame: .zero, style: .plain)
    let selectionPanel = MapSelectionPanelView()
    var onHandleTap: (() -> Void)?
    var onCancel: (() -> Void)?

    private let grabber = UIView()
    private let searchRow = UIStackView()
    private var searchTrailing: Constraint?

    /// Bottom padding under the selection panel: 34, or the home-indicator inset plus 12 when larger.
    var bottomPadding: CGFloat { max(34, safeAreaInsets.bottom + 12) }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = SettingsStyle.Color.busSheetBackground
        layer.cornerRadius = 28
        layer.cornerCurve = .continuous
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: -2)
        accessibilityIdentifier = "map.sheet"
        configureHandle()
        configureSearchRow()
        configureBody()
        updateLayerColors()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _: UITraitCollection) in
            view.updateLayerColors()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Height of the sheet while the selection panel shows: handle + search row + panel + bottom padding.
    func selectionHeight(width: CGFloat) -> CGFloat {
        let panelWidth = max(0, width - 40)
        let panel = selectionPanel.systemLayoutSizeFitting(
            CGSize(width: panelWidth, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        return Self.handleHeight + Self.searchRowHeight + 8 + panel + bottomPadding
    }

    func setSearching(_ searching: Bool) {
        cancelButton.isHidden = !searching
        searchTrailing?.update(inset: searching ? 8 : 20)
    }

    func setHandle(expanded: Bool, enabled: Bool) {
        handleButton.isEnabled = enabled
        handleButton.isAccessibilityElement = enabled
        handleButton.accessibilityLabel = String(localized: expanded ? "map.c.sheet_collapse" : "map.c.sheet_expand")
    }

    func showSelection(_ shows: Bool) {
        selectionPanel.isHidden = !shows
        tableView.isHidden = shows
    }

    private func configureHandle() {
        let handleRow = UIView()
        addSubview(handleRow)
        handleRow.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview(); $0.height.equalTo(Self.handleHeight) }
        handleRow.addSubview(handleButton)
        handleButton.snp.makeConstraints { $0.top.centerX.equalToSuperview(); $0.size.equalTo(CGSize(width: 64, height: 48)) }
        grabber.backgroundColor = SettingsStyle.Android.outline
        grabber.layer.cornerRadius = 2
        grabber.isUserInteractionEnabled = false
        handleButton.addSubview(grabber)
        grabber.snp.makeConstraints {
            $0.top.equalToSuperview().offset(16)
            $0.centerX.equalToSuperview()
            $0.size.equalTo(CGSize(width: 32, height: 4))
        }
        handleButton.accessibilityIdentifier = "map.sheet_handle"
        handleButton.accessibilityTraits = .button
        handleButton.addAction(UIAction { [weak self] _ in self?.onHandleTap?() }, for: .touchUpInside)
    }

    private func configureSearchRow() {
        var config = UIButton.Configuration.plain()
        config.attributedTitle = AttributedString(
            String(localized: "map.c.cancel"),
            attributes: AttributeContainer([.font: SettingsStyle.font(14, bold: true)])
        )
        config.baseForegroundColor = SettingsStyle.Color.accent
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        cancelButton.configuration = config
        cancelButton.accessibilityIdentifier = "map.search_cancel"
        cancelButton.isHidden = true
        cancelButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(HYUMetrics.Layout.headerButtonHitHeight) }
        cancelButton.setContentHuggingPriority(.required, for: .horizontal)
        cancelButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        cancelButton.addAction(UIAction { [weak self] _ in self?.onCancel?() }, for: .touchUpInside)

        searchRow.axis = .horizontal
        searchRow.alignment = .center
        searchRow.spacing = 4
        [searchBarView, cancelButton].forEach(searchRow.addArrangedSubview)
        addSubview(searchRow)
        searchRow.snp.makeConstraints {
            $0.top.equalToSuperview().offset(Self.handleHeight)
            $0.leading.equalToSuperview().inset(20)
            // The cancel button's own 12pt inset reaches into the 20pt margin, as Android's negative margin does.
            searchTrailing = $0.trailing.equalToSuperview().inset(20).constraint
            $0.height.equalTo(MapSearchBarView.height)
        }
        searchBarView.snp.makeConstraints { $0.height.equalTo(MapSearchBarView.height) }
    }

    private func configureBody() {
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        tableView.keyboardDismissMode = .onDrag
        tableView.showsVerticalScrollIndicator = false
        tableView.sectionHeaderTopPadding = 0
        tableView.accessibilityIdentifier = "map.sheet_list"
        tableView.register(MapListRowCell.self, forCellReuseIdentifier: MapListRowCell.reuseIdentifier)
        tableView.register(MapSectionHeaderCell.self, forCellReuseIdentifier: MapSectionHeaderCell.reuseIdentifier)
        tableView.register(MapRecentsHeaderCell.self, forCellReuseIdentifier: MapRecentsHeaderCell.reuseIdentifier)
        tableView.register(MapSearchSkeletonCellView.self, forCellReuseIdentifier: MapSearchSkeletonCellView.reuseIdentifier)
        tableView.register(SearchEmptyCellView.self, forCellReuseIdentifier: SearchEmptyCellView.reuseIdentifier)
        addSubview(tableView)
        tableView.snp.makeConstraints {
            $0.top.equalTo(searchRow.snp.bottom).offset(8)
            $0.leading.trailing.equalToSuperview()
            // MapVC adds the keyboard limit; the table otherwise runs to the sheet's bottom edge.
            $0.bottom.equalToSuperview().priority(.high)
        }

        selectionPanel.isHidden = true
        addSubview(selectionPanel)
        selectionPanel.snp.makeConstraints {
            $0.top.equalTo(searchRow.snp.bottom).offset(16)
            $0.leading.trailing.equalToSuperview().inset(20)
        }
    }

    private func updateLayerColors() {
        layer.shadowColor = UIColor.black.resolvedColor(with: traitCollection).cgColor
    }
}
