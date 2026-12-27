//
//  CafeteriaMenuPhotoButton.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Dish photo on a menu row, 4:3 like most of the portal's photos so the whole tray stays visible.
/// Shows a neutral icon while loading and when the photo cannot be loaded.
final class CafeteriaMenuPhotoButton: UIButton {
    static let size = CGSize(width: 96, height: 72)
    /// Covers the button at 3x after cropping, for photos from portrait 4:5 to wide 2:1.
    static let maxPixel = 432

    private let placeholder = UIImageView(image: UIImage(
        systemName: "fork.knife",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)
    ))
    private let photo = UIImageView()
    private var loadTask: Task<Void, Never>?

    init(url: URL, dimmed: Bool, loader: MenuPhotoLoader = .shared) {
        super.init(frame: .zero)
        backgroundColor = SettingsStyle.Color.segmentBackground
        layer.cornerRadius = 12
        clipsToBounds = true
        accessibilityIdentifier = "cafeteria.row.photo"
        placeholder.tintColor = SettingsStyle.Color.commuterFaint
        photo.contentMode = .scaleAspectFill
        photo.alpha = dimmed ? 0.5 : 1
        addSubview(placeholder)
        addSubview(photo)
        placeholder.snp.makeConstraints { $0.center.equalToSuperview() }
        photo.snp.makeConstraints { $0.edges.equalToSuperview() }
        snp.makeConstraints { $0.size.equalTo(Self.size) }
        if let image = loader.cachedImage(for: url, maxPixel: Self.maxPixel) {
            show(image)
            return
        }
        loadTask = Task { [weak self] in
            let image = await loader.image(for: url, maxPixel: Self.maxPixel)
            guard !Task.isCancelled, let image else { return }
            self?.show(image)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        loadTask?.cancel()
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }

    private func show(_ image: UIImage) {
        photo.image = image
        placeholder.isHidden = true
    }
}
