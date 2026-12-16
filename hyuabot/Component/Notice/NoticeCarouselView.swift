//
//  NoticeCarouselView.swift
//  hyuabot
//

import UIKit

class NoticeCarouselView: UIView {
    private var notices: [Notice] = []
    private var currentIndex: Int = 0
    private var timer: Timer?
    private var manuallyScrolled: Bool = false
    var titleColor: UIColor = .label {
        didSet {
            collectionView.reloadData()
        }
    }

    var onNoticeTapped: ((String) -> Void)?
    var onPageChanged: ((_ index: Int, _ count: Int) -> Void)?
    var titleStyle: NoticeTitleStyle = .standard {
        didSet {
            collectionView.reloadData()
        }
    }
    /// Whether the bar hosting the carousel is shown. The skeleton pulses only while it is: a repeating animation
    /// on a hidden bar still keeps the render server compositing every frame.
    var isHostVisible = true {
        didSet { if isHostVisible != oldValue { updateSkeletonAnimation() } }
    }

    private let skeletonBar = UIView().then {
        $0.backgroundColor = UIColor.white.withAlphaComponent(0.36)
        $0.layer.cornerRadius = 4
        $0.layer.masksToBounds = true
    }

    private lazy var collectionView: UICollectionView = {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0

        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .clear
        collectionView.isPagingEnabled = true
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.isScrollEnabled = true
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(NoticeCell.self, forCellWithReuseIdentifier: NoticeCell.reuseIdentifier)
        return collectionView
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(collectionView)
        addSubview(skeletonBar)
        collectionView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        skeletonBar.snp.makeConstraints { make in
            make.leading.trailing.equalToSuperview().inset(12)
            make.centerY.equalToSuperview()
            make.height.equalTo(14)
        }
        setLoading(true)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setupUI(with notices: [Notice]) {
        // Polls republish the same notices every 10-15 s. Keep the page, the cells and the timer as they are
        // so the carousel does not jump back to the first notice.
        // A screen that stopped the timer on disappear restarts it here.
        if notices == self.notices, !collectionView.isHidden {
            if timer == nil { startAutoScroll() }
            return
        }
        self.notices = notices
        currentIndex = 0
        setLoading(false)
        collectionView.reloadData()
        startAutoScroll()
        onPageChanged?(currentIndex, notices.count)
    }

    func setLoading(_ isLoading: Bool) {
        skeletonBar.isHidden = !isLoading
        collectionView.isHidden = isLoading

        if isLoading { stopAutoScroll() }
        updateSkeletonAnimation()
    }

    private func updateSkeletonAnimation() {
        skeletonBar.layer.removeAnimation(forKey: "noticeSkeletonOpacity")
        guard !skeletonBar.isHidden, isHostVisible else { return }
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 0.45
        animation.toValue = 1.0
        animation.duration = 0.9
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        skeletonBar.layer.add(animation, forKey: "noticeSkeletonOpacity")
    }

    func startAutoScroll() {
        stopAutoScroll()
        guard notices.count > 1, !manuallyScrolled else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scrollToNext()
            }
        }
    }

    func stopAutoScroll() {
        timer?.invalidate()
        timer = nil
    }

    func resumeAutoScroll() {
        manuallyScrolled = false
        startAutoScroll()
    }

    private func scrollToNext() {
        currentIndex = (currentIndex + 1) % notices.count
        collectionView.scrollToItem(at: IndexPath(item: currentIndex, section: 0), at: .centeredHorizontally, animated: false)
        onPageChanged?(currentIndex, notices.count)
    }
}

extension NoticeCarouselView: UIScrollViewDelegate {
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        manuallyScrolled = true
        stopAutoScroll()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        let pageWidth = collectionView.bounds.width
        guard pageWidth > 0 else { return }
        currentIndex = Int(round(collectionView.contentOffset.x / pageWidth))
        onPageChanged?(currentIndex, notices.count)
    }
}

extension NoticeCarouselView: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        notices.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: "NoticeCell", for: indexPath
        ) as? NoticeCell else { fatalError("Unable to dequeue NoticeCell") }
        let notice = notices[indexPath.item]
        cell.titleColor = titleColor
        cell.titleStyle = titleStyle
        cell.setupUI(with: notice)
        cell.onTap = { [weak self] in
            guard let url = notice.url else { return }
            guard !url.isEmpty else { return }
            self?.onNoticeTapped?(url)
        }
        return cell
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        CGSize(width: collectionView.bounds.width, height: collectionView.bounds.height)
    }
}
