//
//  OpenSourceLicensesVC.swift
//  hyuabot
//
//  Licenses list (LicensesScreen.kt): inline search field, intro, then flat groups (header + divider,
//  rows with 20pt-inset dividers). An empty search shows a clear-query button.
//

import SnapKit
import UIKit

final class OpenSourceLicensesVC: UIViewController, SettingsStyledScreen {
    private let licenses = OpenSourceLicenseCatalog.load()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    /// Rebuilt on every query; the search field and intro stay so the keyboard is not dropped.
    private let groupsStack = UIStackView()
    private let searchField = UITextField()
    /// Whether the list currently shows the "no results" state, so VoiceOver announces it only on entering it.
    private var isShowingNoResults = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "setting.c.licenses")
        navigationItem.backButtonTitle = String(localized: "licenses.back")
        navigationItem.backButtonDisplayMode = .minimal
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        view.backgroundColor = SettingsStyle.Color.background
        configureContent()
        setContentScrollView(scrollView, for: .top)
        rebuildSections(query: "")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        SettingsNavigationStyle.screenWillAppear(self)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    private func configureContent() {
        scrollView.accessibilityIdentifier = "setting.open_source_licenses.list"
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        view.addSubview(scrollView)
        scrollView.snp.makeConstraints { $0.edges.equalTo(view.safeAreaLayoutGuide) }
        contentStack.axis = .vertical
        scrollView.addSubview(contentStack)
        contentStack.snp.makeConstraints { make in
            make.top.leading.trailing.equalTo(scrollView.contentLayoutGuide)
            make.width.equalTo(scrollView.frameLayoutGuide)
            make.bottom.equalTo(scrollView.contentLayoutGuide).inset(40)
        }
        contentStack.addArrangedSubview(makeSearchField())
        let intro = UILabel()
        intro.attributedText = SettingsStyle.attributedText(
            String(format: String(localized: "licenses.intro.%lld"), licenses.count),
            font: SettingsStyle.font(13),
            color: SettingsStyle.Color.secondaryText,
            lineHeight: 19
        )
        intro.numberOfLines = 0
        contentStack.addArrangedSubview(padded(intro, UIEdgeInsets(top: 12, left: 20, bottom: 0, right: 20)))
        groupsStack.axis = .vertical
        contentStack.addArrangedSubview(groupsStack)
    }

    /// Search bar (LicenseSearchField): 20 sides / 16 top, height 56, radius 28, magnifier 24 + 12 gap.
    private func makeSearchField() -> UIView {
        let field = UIView()
        field.backgroundColor = SettingsStyle.Color.card
        field.layer.cornerRadius = 28
        field.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(
            systemName: "magnifyingglass",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        ))
        icon.tintColor = SettingsStyle.Color.secondaryText
        icon.contentMode = .center
        icon.isAccessibilityElement = false
        searchField.font = SettingsStyle.font(16)
        searchField.textColor = SettingsStyle.Color.text
        searchField.tintColor = SettingsStyle.Color.accent
        searchField.attributedPlaceholder = NSAttributedString(
            string: String(localized: "setting.c.licenses_search"),
            attributes: [.foregroundColor: SettingsStyle.Color.secondaryText, .font: SettingsStyle.font(16)]
        )
        searchField.returnKeyType = .search
        searchField.clearButtonMode = .whileEditing
        searchField.autocorrectionType = .no
        searchField.autocapitalizationType = .none
        searchField.adjustsFontForContentSizeCategory = true
        searchField.accessibilityIdentifier = "setting.open_source_licenses.search"
        searchField.addAction(UIAction { [weak self] _ in self?.searchChanged() }, for: .editingChanged)
        searchField.addAction(UIAction { [weak self] _ in self?.searchField.resignFirstResponder() }, for: .editingDidEndOnExit)
        field.addSubview(icon)
        field.addSubview(searchField)
        icon.snp.makeConstraints { make in
            make.leading.equalToSuperview().inset(16)
            make.centerY.equalToSuperview()
            make.size.equalTo(24)
        }
        searchField.snp.makeConstraints { make in
            make.leading.equalTo(icon.snp.trailing).offset(12)
            make.trailing.equalToSuperview().inset(16)
            make.top.bottom.equalToSuperview()
        }
        field.snp.makeConstraints { $0.height.greaterThanOrEqualTo(56) }
        return padded(field, UIEdgeInsets(top: 16, left: 20, bottom: 0, right: 20))
    }

    private func searchChanged() {
        rebuildSections(query: searchField.text ?? "")
    }

    private func rebuildSections(query: String) {
        groupsStack.arrangedSubviews.forEach { item in
            groupsStack.removeArrangedSubview(item)
            item.removeFromSuperview()
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = OpenSourceLicenseCatalog.filter(licenses, query: trimmed)
        let showsNoResults = filtered.isEmpty && !licenses.isEmpty
        defer { isShowingNoResults = showsNoResults }
        if filtered.isEmpty {
            groupsStack.addArrangedSubview(licenses.isEmpty ? makeUnavailable() : makeNoResults(query: trimmed))
            if showsNoResults, !isShowingNoResults {
                UIAccessibility.post(notification: .announcement, argument: String(localized: "setting.c.licenses_no_results"))
            }
            return
        }
        for group in OpenSourceLicenseCatalog.groups(for: filtered) {
            let groupName = group.kind.badgeTitle
            groupsStack.addArrangedSubview(makeGroupHeader(groupName, count: group.licenses.count))
            for (index, license) in group.licenses.enumerated() {
                groupsStack.addArrangedSubview(makeRow(license, groupName: groupName, first: index == 0))
            }
        }
    }

    /// Group header: 16 top, name and count in 13/18 Bold onSurfaceVariant, 6 bottom, then a full-width divider.
    private func makeGroupHeader(_ name: String, count: Int) -> UIView {
        let container = UIView()
        let title = UILabel()
        title.text = name
        title.font = SettingsStyle.font(13, bold: true)
        title.textColor = SettingsStyle.Color.secondaryText
        title.accessibilityTraits = .header
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let countLabel = UILabel()
        countLabel.text = String(format: String(localized: "licenses.group.count.%lld"), count)
        countLabel.font = SettingsStyle.monospacedDigitFont(13, bold: true)
        countLabel.textColor = SettingsStyle.Color.secondaryText
        countLabel.setContentHuggingPriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [title, countLabel])
        row.alignment = .center
        row.spacing = 8
        let divider = makeDivider()
        container.addSubview(row)
        container.addSubview(divider)
        row.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(16)
            make.leading.trailing.equalToSuperview().inset(20)
        }
        divider.snp.makeConstraints { make in
            make.top.equalTo(row.snp.bottom).offset(6)
            make.leading.trailing.bottom.equalToSuperview()
        }
        return container
    }

    /// Row: minimum 56, 20 sides / 8 vertical, name 16 Bold, "v{version}" 13 tabular digits.
    private func makeRow(_ license: OpenSourceLicenseEntry, groupName: String, first: Bool) -> UIView {
        let row = OpenSourceLicenseRowControl()
        row.isAccessibilityElement = true
        row.accessibilityTraits = .button
        row.accessibilityLabel = String(
            format: String(localized: "setting.c.licenses_row_description"), license.name, license.version, groupName
        )
        if !first {
            let divider = makeDivider()
            row.addSubview(divider)
            divider.snp.makeConstraints { make in
                make.top.equalToSuperview()
                make.leading.trailing.equalToSuperview().inset(20)
            }
        }
        let name = UILabel()
        name.text = license.name
        name.font = SettingsStyle.font(16, bold: true)
        name.textColor = SettingsStyle.Color.text
        name.lineBreakMode = .byTruncatingTail
        name.numberOfLines = traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge ? 2 : 1
        let version = UILabel()
        version.text = "v\(license.version)"
        version.font = SettingsStyle.monospacedDigitFont(13)
        version.textColor = SettingsStyle.Color.secondaryText
        version.lineBreakMode = .byTruncatingTail
        let labels = UIStackView(arrangedSubviews: [name, version])
        labels.axis = .vertical
        labels.spacing = 2
        labels.isUserInteractionEnabled = false
        row.addSubview(labels)
        labels.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(20)
            make.top.greaterThanOrEqualToSuperview().inset(8)
            make.bottom.lessThanOrEqualToSuperview().inset(8)
            make.centerY.equalToSuperview()
        }
        row.snp.makeConstraints { $0.height.greaterThanOrEqualTo(56) }
        row.addAction(UIAction { [weak self] _ in self?.showDetail(for: license) }, for: .touchUpInside)
        return row
    }

    /// No results (NoResults): 72 top, 40 sides, 48 magnifier, title, query line, outlined "clear" button.
    private func makeNoResults(query: String) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8
        let icon = UIImageView(image: UIImage(
            systemName: "magnifyingglass",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 36, weight: .light)
        ))
        icon.tintColor = SettingsStyle.Android.iconTertiary
        icon.contentMode = .center
        icon.isAccessibilityElement = false
        icon.snp.makeConstraints { $0.size.equalTo(48) }
        stack.addArrangedSubview(icon)
        let title = centeredLabel(
            String(localized: "setting.c.licenses_no_results"),
            font: SettingsStyle.font(17, bold: true),
            color: SettingsStyle.Color.text
        )
        stack.setCustomSpacing(16, after: icon)
        stack.addArrangedSubview(title)
        stack.addArrangedSubview(centeredLabel(
            String(format: String(localized: "setting.c.licenses_no_results_query"), query),
            font: SettingsStyle.font(15),
            color: SettingsStyle.Color.secondaryText
        ))
        var configuration = UIButton.Configuration.plain()
        configuration.attributedTitle = AttributedString(
            String(localized: "setting.c.licenses_clear_query"),
            attributes: AttributeContainer([
                .font: SettingsStyle.font(14, bold: true),
                .foregroundColor: SettingsStyle.Color.accent
            ])
        )
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24)
        configuration.background.strokeColor = SettingsStyle.Android.outline
        configuration.background.strokeWidth = 1
        configuration.cornerStyle = .capsule
        let clear = UIButton(configuration: configuration)
        clear.accessibilityIdentifier = "setting.open_source_licenses.clear_query"
        clear.addAction(UIAction { [weak self] _ in
            self?.searchField.text = ""
            self?.rebuildSections(query: "")
        }, for: .touchUpInside)
        clear.snp.makeConstraints { $0.height.greaterThanOrEqualTo(40) }
        stack.setCustomSpacing(12, after: stack.arrangedSubviews.last ?? title)
        stack.addArrangedSubview(clear)
        return padded(stack, UIEdgeInsets(top: 72, left: 40, bottom: 0, right: 40))
    }

    private func makeUnavailable() -> UIView {
        padded(centeredLabel(
            String(localized: "licenses.empty"), font: SettingsStyle.font(15), color: SettingsStyle.Color.secondaryText
        ), UIEdgeInsets(top: 72, left: 40, bottom: 0, right: 40))
    }

    private func centeredLabel(_ text: String, font: UIFont, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    private func makeDivider() -> UIView {
        let divider = UIView()
        divider.backgroundColor = SettingsStyle.Android.outlineVariant
        divider.isUserInteractionEnabled = false
        divider.snp.makeConstraints { $0.height.equalTo(1) }
        return divider
    }

    private func padded(_ content: UIView, _ insets: UIEdgeInsets) -> UIView {
        let container = UIView()
        container.addSubview(content)
        content.snp.makeConstraints { $0.edges.equalToSuperview().inset(insets) }
        return container
    }

    private func showDetail(for license: OpenSourceLicenseEntry) {
        let detail = OpenSourceLicenseDetailVC(license: license)
        detail.hidesBottomBarWhenPushed = hidesBottomBarWhenPushed
        navigationController?.pushViewController(detail, animated: true)
    }
}

/// Full-width tappable license row with a pressed tint.
private final class OpenSourceLicenseRowControl: UIControl {
    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? SettingsStyle.Color.separator.withAlphaComponent(0.6) : .clear }
    }
}
