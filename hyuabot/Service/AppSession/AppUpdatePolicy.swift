//
//  AppUpdatePolicy.swift
//  hyuabot
//

import Foundation

/// Asks the backend whether this version must update. Fails open: any error, a malformed response or a
/// missing store URL means "no update required", and the answer is never stored.
enum AppUpdatePolicy {
    /// Returns the store URL when this version is below the minimum, otherwise nil.
    static func requiredUpdateURL() async -> URL? {
        var request = URLRequest(url: AppRequestHeaders.baseURL.appendingPathComponent("api/v1/app/config"))
        request.timeoutInterval = 10
        AppRequestHeaders.apply(to: &request)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let status = (response as? HTTPURLResponse)?.statusCode, (200 ..< 300).contains(status),
              let config = try? JSONDecoder().decode(AppConfigResponse.self, from: data) else { return nil }
        return requiredUpdateURL(config: config.ios, currentVersion: AppRequestHeaders.appVersion)
    }

    static func requiredUpdateURL(config: PlatformConfig, currentVersion: String) -> URL? {
        guard let rawURL = config.updateUrl, !rawURL.isEmpty, let url = URL(string: rawURL),
              let minimum = config.minimumVersion,
              AppVersion.isBelow(currentVersion, minimum: minimum) else { return nil }
        return url
    }

    struct AppConfigResponse: Decodable {
        let ios: PlatformConfig
    }

    struct PlatformConfig: Decodable {
        let minimumVersion: String?
        let latestVersion: String?
        let updateUrl: String?
    }
}
