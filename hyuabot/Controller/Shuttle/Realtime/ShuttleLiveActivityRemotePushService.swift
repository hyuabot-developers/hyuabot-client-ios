//
//  ShuttleLiveActivityRemotePushService.swift
//  hyuabot
//

import CryptoKit
import Foundation
import OSLog

private let shuttleLiveActivityRemotePushServiceLogger = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "net.jaram.hyuabot",
    category: "ShuttleLiveActivityRemotePushService"
)

#if canImport(ActivityKit)
    @preconcurrency import ActivityKit

    @available(iOS 16.1, *)
    final class ShuttleLiveActivityRemotePushService: Sendable {
        static let shared = ShuttleLiveActivityRemotePushService()

        private let endpoint = URL(string: "https://backend.hyuabot.app/api/v1/live-activity/shuttle")!
        private static let serverKeySecretDefaultsKey = "shuttleLiveActivity.serverKeySecret"
        private init() {}

        /// The local activity key is built from stop, route and departure time, so it is shared by every
        /// device tracking the same departure. The server keys registrations by it, so a shared key let
        /// one device replace or delete another's registration. The server receives a key derived from a
        /// per-install random secret instead, which is unique per device and can be re-derived after relaunch.
        static func serverKey(for localKey: String, secret: String) -> String {
            SHA256.hash(data: Data("\(secret):\(localKey)".utf8))
                .map { String(format: "%02x", $0) }
                .joined()
        }

        private func serverKey(for localKey: String) -> String {
            let defaults = UserDefaults.standard
            let secret: String
            if let stored = defaults.string(forKey: Self.serverKeySecretDefaultsKey) {
                secret = stored
            } else {
                secret = UUID().uuidString
                defaults.set(secret, forKey: Self.serverKeySecretDefaultsKey)
            }
            return Self.serverKey(for: localKey, secret: secret)
        }

        func register(
            tokenData: Data,
            activity: Activity<ShuttleBoardingActivityAttributes>,
            state: ShuttleBoardingActivityAttributes.ContentState,
            createdAt: Date,
            expiresAt: Date
        ) async {
            let requestBody = ShuttleLiveActivityRegisterRequest(
                key: serverKey(for: activity.attributes.key),
                pushToken: tokenData.map { String(format: "%02x", $0) }.joined(),
                apnsEnvironment: apnsEnvironment,
                alarmKind: activity.attributes.alarmKind ?? "boarding",
                titleText: state.titleText,
                statusText: state.statusText,
                dynamicIslandStatusText: state.dynamicIslandStatusText,
                currentStopName: state.currentStopName,
                nextStopName: state.nextStopName,
                checkpointWaitingFormat: state.checkpointWaitingFormat,
                checkpointApproachingFormat: state.checkpointApproachingFormat,
                checkpointDepartedFormat: state.checkpointDepartedFormat,
                progressSegments: state.progressSegments,
                createdAt: createdAt,
                expiresAt: expiresAt,
                checkpoints: zip(activity.attributes.checkpointStopNames, activity.attributes.checkpointTimes).map {
                    ShuttleLiveActivityCheckpointRequest(name: $0.0, time: $0.1)
                }
            )

            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                var request = URLRequest(url: endpoint)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                AppRequestHeaders.apply(to: &request)
                request.httpBody = try encoder.encode(requestBody)
                let (_, response) = try await URLSession.shared.data(for: request)
                if let httpResponse = response as? HTTPURLResponse, !(200 ... 299).contains(httpResponse.statusCode) {
                    shuttleLiveActivityRemotePushServiceLogger.error(
                        "Failed to register shuttle Live Activity push token: \(httpResponse.statusCode, privacy: .public)"
                    )
                }
            } catch {
                shuttleLiveActivityRemotePushServiceLogger.error(
                    "Failed to register shuttle Live Activity push token: \(error, privacy: .public)"
                )
            }
        }

        func unregister(key: String) {
            let url = endpoint.appendingPathComponent(serverKey(for: key))
            var request = URLRequest(url: url)
            request.httpMethod = "DELETE"
            AppRequestHeaders.apply(to: &request)
            URLSession.shared.dataTask(with: request).resume()
        }
    }

    private struct ShuttleLiveActivityRegisterRequest: Encodable {
        let key: String
        let pushToken: String
        let apnsEnvironment: String
        let alarmKind: String
        let titleText: String
        let statusText: String
        let dynamicIslandStatusText: String
        let currentStopName: String
        let nextStopName: String
        let checkpointWaitingFormat: String
        let checkpointApproachingFormat: String
        let checkpointDepartedFormat: String
        let progressSegments: [Int]
        let createdAt: Date
        let expiresAt: Date
        let checkpoints: [ShuttleLiveActivityCheckpointRequest]
    }

    private struct ShuttleLiveActivityCheckpointRequest: Encodable {
        let name: String
        let time: Date
    }

    private var apnsEnvironment: String {
        #if DEBUG
            "development"
        #else
            "production"
        #endif
    }
#endif
