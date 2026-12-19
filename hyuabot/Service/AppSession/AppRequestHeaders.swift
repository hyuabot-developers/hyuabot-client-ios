//
//  AppRequestHeaders.swift
//  hyuabot
//

import Apollo
import ApolloAPI
import Foundation

/// Adds the app platform and version to every backend request, and the app session token when one is
/// cached. A missing token never delays or fails a request: the backend does not require it yet.
enum AppRequestHeaders {
    static let baseURL = URL(string: "https://backend.hyuabot.app")!
    static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: "group.net.jaram.hyuabot")
    }

    /// Read by the widget extension as well (see `WidgetNetwork`).
    static let sessionStateKey = "appSession.state"

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
    }

    static func applyPlatformAndVersion(to request: inout URLRequest) {
        request.setValue("ios", forHTTPHeaderField: "X-App-Platform")
        request.setValue(appVersion, forHTTPHeaderField: "X-App-Version")
    }

    static func apply(to request: inout URLRequest) {
        applyPlatformAndVersion(to: &request)
        if let token = AppSessionManager.shared.currentToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
    }

    /// An Apollo client for the backend's GraphQL endpoint that sends these headers.
    static func makeApolloClient() -> ApolloClient {
        let store = ApolloStore(cache: InMemoryNormalizedCache())
        let transport = RequestChainNetworkTransport(
            urlSession: URLSession(configuration: .default),
            interceptorProvider: HeadersInterceptorProvider(),
            store: store,
            endpointURL: baseURL.appendingPathComponent("graphql")
        )
        return ApolloClient(networkTransport: transport, store: store)
    }

    private struct HeadersInterceptorProvider: InterceptorProvider {
        func httpInterceptors(for operation: some GraphQLOperation) -> [any HTTPInterceptor] {
            [HeadersInterceptor()] + DefaultInterceptorProvider.shared.httpInterceptors(for: operation)
        }
    }

    private struct HeadersInterceptor: HTTPInterceptor {
        func intercept(request: URLRequest, next: NextHTTPInterceptorFunction) async throws -> HTTPResponse {
            var request = request
            AppRequestHeaders.apply(to: &request)
            return try await next(request)
        }
    }
}
