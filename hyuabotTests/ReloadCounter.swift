//
//  ReloadCounter.swift
//  hyuabotTests
//
//  Counts full `reloadData()` calls on table and collection views so render tests can measure
//  how much UI a periodic refresh rebuilds.
//

import ObjectiveC
import UIKit

@MainActor
enum ReloadCounter {
    private(set) static var tables = 0
    private(set) static var collections = 0
    private static var installed = false
    /// When set, the app frames of each counted call are kept in `stacks` (to find who reloads).
    static var recordsStacks = false
    private(set) static var stacks: [String] = []

    static var total: Int { tables + collections }

    /// Only these views are counted. The tests run inside the app, whose own screens also listen to the shared
    /// relays, so a test scopes the counter to the screen it built.
    private static var scope: Set<ObjectIdentifier>?

    /// Counts only table and collection views reachable from `owner` through stored properties
    /// (child controllers, lazy views), including ones that are not on screen.
    static func scope(to owner: AnyObject) {
        var found = Set<ObjectIdentifier>()
        var visited = Set<ObjectIdentifier>()
        collect(owner, depth: 4, into: &found, visited: &visited)
        scope = found
    }

    private static func collect(_ value: Any, depth: Int, into found: inout Set<ObjectIdentifier>, visited: inout Set<ObjectIdentifier>) {
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            if let wrapped = mirror.children.first?.value { collect(wrapped, depth: depth, into: &found, visited: &visited) }
            return
        }
        guard let object = value as? AnyObject, object is UIView || object is UIViewController else { return }
        guard visited.insert(ObjectIdentifier(object)).inserted else { return }
        if object is UIScrollView { found.insert(ObjectIdentifier(object)) }
        guard depth > 0 else { return }
        var current: Mirror? = Mirror(reflecting: object)
        while let level = current {
            for child in level.children { collect(child.value, depth: depth - 1, into: &found, visited: &visited) }
            current = level.superclassMirror
        }
        if let controller = object as? UIViewController {
            controller.children.forEach { collect($0, depth: depth - 1, into: &found, visited: &visited) }
        }
    }

    fileprivate static func counts(_ view: UIView) -> Bool {
        scope?.contains(ObjectIdentifier(view)) ?? true
    }

    static func install() {
        guard !installed else { return }
        installed = true
        swap(UITableView.self, #selector(UITableView.reloadData), #selector(UITableView.counted_reloadData))
        swap(UICollectionView.self, #selector(UICollectionView.reloadData), #selector(UICollectionView.counted_reloadData))
    }

    /// Writes a measurement line to the test log (stderr), where the measurement script collects `[render]` lines.
    nonisolated static func report(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }

    static func reset() {
        tables = 0
        collections = 0
        stacks = []
    }

    static func clearScope() {
        scope = nil
    }

    fileprivate static func countTable() {
        tables += 1
        record("table")
    }

    fileprivate static func countCollection() {
        collections += 1
        record("collection")
    }

    private static func record(_ kind: String) {
        guard recordsStacks else { return }
        let all = Thread.callStackSymbols
        let app = all.filter { $0.contains(" hyuabot ") }
        let frames = (app.isEmpty ? Array(all.dropFirst(2)) : app).prefix(8)
        stacks.append(kind + ":\n" + frames.joined(separator: "\n"))
    }

    private static func swap(_ type: AnyClass, _ original: Selector, _ replacement: Selector) {
        guard let lhs = class_getInstanceMethod(type, original), let rhs = class_getInstanceMethod(type, replacement) else { return }
        method_exchangeImplementations(lhs, rhs)
    }
}

extension UITableView {
    @objc
    fileprivate func counted_reloadData() {
        MainActor.assumeIsolated { if ReloadCounter.counts(self) { ReloadCounter.countTable() } }
        counted_reloadData()
    }
}

extension UICollectionView {
    @objc
    fileprivate func counted_reloadData() {
        MainActor.assumeIsolated { if ReloadCounter.counts(self) { ReloadCounter.countCollection() } }
        counted_reloadData()
    }
}
