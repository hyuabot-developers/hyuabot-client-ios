//
//  MapSearchBarView.swift
//  hyuabot
//

import SnapKit
import UIKit

/// The sheet's search field (Android `SearchRow`): 56 tall, fully rounded, a 24 search glyph,
/// then a clear button when there is text or a small spinner while buildings first load.
final class MapSearchBarView: UIView, UITextFieldDelegate {
    static let height: CGFloat = 56

    let textField = UITextField()
    var onTextChange: ((String) -> Void)?
    var onBeginEditing: (() -> Void)?
    var onClear: (() -> Void)?

    private let contentStack = UIStackView()
    private let glassView = UIImageView()
    private let clearButton = UIButton(type: .system)
    private let clearGlyph = UIImageView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var trailingConstraint: Constraint?

    var text: String {
        get { textField.text ?? "" }
        set {
            textField.text = newValue
            updateTrailing()
        }
    }

    /// Shows the spinner while the first building fetch runs (hidden whenever there is text).
    var isLoading = false {
        didSet { updateTrailing() }
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: Self.height)
    }

    init() {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.card
        layer.cornerRadius = Self.height / 2
        layer.cornerCurve = .continuous
        configureContent()
        updateTrailing()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        onBeginEditing?()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private func configureContent() {
        contentStack.axis = .horizontal
        contentStack.alignment = .center
        contentStack.spacing = 16
        addSubview(contentStack)
        contentStack.snp.makeConstraints { make in
            make.top.bottom.equalToSuperview()
            make.leading.equalToSuperview().inset(16)
            trailingConstraint = make.trailing.equalToSuperview().inset(16).constraint
        }

        let configuration = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        glassView.image = UIImage(systemName: "magnifyingglass", withConfiguration: configuration)
        glassView.tintColor = SettingsStyle.Color.secondaryText
        glassView.contentMode = .center
        glassView.snp.makeConstraints { $0.size.equalTo(24) }

        textField.font = SettingsStyle.font(16)
        textField.adjustsFontForContentSizeCategory = true
        textField.textColor = SettingsStyle.Color.text
        textField.tintColor = SettingsStyle.Color.accent
        textField.attributedPlaceholder = NSAttributedString(
            string: String(localized: "map.building.search.placeholder"),
            attributes: [.foregroundColor: SettingsStyle.Color.secondaryText, .font: SettingsStyle.font(16)]
        )
        textField.accessibilityLabel = String(localized: "map.c.search_label")
        textField.returnKeyType = .search
        textField.autocorrectionType = .no
        textField.clearButtonMode = .never
        textField.accessibilityIdentifier = "map.search_text_field"
        textField.delegate = self
        textField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        textField.addTarget(self, action: #selector(textDidChange), for: .editingChanged)

        let glyph = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        clearGlyph.image = UIImage(systemName: "xmark.circle.fill", withConfiguration: glyph)
        clearGlyph.tintColor = SettingsStyle.Color.secondaryText
        clearGlyph.isUserInteractionEnabled = false
        clearButton.addSubview(clearGlyph)
        clearGlyph.snp.makeConstraints { $0.center.equalToSuperview() }
        clearButton.accessibilityLabel = String(localized: "map.search.clear")
        clearButton.accessibilityIdentifier = "map.search_clear"
        clearButton.snp.makeConstraints { $0.size.equalTo(48) }
        clearButton.addTarget(self, action: #selector(clearTapped), for: .touchUpInside)

        spinner.color = SettingsStyle.Color.secondaryText
        spinner.hidesWhenStopped = false
        spinner.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        spinner.accessibilityLabel = String(localized: "map.c.search_loading_a11y")
        spinner.isAccessibilityElement = true
        let spinnerBox = UIView()
        spinnerBox.addSubview(spinner)
        spinner.snp.makeConstraints { $0.center.equalToSuperview() }
        spinnerBox.snp.makeConstraints { $0.size.equalTo(48) }

        [glassView, textField, clearButton, spinnerBox].forEach(contentStack.addArrangedSubview)
    }

    @objc
    private func textDidChange() {
        updateTrailing()
        onTextChange?(textField.text ?? "")
    }

    @objc
    private func clearTapped() {
        textField.text = ""
        updateTrailing()
        onClear?()
    }

    private func updateTrailing() {
        let hasText = !(textField.text?.isEmpty ?? true)
        let showsSpinner = !hasText && isLoading
        clearButton.isHidden = !hasText
        spinner.superview?.isHidden = !showsSpinner
        if showsSpinner { spinner.startAnimating() } else { spinner.stopAnimating() }
        trailingConstraint?.update(inset: hasText || showsSpinner ? 4 : 16)
    }
}
