//
//  MenuPhotoLoader.swift
//  hyuabot
//

import ImageIO
import UIKit

/// Loads dish photos hosted by the university dining portal, downsampled to the size they are shown at.
/// A photo's URL never changes its content, so a stored copy is always reused. Only readable photos are stored:
/// a temporary error page must not hide a photo for good.
@MainActor
final class MenuPhotoLoader {
    static let shared = MenuPhotoLoader()

    private let session: URLSession
    private let files: URLCache
    private let images = NSCache<NSString, UIImage>()
    private var inFlight: [NSString: Task<UIImage?, Never>] = [:]

    init(
        configuration: URLSessionConfiguration = .default,
        files: URLCache = URLCache(memoryCapacity: 0, diskCapacity: 64 * 1024 * 1024, directory: nil)
    ) {
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(configuration: configuration)
        self.files = files
        images.totalCostLimit = 32 * 1024 * 1024
    }

    /// The photo if it is already decoded, so rebuilt cards show it without a flash.
    func cachedImage(for url: URL, maxPixel: Int) -> UIImage? {
        images.object(forKey: Self.key(url, maxPixel))
    }

    func image(for url: URL, maxPixel: Int) async -> UIImage? {
        let key = Self.key(url, maxPixel)
        if let image = images.object(forKey: key) {
            return image
        }
        if let task = inFlight[key] {
            return await task.value
        }
        let task = Task.detached(priority: .userInitiated) { [session, files] () -> UIImage? in
            let request = URLRequest(url: url)
            if let stored = files.cachedResponse(for: request), let image = Self.downsample(stored.data, maxPixel: maxPixel) {
                return image
            }
            guard let (data, response) = try? await session.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = Self.downsample(data, maxPixel: maxPixel) else { return nil }
            files.storeCachedResponse(CachedURLResponse(response: response, data: data), for: request)
            return image
        }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        if let image {
            let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
            images.setObject(image, forKey: key, cost: cost)
        }
        return image
    }

    /// Decodes straight to the target size; the portal serves some photos at over 1 MB.
    nonisolated static func downsample(_ data: Data, maxPixel: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as [CFString: Any] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options).map { UIImage(cgImage: $0) }
    }

    private static func key(_ url: URL, _ maxPixel: Int) -> NSString {
        "\(maxPixel)|\(url.absoluteString)" as NSString
    }
}
