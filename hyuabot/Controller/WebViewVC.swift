//
//  WebViewVC.swift
//  hyuabot
//

import SafariServices
import UIKit

class WebViewVC: UIViewController {
    let url: URL

    required init(url: URL) {
        self.url = url
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Safari is shown once; without this guard `viewWillAppear` re-presents it after the user closes Safari
    /// whenever this host is not popped (modal presentation, Duo detail pane).
    private var hasPresentedSafari = false

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard !hasPresentedSafari else { return }
        hasPresentedSafari = true
        logScreenView(.webView)
        let safariVC = SFSafariViewController(url: url)
        safariVC.delegate = self
        present(safariVC, animated: true, completion: {
            self.navigationController?.popViewController(animated: false)
        })
    }
}

extension WebViewVC: @MainActor SFSafariViewControllerDelegate {
    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
        // Pushed hosts were already popped; a modally presented host (or Duo detail) closes with Safari.
        guard navigationController == nil else {
            dismissOrClearDuoDetail()
            return
        }
        presentingViewController?.dismiss(animated: false)
    }
}
