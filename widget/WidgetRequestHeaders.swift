//
//  WidgetRequestHeaders.swift
//  hyuabot
//

import Apollo
import ApolloAPI
import Foundation

/// Sends the same platform, version and (when the app has one) app session token as the app. The widget has
/// no Firebase: it only reads the token the app stored in the app group and never fetches one itself.
enum WidgetRequestHeaders {
    private static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: "group.net.jaram.hyuabot")
    }

    /// Written by the app's `AppSessionManager`.
    private static let sessionStateKey = "appSession.state"
    private static let expiryMargin: TimeInterval = 60

    static func apply(to request: inout URLRequest) {
        request.setValue("ios", forHTTPHeaderField: "X-App-Platform")
        request.setValue(
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            forHTTPHeaderField: "X-App-Version"
        )
        if let token = cachedToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
    }

    private static func cachedToken() -> String? {
        guard let data = sharedDefaults?.data(forKey: sessionStateKey),
              let state = try? JSONDecoder().decode(StoredSession.self, from: data),
              let token = state.token,
              state.expiresAt.timeIntervalSinceNow > expiryMargin else { return nil }
        return token
    }

    private struct StoredSession: Decodable {
        let token: String?
        let expiresAt: Date
    }

    struct InterceptorProvider: Apollo.InterceptorProvider {
        func httpInterceptors(for operation: some GraphQLOperation) -> [any HTTPInterceptor] {
            [HeadersInterceptor()] + DefaultInterceptorProvider.shared.httpInterceptors(for: operation)
        }
    }

    private struct HeadersInterceptor: HTTPInterceptor {
        func intercept(request: URLRequest, next: NextHTTPInterceptorFunction) async throws -> HTTPResponse {
            var request = request
            WidgetRequestHeaders.apply(to: &request)
            return try await next(request)
        }
    }
}
