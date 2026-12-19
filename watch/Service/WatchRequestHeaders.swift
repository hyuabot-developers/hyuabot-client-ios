//
//  WatchRequestHeaders.swift
//  hyuabot
//

import Apollo
import ApolloAPI
import Foundation

/// Identifies watchOS requests to the backend. App Check is not available on watchOS, so the watch app and
/// its complications stay tokenless; the backend keeps supporting tokenless reads and analytics for them.
enum WatchRequestHeaders {
    static let graphQLURL = URL(string: "https://backend.hyuabot.app/graphql")!

    static func apply(to request: inout URLRequest) {
        request.setValue("watchos", forHTTPHeaderField: "X-App-Platform")
        request.setValue(
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            forHTTPHeaderField: "X-App-Version"
        )
    }

    /// An Apollo client for the backend's GraphQL endpoint that sends these headers.
    static func makeApolloClient() -> ApolloClient {
        let store = ApolloStore(cache: InMemoryNormalizedCache())
        let transport = RequestChainNetworkTransport(
            urlSession: URLSession(configuration: .default),
            interceptorProvider: HeadersInterceptorProvider(),
            store: store,
            endpointURL: graphQLURL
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
            WatchRequestHeaders.apply(to: &request)
            return try await next(request)
        }
    }
}
