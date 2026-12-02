//
//  LoadFailureOverlay.swift
//  hyuabot
//

import SnapKit
import UIKit

/// When a screen fails to load, decides between the error state and the content still on screen.
enum LoadFailurePolicy {
    /// A failed first load shows the error state. A failed refresh keeps the data already shown.
    static func showsError(requestFailed: Bool, hasData: Bool) -> Bool {
        requestFailed && !hasData
    }
}

/// Shows the shared `StateView` error state (with a retry button) on top of a screen's content.
/// The view is added lazily and removed again once a load succeeds.
@MainActor
final class LoadFailureOverlay {
    private let stateView: StateView

    init(sourceScreen: AnalyticsScreen) {
        stateView = StateView(sourceScreen: sourceScreen)
        stateView.backgroundColor = SettingsStyle.Color.background
        stateView.accessibilityIdentifier = "state.error"
    }

    var isVisible: Bool { stateView.superview != nil }

    /// Covers `container` (below `topAnchorView` when given) with the error state, or removes it.
    func update(
        visible: Bool,
        in container: UIView,
        below topAnchorView: UIView? = nil,
        onRetry: @escaping () -> Void
    ) {
        guard visible else {
            stateView.removeFromSuperview()
            return
        }
        stateView.apply(.error(onRetry: onRetry))
        if stateView.superview !== container {
            stateView.removeFromSuperview()
            container.addSubview(stateView)
            stateView.snp.makeConstraints { make in
                if let topAnchorView {
                    make.top.equalTo(topAnchorView.snp.bottom)
                } else {
                    make.top.equalTo(container.safeAreaLayoutGuide)
                }
                make.leading.trailing.bottom.equalToSuperview()
            }
        }
        container.bringSubviewToFront(stateView)
    }
}
