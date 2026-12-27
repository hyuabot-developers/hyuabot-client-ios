//
//  CafeteriaPhotoVC.swift
//  hyuabot
//

import SnapKit
import UIKit

/// Full-screen dish photo with pinch and double-tap zoom.
final class CafeteriaPhotoVC: UIViewController, UIScrollViewDelegate {
    private static let maxPixel = 2048

    private let url: URL
    private let loader: MenuPhotoLoader
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .large)
    private var loadTask: Task<Void, Never>?

    init(url: URL, title: String, loader: MenuPhotoLoader = .shared) {
        self.url = url
        self.loader = loader
        super.init(nibName: nil, bundle: nil)
        titleLabel.text = title
        modalPresentationStyle = .fullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        loadTask?.cancel()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        .lightContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.accessibilityIdentifier = "cafeteria.photo"
        setupPhoto()
        setupOverlay()
        load()
    }

    override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    private func setupPhoto() {
        scrollView.delegate = self
        scrollView.maximumZoomScale = 4
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = .image
        imageView.accessibilityLabel = titleLabel.text
        view.addSubview(scrollView)
        scrollView.addSubview(imageView)
        scrollView.snp.makeConstraints { $0.edges.equalToSuperview() }
        imageView.snp.makeConstraints {
            $0.edges.equalTo(scrollView.contentLayoutGuide)
            $0.size.equalTo(scrollView.frameLayoutGuide)
        }
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)
    }

    private func setupOverlay() {
        let close = UIButton(type: .system)
        close.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)),
            for: .normal
        )
        close.tintColor = .white
        close.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        close.layer.cornerRadius = 22
        close.accessibilityLabel = String(localized: "close")
        close.accessibilityIdentifier = "cafeteria.photo.close"
        close.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        titleLabel.font = SettingsStyle.font(17, bold: true)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.lineBreakStrategy = .hangulWordPriority
        titleLabel.isAccessibilityElement = false
        messageLabel.font = SettingsStyle.font(15)
        messageLabel.textColor = .white
        messageLabel.text = String(localized: "cafeteria.photo.failed")
        messageLabel.isHidden = true
        spinner.color = .white
        [titleLabel, messageLabel, spinner, close].forEach(view.addSubview)
        close.snp.makeConstraints {
            $0.size.equalTo(44)
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(8)
            $0.trailing.equalTo(view.safeAreaLayoutGuide).inset(16)
        }
        titleLabel.snp.makeConstraints {
            $0.leading.trailing.equalTo(view.safeAreaLayoutGuide).inset(24)
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(24)
        }
        messageLabel.snp.makeConstraints { $0.center.equalToSuperview() }
        spinner.snp.makeConstraints { $0.center.equalToSuperview() }
    }

    private func load() {
        // The row's small copy stands in until the full photo is ready.
        imageView.image = loader.cachedImage(for: url, maxPixel: CafeteriaMenuPhotoButton.maxPixel)
        if imageView.image == nil {
            spinner.startAnimating()
        }
        loadTask = Task { [weak self, loader, url] in
            let image = await loader.image(for: url, maxPixel: Self.maxPixel)
            guard !Task.isCancelled, let self else { return }
            spinner.stopAnimating()
            if let image {
                imageView.image = image
            }
            messageLabel.isHidden = imageView.image != nil
        }
    }

    @objc
    private func toggleZoom(_ recognizer: UITapGestureRecognizer) {
        guard scrollView.zoomScale == 1 else { return scrollView.setZoomScale(1, animated: true) }
        let point = recognizer.location(in: imageView)
        let size = CGSize(width: scrollView.bounds.width / 2.5, height: scrollView.bounds.height / 2.5)
        let origin = CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2)
        scrollView.zoom(to: CGRect(origin: origin, size: size), animated: true)
    }
}
