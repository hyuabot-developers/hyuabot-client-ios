//
//  OpenSourceLicenseDetailVC.swift
//  hyuabot
//

import SafariServices
import SnapKit
import UIKit

final class OpenSourceLicenseDetailVC: UIViewController, SettingsStyledScreen {
    private let license: OpenSourceLicenseEntry
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let licenseTextView = UITextView()

    init(license: OpenSourceLicenseEntry) {
        self.license = license
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = license.name
        navigationItem.backButtonTitle = String(localized: "licenses.back")
        SettingsNavigationStyle.apply(to: self, largeTitle: true)
        view.backgroundColor = SettingsStyle.Color.background
        configureLayout()
        setContentScrollView(scrollView, for: .top)
        contentStack.addArrangedSubview(makeHeaderSection())
        contentStack.addArrangedSubview(makeLicenseSection())
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (viewController: OpenSourceLicenseDetailVC, _) in
            viewController.applyLicenseBody()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        SettingsNavigationStyle.screenWillAppear(self)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        SettingsNavigationStyle.screenWillDisappear(self)
    }

    private func configureLayout() {
        scrollView.accessibilityIdentifier = "setting.open_source_licenses.detail"
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)
        scrollView.snp.makeConstraints { $0.edges.equalTo(view.safeAreaLayoutGuide) }
        contentStack.axis = .vertical
        contentStack.spacing = 0
        scrollView.addSubview(contentStack)
        contentStack.snp.makeConstraints { make in
            make.top.equalTo(scrollView.contentLayoutGuide)
            make.leading.trailing.equalTo(scrollView.contentLayoutGuide)
            make.width.equalTo(scrollView.frameLayoutGuide)
            make.bottom.equalTo(scrollView.contentLayoutGuide).inset(40)
        }
    }

    /// Source row between dividers (LicenseDetailScreen): link tile, host in 16 Bold, "소스 저장소 · v… · kind", ↗.
    private func makeHeaderSection() -> UIView {
        let container = UIView()
        guard let sourceURL = URL(string: license.source),
              license.source.hasPrefix("http://") || license.source.hasPrefix("https://") else { return container }
        let host = OpenSourceLicenseCatalog.displaySource(license.source)
        let kind = OpenSourceLicenseKind.classify(license.licenseText).badgeTitle
        let control = SourceRowControl()
        control.isAccessibilityElement = true
        control.accessibilityTraits = .link
        control.accessibilityIdentifier = "setting.open_source_licenses.source"
        control.accessibilityLabel = String(
            format: String(localized: "setting.c.licenses_source_description"), host, license.version
        )
        let row = makeSourceRow(host: host, kind: kind)
        row.alignment = .center
        row.spacing = 12
        row.isUserInteractionEnabled = false
        control.addSubview(row)
        row.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(20)
            make.top.bottom.equalToSuperview().inset(8)
        }
        control.snp.makeConstraints { $0.height.greaterThanOrEqualTo(56) }
        control.addAction(UIAction { [weak self] _ in
            let safari = SFSafariViewController(url: sourceURL)
            safari.dismissButtonStyle = .close
            self?.present(safari, animated: true)
        }, for: .touchUpInside)
        return betweenDividers(control, in: container)
    }

    /// Link tile, host (up to two lines) over "소스 저장소 · v… · kind" (one line, tail-truncated), then ↗.
    private func makeSourceRow(host: String, kind: String) -> UIStackView {
        let tile = SettingsBrandTileView(symbolName: "link")
        let name = UILabel()
        name.text = host
        name.font = SettingsStyle.font(16, bold: true)
        name.textColor = SettingsStyle.Color.text
        name.numberOfLines = 2
        name.lineBreakMode = .byTruncatingTail
        let subtitle = UILabel()
        subtitle.text = String(format: String(localized: "setting.c.licenses_source_subtitle"), license.version, kind)
        subtitle.font = SettingsStyle.monospacedDigitFont(13)
        subtitle.textColor = SettingsStyle.Color.secondaryText
        // One line: wrapping split the license kind ("Apache / License 2.0") onto a third line.
        subtitle.numberOfLines = 1
        subtitle.lineBreakMode = .byTruncatingTail
        let labels = UIStackView(arrangedSubviews: [name, subtitle])
        labels.axis = .vertical
        labels.spacing = 2
        labels.setContentHuggingPriority(.defaultLow, for: .horizontal)
        labels.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let mark = UIImageView(image: UIImage(
            systemName: "arrow.up.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        ))
        mark.tintColor = SettingsStyle.Android.iconTertiary
        mark.contentMode = .center
        mark.setContentHuggingPriority(.required, for: .horizontal)
        mark.snp.makeConstraints { $0.size.equalTo(14) }
        return UIStackView(arrangedSubviews: [tile, labels, mark])
    }

    /// Puts `control` between a top divider (16 below the previous content) and a bottom divider.
    private func betweenDividers(_ control: UIView, in container: UIView) -> UIView {
        let top = divider()
        let bottom = divider()
        container.addSubview(top)
        container.addSubview(control)
        container.addSubview(bottom)
        top.snp.makeConstraints { make in
            make.top.equalToSuperview().inset(16)
            make.leading.trailing.equalToSuperview()
        }
        control.snp.makeConstraints { make in
            make.top.equalTo(top.snp.bottom)
            make.leading.trailing.equalToSuperview()
        }
        bottom.snp.makeConstraints { make in
            make.top.equalTo(control.snp.bottom)
            make.leading.trailing.bottom.equalToSuperview()
        }
        return container
    }

    private func divider() -> UIView {
        let view = UIView()
        view.backgroundColor = SettingsStyle.Android.outlineVariant
        view.snp.makeConstraints { $0.height.equalTo(1) }
        return view
    }

    /// Invisible heading "라이선스 전문 · kind", then the text box: 20 sides, radius 16, padding 16.
    private func makeLicenseSection() -> UIView {
        let textView = licenseTextView
        textView.isEditable = false
        textView.isScrollEnabled = false
        textView.isSelectable = true
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.adjustsFontForContentSizeCategory = true
        applyLicenseBody()
        let card = UIView()
        card.backgroundColor = SettingsStyle.Color.card
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.addSubview(textView)
        textView.snp.makeConstraints { $0.edges.equalToSuperview().inset(16) }
        let kind = OpenSourceLicenseKind.classify(license.licenseText).badgeTitle
        let section = UIStackView()
        section.axis = .vertical
        section.addArrangedSubview(SettingsHeadingSpacerView(
            title: String(format: String(localized: "setting.c.licenses_full_text_header"), kind)
        ))
        section.addArrangedSubview(padded(card, horizontal: 20))
        return section
    }

    private func applyLicenseBody() {
        let body = Self.reflow(license.licenseText)
        licenseTextView.attributedText = SettingsStyle.attributedText(
            body,
            font: SettingsStyle.font(13),
            color: SettingsStyle.Android.licenseText,
            lineHeight: 20
        )
    }

    /// License files are hard-wrapped at ~80 columns; on a phone that leaves ragged half-lines. Joins a line onto
    /// the previous one when that one was long enough to be a wrapped line, and keeps blank lines and short lines
    /// (titles, "Version 2.0, January 2004") as their own lines.
    static func reflow(_ text: String) -> String {
        var lines: [String] = []
        var previousSourceLength = 0
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if !line.isEmpty, !lines.isEmpty, !(lines.last?.isEmpty ?? true),
               previousSourceLength >= 50, !startsBlock(line),
               lines.last?.contains(where: \.isLetter) == true {
                lines[lines.count - 1] += " " + line
            } else {
                lines.append(line)
            }
            previousSourceLength = line.count
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Lines that start their own item: bullets, "1." / "(a)" / "a)" markers and copyright notices.
    private static func startsBlock(_ line: String) -> Bool {
        // Separator rules ("=====", "-----") stay on their own line.
        if !line.contains(where: \.isLetter) { return true }
        if line.hasPrefix("*") || line.hasPrefix("-") || line.hasPrefix("•") || line.hasPrefix("Copyright")
            || line.hasPrefix("(c)") || line.hasPrefix("(C)") || line.hasPrefix("©") {
            return true
        }
        // "1." / "(12)" / "a)" / "(iv)" — but not abbreviations such as "Inc." / "Ltd." / "Co.".
        return line.range(
            of: #"^(\(?([0-9]{1,3}|[a-zA-Z]|[ivxIVX]{1,4})[.)])\s"#, options: .regularExpression
        ) != nil
    }

    private func padded(_ view: UIView, horizontal: CGFloat) -> UIView {
        let container = UIView()
        container.addSubview(view)
        view.snp.makeConstraints { make in
            make.edges.equalToSuperview().inset(UIEdgeInsets(
                top: 0,
                left: horizontal,
                bottom: 0,
                right: horizontal
            ))
        }
        return container
    }
}

private final class SourceRowControl: UIControl {
    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? SettingsStyle.Color.separator.withAlphaComponent(0.6) : .clear }
    }
}
