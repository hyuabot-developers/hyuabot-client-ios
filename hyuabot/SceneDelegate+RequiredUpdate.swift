//
//  SceneDelegate+RequiredUpdate.swift
//  hyuabot
//

import UIKit

extension SceneDelegate {
    /// Asks the backend once per launch whether this version is below the minimum. The answer is never stored,
    /// so a bad response cannot lock the app beyond this launch.
    func checkRequiredUpdate() {
        Task { @MainActor in
            guard let url = await AppUpdatePolicy.requiredUpdateURL() else { return }
            presentRequiredUpdate(url: url)
        }
    }

    private func presentRequiredUpdate(url: URL) {
        guard let rootVC = window?.rootViewController else { return }
        let alert = UIAlertController(
            title: String(localized: "app.update.required.title"),
            message: String(localized: "app.update.required.message"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "app.update.required.action"), style: .default) { [weak self] _ in
            UIApplication.shared.open(url)
            // The alert closes when tapped; show it again so the app stays blocked until it is updated.
            self?.presentRequiredUpdate(url: url)
        })
        var presenter = rootVC
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        presenter.present(alert, animated: true)
    }
}
