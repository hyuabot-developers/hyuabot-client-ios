//
//  AppSessionManager.swift
//  hyuabot
//

import FirebaseAppCheck
import FirebaseCore
import Foundation

/// iOS wiring for `AppSessionCore`: stores the session in the app group (so the widget can send it too),
/// gets limited-use App Check tokens from Firebase, and exchanges them at `POST /api/v1/app/session`.
/// The installation ID is the one inquiries, shuttle presence and cafeteria reports already share.
final class AppSessionManager: Sendable {
    static let shared = AppSessionManager()

    private let core = AppSessionCore(persistence: AppGroupSessionPersistence()) {
        try await AppSessionManager.obtainSession()
    }

    /// The cached app token if it is still valid; never blocks.
    func currentToken() -> String? {
        core.currentToken()
    }

    /// Renews the session in the background when due. Safe to call often; never throws.
    func refreshIfNeeded() {
        Task.detached(priority: .utility) { await self.core.refreshIfNeeded() }
    }

    private static func obtainSession() async throws -> IssuedAppSession {
        let appCheckToken = try await AppCheck.appCheck().limitedUseToken().token
        var request = URLRequest(url: AppRequestHeaders.baseURL.appendingPathComponent("api/v1/app/session"))
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        AppRequestHeaders.applyPlatformAndVersion(to: &request)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            SessionRequest(appCheckToken: appCheckToken, installationId: AnonymousInstallationID.value)
        )
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200 ..< 300).contains(status) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(SessionResponse.self, from: data)
        guard let expiresAt = parseInstant(decoded.expiresAt) else { throw URLError(.cannotParseResponse) }
        return IssuedAppSession(token: decoded.token, expiresAt: expiresAt)
    }

    /// Parses a Java `Instant.toString()` value, which may carry up to nine fractional digits.
    static func parseInstant(_ value: String) -> Date? {
        let withoutFraction = value.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
        return ISO8601DateFormatter().date(from: withoutFraction)
    }

    private struct SessionRequest: Encodable {
        let appCheckToken: String
        let installationId: String
    }

    private struct SessionResponse: Decodable {
        let token: String
        let expiresAt: String
    }
}

/// App Attest on devices; the debug provider in debug builds and on the simulator, which cannot attest.
/// The debug provider prints a debug secret on first launch that must be registered in the Firebase
/// console (App Check, Manage debug tokens). Never commit it: the repository is public.
final class HyuabotAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> (any AppCheckProvider)? {
        #if DEBUG || targetEnvironment(simulator)
            return AppCheckDebugProvider(app: app)
        #else
            return AppAttestProvider(app: app)
        #endif
    }
}

/// The anonymous installation ID the app already shares with inquiries, shuttle presence and cafeteria reports.
enum AnonymousInstallationID {
    static var value: String {
        let key = "shuttlePresence.anonymousInstallationId"
        if let stored = UserDefaults.standard.string(forKey: key) {
            return stored
        }
        let generated = UUID().uuidString.lowercased()
        UserDefaults.standard.set(generated, forKey: key)
        return generated
    }
}

/// Stored in the app group so the widget extension can attach the same token.
private struct AppGroupSessionPersistence: AppSessionPersistence {
    func load() -> AppSessionState {
        guard let data = AppRequestHeaders.sharedDefaults?.data(forKey: AppRequestHeaders.sessionStateKey),
              let state = try? JSONDecoder().decode(AppSessionState.self, from: data) else { return AppSessionState() }
        return state
    }

    func save(_ state: AppSessionState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        AppRequestHeaders.sharedDefaults?.set(data, forKey: AppRequestHeaders.sessionStateKey)
    }
}
