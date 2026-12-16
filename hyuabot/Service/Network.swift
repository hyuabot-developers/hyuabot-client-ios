//
//  Network.swift
//  hyuabot
//

import Apollo
import Foundation

final class Network: @unchecked Sendable {
    static let shared = Network()
    private(set) lazy var client = ApolloClient(url: URL(string: "https://backend.hyuabot.app/graphql")!)

    /// For the realtime pages that poll every 10-20 s and always fetch `.networkOnly`. Nothing reads those results
    /// back from the cache, so skipping the write saves normalising each response into cache records (about as much
    /// work as parsing it) and keeps the in-memory store from holding a copy of every polled page.
    static let pollingConfiguration = RequestConfiguration(writeResultsToCache: false)
}
