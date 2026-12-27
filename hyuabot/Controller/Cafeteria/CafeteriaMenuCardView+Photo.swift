//
//  CafeteriaMenuCardView+Photo.swift
//  hyuabot
//

import UIKit

/// Dish photos on a cafeteria card. Rows without a photo give the text the full width.
extension CafeteriaMenuCardView {
    /// The dish photo at the row's trailing edge.
    func makePhotoButton(row: CafeteriaMenuRowModel, title: String, soldOut: Bool) -> UIView? {
        guard let url = row.photoURL else { return nil }
        let button = CafeteriaMenuPhotoButton(url: url, dimmed: soldOut)
        button.addAction(UIAction { [weak self] _ in self?.openPhoto(url, title: title) }, for: .touchUpInside)
        return button
    }

    /// The row is one VoiceOver element, so the photo is opened with a custom action.
    func addPhotoAccessibilityAction(to container: UIView, row: CafeteriaMenuRowModel, title: String) {
        guard let url = row.photoURL else { return }
        let action = UIAccessibilityCustomAction(name: String(localized: "cafeteria.photo.open")) { [weak self] _ in
            self?.openPhoto(url, title: title)
            return true
        }
        container.accessibilityCustomActions = [action] + (container.accessibilityCustomActions ?? [])
    }

    private func openPhoto(_ url: URL, title: String) {
        AnalyticsManager.logSelect(.cafeteriaPhotoOpen)
        onPhotoTap?(url, title)
    }
}
