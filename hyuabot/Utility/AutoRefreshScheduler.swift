//
//  AutoRefreshScheduler.swift
//  hyuabot
//
//  Drives a screen's periodic refresh and its refresh button (same contract as the Android app):
//  - `start` fetches at once; the countdown to the next fetch starts when that fetch completes.
//  - `isFetching` is true from the start of a fetch until its completion (or a stop / safety timeout).
//  - A manual request (refresh button, pull to refresh, retry) is ignored while a fetch is in flight or within
//    `minimumManualGap` of the last completion; its completion still runs so a pull indicator always ends.
//  - A failed fetch completes like any other, so the cycle keeps going.
//

import Foundation

/// A pending timer callback that can be cancelled.
@MainActor
protocol AutoRefreshCancellable: AnyObject {
    func cancel()
}

/// Time source and timer for `AutoRefreshScheduler`, injectable for tests.
@MainActor
protocol AutoRefreshClock: AnyObject {
    var now: Date { get }
    func schedule(after interval: TimeInterval, _ action: @escaping @MainActor () -> Void) -> AutoRefreshCancellable
}

/// The real clock: `Date()` and main-run-loop timers.
@MainActor
final class SystemAutoRefreshClock: AutoRefreshClock {
    private final class TimerToken: AutoRefreshCancellable {
        var timer: Timer?
        func cancel() {
            timer?.invalidate()
            timer = nil
        }
    }

    var now: Date { Date() }

    func schedule(after interval: TimeInterval, _ action: @escaping @MainActor () -> Void) -> AutoRefreshCancellable {
        let token = TimerToken()
        let timer = Timer(timeInterval: max(interval, 0), repeats: false) { _ in
            MainActor.assumeIsolated { action() }
        }
        // Common modes so the countdown keeps running while a list is being scrolled.
        RunLoop.main.add(timer, forMode: .common)
        token.timer = timer
        return token
    }
}

@MainActor
final class AutoRefreshScheduler {
    /// What the refresh button draws.
    struct State: Equatable {
        var isFetching: Bool
        /// When the next automatic fetch fires; nil while fetching or stopped.
        var nextFireDate: Date?
        var interval: TimeInterval
    }

    /// Calls the screen's fetch; the screen calls the argument exactly once when the fetch ends (success, failure,
    /// or a stale response it discarded). Extra or late calls are ignored.
    typealias Fetch = (_ completion: @escaping @MainActor () -> Void) -> Void

    let interval: TimeInterval
    let minimumManualGap: TimeInterval
    /// Ends a fetch whose completion never came, so `isFetching` cannot stick.
    let fetchTimeout: TimeInterval
    var onStateChange: ((State) -> Void)? {
        didSet { onStateChange?(state) }
    }

    private(set) var isRunning = false
    private(set) var isFetching = false
    private(set) var nextFireDate: Date?
    private(set) var lastCompletionDate: Date?

    private let clock: AutoRefreshClock
    private let fetch: Fetch
    /// Bumped on every fetch and on stop; callbacks carrying an older value are ignored.
    private var generation = 0
    private var tickTimer: AutoRefreshCancellable?
    private var timeoutTimer: AutoRefreshCancellable?
    private var pendingCompletions: [@MainActor () -> Void] = []

    var state: State {
        State(isFetching: isFetching, nextFireDate: nextFireDate, interval: interval)
    }

    init(
        interval: TimeInterval,
        minimumManualGap: TimeInterval = 2,
        fetchTimeout: TimeInterval = 30,
        clock: AutoRefreshClock? = nil,
        fetch: @escaping Fetch
    ) {
        self.interval = interval
        self.minimumManualGap = minimumManualGap
        self.fetchTimeout = fetchTimeout
        self.clock = clock ?? SystemAutoRefreshClock()
        self.fetch = fetch
    }

    /// Starts (or restarts) the cycle with an immediate fetch.
    func start() {
        stop()
        isRunning = true
        performFetch()
    }

    /// Stops the cycle; an in-flight fetch is forgotten and its completion ignored.
    func stop() {
        generation += 1
        tickTimer?.cancel()
        tickTimer = nil
        timeoutTimer?.cancel()
        timeoutTimer = nil
        let wasActive = isRunning || isFetching || nextFireDate != nil
        isRunning = false
        isFetching = false
        nextFireDate = nil
        flushPendingCompletions()
        if wasActive { notify() }
    }

    /// Whether `requestRefresh` would fetch now. Callers that change the screen before fetching (a retry showing
    /// the skeleton) check this first.
    var acceptsManualRequest: Bool { acceptsManualRequest(ignoringGap: false) }

    /// `ignoringGap` skips the minimum gap for a retry right after a failure; an in-flight fetch still wins.
    func acceptsManualRequest(ignoringGap: Bool) -> Bool {
        guard isRunning, !isFetching else { return false }
        guard !ignoringGap, let lastCompletionDate else { return true }
        return clock.now.timeIntervalSince(lastCompletionDate) >= minimumManualGap
    }

    /// A manual refresh. Fetches now and restarts the countdown after it completes, or is ignored (see
    /// `acceptsManualRequest`). `completion` runs either way: on the next main-queue turn when ignored (a pull to
    /// refresh is not ended inside its own `.valueChanged`), after the fetch otherwise.
    @discardableResult
    func requestRefresh(ignoringGap: Bool = false, completion: (@MainActor () -> Void)? = nil) -> Bool {
        guard acceptsManualRequest(ignoringGap: ignoringGap) else {
            if let completion { DispatchQueue.main.async { MainActor.assumeIsolated { completion() } } }
            return false
        }
        if let completion { pendingCompletions.append(completion) }
        performFetch()
        return true
    }

    private func performFetch() {
        generation += 1
        let token = generation
        tickTimer?.cancel()
        tickTimer = nil
        timeoutTimer?.cancel()
        isFetching = true
        nextFireDate = nil
        timeoutTimer = clock.schedule(after: fetchTimeout) { [weak self] in self?.complete(token) }
        notify()
        fetch { [weak self] in self?.complete(token) }
    }

    private func complete(_ token: Int) {
        guard token == generation, isFetching else { return }
        timeoutTimer?.cancel()
        timeoutTimer = nil
        isFetching = false
        let now = clock.now
        lastCompletionDate = now
        if isRunning {
            nextFireDate = now.addingTimeInterval(interval)
            tickTimer = clock.schedule(after: interval) { [weak self] in
                guard let self, token == generation, isRunning else { return }
                performFetch()
            }
        }
        flushPendingCompletions()
        notify()
    }

    private func flushPendingCompletions() {
        let completions = pendingCompletions
        pendingCompletions.removeAll()
        completions.forEach { $0() }
    }

    private func notify() {
        onStateChange?(state)
    }
}
