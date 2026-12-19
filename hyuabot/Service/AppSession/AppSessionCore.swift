//
//  AppSessionCore.swift
//  hyuabot
//

import Foundation

/// A stored app session token and the scheduling state around it.
struct AppSessionState: Codable, Equatable {
    var token: String?
    var expiresAt: Date = .distantPast
    /// When to start renewing: a random point some hours before expiry, so devices do not renew together.
    var renewAt: Date = .distantPast
    /// The earliest time the next attempt may run after a failure.
    var nextAttemptAt: Date = .distantPast
    var consecutiveFailures = 0
}

protocol AppSessionPersistence: Sendable {
    func load() -> AppSessionState
    func save(_ state: AppSessionState)
}

struct IssuedAppSession: Sendable {
    let token: String
    let expiresAt: Date
}

/// Keeps an app session token for the backend. The rules:
/// - Requests never wait for it: `currentToken()` only returns an already cached, unexpired token.
/// - `refreshIfNeeded()` runs in the background, one at a time, and only when renewal is due.
/// - Any failure (attestation, network, 4xx/5xx) backs off exponentially, persisted across launches,
///   so a device that cannot attest does not spend the shared App Attest budget.
final class AppSessionCore: @unchecked Sendable {
    static let expiryMargin: TimeInterval = 60
    private static let minRenewInterval: TimeInterval = 60 * 60
    private static let initialBackoff: TimeInterval = 5 * 60
    private static let maxBackoff: TimeInterval = 6 * 60 * 60

    private let persistence: any AppSessionPersistence
    private let now: @Sendable () -> Date
    private let randomFraction: @Sendable () -> Double
    private let obtainSession: @Sendable () async throws -> IssuedAppSession

    private let lock = NSLock()
    private var state: AppSessionState
    private var refreshTask: Task<Void, Never>?

    init(
        persistence: any AppSessionPersistence,
        now: @escaping @Sendable () -> Date = Date.init,
        randomFraction: @escaping @Sendable () -> Double = { Double.random(in: 0 ... 1) },
        obtainSession: @escaping @Sendable () async throws -> IssuedAppSession
    ) {
        self.persistence = persistence
        self.now = now
        self.randomFraction = randomFraction
        self.obtainSession = obtainSession
        state = persistence.load()
    }

    var currentState: AppSessionState {
        lock.withLock { state }
    }

    func currentToken() -> String? {
        let state = currentState
        guard let token = state.token, state.expiresAt.timeIntervalSince(now()) > Self.expiryMargin else { return nil }
        return token
    }

    func refreshIfNeeded() async {
        let task: Task<Void, Never>? = lock.withLock {
            if let refreshTask {
                return refreshTask
            }
            guard Self.isDue(state, at: now()) else { return nil }
            let task = Task { await self.performRefresh() }
            refreshTask = task
            return task
        }
        await task?.value
    }

    private func performRefresh() async {
        let result: Result<IssuedAppSession, Error>
        do {
            result = try await .success(obtainSession())
        } catch {
            result = .failure(error)
        }
        let time = now()
        lock.withLock {
            switch result {
            case let .success(session):
                let lifetime = max(session.expiresAt.timeIntervalSince(time), 0)
                // Renew between 25% and 50% of the lifetime before expiry (6-12 hours for a 24-hour token).
                let lead = lifetime * (0.25 + 0.25 * randomFraction())
                state = AppSessionState(
                    token: session.token,
                    expiresAt: session.expiresAt,
                    renewAt: session.expiresAt.addingTimeInterval(-lead),
                    // A device clock far off the server's could make renewal due at once; never attest more
                    // than once an hour.
                    nextAttemptAt: time.addingTimeInterval(Self.minRenewInterval)
                )
            case .failure:
                state.consecutiveFailures += 1
                state.nextAttemptAt = time.addingTimeInterval(Self.backoff(failures: state.consecutiveFailures))
            }
            persistence.save(state)
            refreshTask = nil
        }
    }

    private static func isDue(_ state: AppSessionState, at time: Date) -> Bool {
        time >= state.nextAttemptAt && (state.token == nil || time >= state.renewAt)
    }

    static func backoff(failures: Int) -> TimeInterval {
        let doublings = min(max(failures - 1, 0), 20)
        return min(initialBackoff * pow(2, Double(doublings)), maxBackoff)
    }
}

/// Compares the apps' `YY.MM.DD` versions component by component, as numbers.
enum AppVersion {
    static func isBelow(_ current: String, minimum: String) -> Bool {
        guard let currentParts = parse(current), let minimumParts = parse(minimum) else { return false }
        for index in 0 ..< max(currentParts.count, minimumParts.count) {
            let lhs = index < currentParts.count ? currentParts[index] : 0
            let rhs = index < minimumParts.count ? minimumParts[index] : 0
            if lhs != rhs {
                return lhs < rhs
            }
        }
        return false
    }

    private static func parse(_ version: String) -> [Int]? {
        let parts = version.trimmingCharacters(in: .whitespaces).split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        return numbers.count == parts.count && !numbers.isEmpty ? numbers : nil
    }
}
