//
//  Network.swift
//  hyuabot
//

import Apollo
import Foundation

final class Network: @unchecked Sendable {
    static let shared = Network()
    private(set) lazy var client = WatchRequestHeaders.makeApolloClient()
}
