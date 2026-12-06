//
//  BusNoticeVC.swift
//  hyuabot
//

import UIKit
import WebKit

final class BusNoticeVC: UIViewController {
    private let url: URL
    private let webView = WKWebView()
    // The operator's page often takes several seconds; without these the sheet sits blank under its title.
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let errorView = StateView(sourceScreen: .busRealtime)
    private var hasLoadedOnce = false

    init(url: URL) {
        self.url = url
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        load()
    }

    private func load() {
        errorView.isHidden = true
        spinner.startAnimating()
        webView.load(URLRequest(url: url))
    }

    private func showError(_ error: Error) {
        spinner.stopAnimating()
        // Later link taps and cancelled loads (-999) must not cover a notice that already rendered.
        guard !hasLoadedOnce, (error as NSError).code != NSURLErrorCancelled else { return }
        errorView.apply(.error { [weak self] in self?.load() })
        errorView.isHidden = false
    }

    private func setupUI() {
        view.backgroundColor = SettingsStyle.Color.busSheetBackground
        let title = UILabel()
        title.accessibilityIdentifier = "bus.notice.title"
        title.attributedText = SettingsStyle.attributedText(
            String(localized: "notice.title"), font: SettingsStyle.font(20, bold: true),
            color: SettingsStyle.Color.text, lineHeight: 26
        )
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.accessibilityIdentifier = "bus.notice.web"
        webView.navigationDelegate = self
        spinner.hidesWhenStopped = true
        spinner.accessibilityIdentifier = "bus.notice.loading"
        errorView.isHidden = true
        view.addSubview(title)
        // The spinner sits under the transparent web view, so the page covers it as soon as it paints.
        view.addSubview(spinner)
        view.addSubview(webView)
        view.addSubview(errorView)
        title.snp.makeConstraints { make in
            make.top.equalTo(view.safeAreaLayoutGuide).offset(11)
            make.horizontalEdges.equalToSuperview().inset(20)
            make.height.equalTo(52)
        }
        webView.snp.makeConstraints { make in
            make.top.equalTo(title.snp.bottom).offset(3)
            make.horizontalEdges.bottom.equalToSuperview()
        }
        spinner.snp.makeConstraints { make in
            make.centerX.equalToSuperview()
            make.top.equalTo(webView).offset(HYUMetrics.Space.xxl)
        }
        errorView.snp.makeConstraints { make in
            make.top.horizontalEdges.equalTo(webView)
            make.bottom.lessThanOrEqualTo(webView)
        }
    }
}

extension BusNoticeVC: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        hasLoadedOnce = true
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        spinner.stopAnimating()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showError(error)
    }
}
