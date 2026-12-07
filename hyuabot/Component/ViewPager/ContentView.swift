//
//  ContentView.swift
//  hyuabot
//

import UIKit

@MainActor
protocol ContentViewDelegate: AnyObject {
    func didMoveToPage(index: Int)
}

class ContentView: UIView {
    private(set) var currentIndex = 0
    private var pendingIndex: Int?
    private var lastCollectionViewWidth: CGFloat?

    var pages: [UIView] = [] {
        didSet { collectionView.reloadData() }
    }

    weak var delegate: ContentViewDelegate?
    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout().then {
            $0.scrollDirection = .horizontal
        }
        return UICollectionView(frame: .zero, collectionViewLayout: layout).then {
            $0.showsHorizontalScrollIndicator = false
            $0.isPagingEnabled = true
            $0.contentInsetAdjustmentBehavior = .never
            $0.backgroundColor = .clear
            $0.register(ContentViewCell.self, forCellWithReuseIdentifier: "ContentViewCell")
            $0.dataSource = self
            $0.delegate = self
        }
    }()

    // MARK: - Initialization

    init(pages: [UIView] = []) {
        self.pages = pages
        super.init(frame: .zero)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - UI Setup

    private func setupUI() {
        backgroundColor = .clear
        addSubview(collectionView)
        collectionView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
    }

    func moveToPage(index: Int, animated: Bool = true) {
        guard pages.indices.contains(index) else { return }
        currentIndex = index
        guard collectionView.bounds.width > 0 else {
            pendingIndex = index
            setNeedsLayout()
            return
        }
        // scrollToItem is a no-op on a paging collection view (UIKit, iOS 14+), so set the offset directly.
        scrollToPageOffset(index, animated: animated)
    }

    /// Re-sizes the pages to the pager's current bounds. `layoutSubviews` only does this when the width changes, so a
    /// screen whose pager gets shorter (e.g. a header above it that grows once data arrives) calls this; otherwise the
    /// pages keep their old, taller size and slide up under the header.
    func relayoutPages() {
        collectionView.collectionViewLayout.invalidateLayout()
        collectionView.layoutIfNeeded()
        scrollToPageOffset(currentIndex, animated: false)
    }

    private func scrollToPageOffset(_ index: Int, animated: Bool) {
        let width = collectionView.bounds.width
        guard width > 0 else { return }
        collectionView.setContentOffset(CGPoint(x: width * CGFloat(index), y: 0), animated: animated)
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let width = collectionView.bounds.width
        if lastCollectionViewWidth != width {
            lastCollectionViewWidth = width
            collectionView.collectionViewLayout.invalidateLayout()
            if width > 0, pages.indices.contains(currentIndex) {
                collectionView.layoutIfNeeded()
                scrollToPageOffset(currentIndex, animated: false)
            }
        }

        if let pendingIndex, width > 0 {
            self.pendingIndex = nil
            collectionView.layoutIfNeeded()
            scrollToPageOffset(pendingIndex, animated: false)
        }
    }
}

extension ContentView: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        pages.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: "ContentViewCell", for: indexPath
        ) as? ContentViewCell else { fatalError("Unable to dequeue ContentViewCell") }
        guard pages.indices.contains(indexPath.item) else { return cell }
        cell.content = pages[indexPath.item]
        return cell
    }
}

extension ContentView: UICollectionViewDelegateFlowLayout {
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        guard scrollView.frame.width > 0 else { return }
        let index = Int((scrollView.contentOffset.x / scrollView.frame.width).rounded())
        guard pages.indices.contains(index) else { return }
        currentIndex = index
        delegate?.didMoveToPage(index: index)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        collectionView.frame.size
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        minimumLineSpacingForSectionAt section: Int
    ) -> CGFloat {
        0
    }
}
