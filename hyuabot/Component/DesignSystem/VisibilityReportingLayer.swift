//
//  VisibilityReportingLayer.swift
//  hyuabot
//
//  Backing layer for views that run a repeating animation (skeleton pulses). A table view hides a cell while it
//  waits in the reuse pool, and not always through the cell's own `isHidden` setter, so the view cannot see it
//  happen. A repeating animation left on a hidden layer still makes the render server composite every frame, so
//  those views stop their animation from `onHiddenChange` and start it again when they are shown.
//

import UIKit

final class VisibilityReportingLayer: CALayer {
    var onHiddenChange: (() -> Void)?

    override var isHidden: Bool {
        didSet {
            if isHidden != oldValue { onHiddenChange?() }
        }
    }
}
