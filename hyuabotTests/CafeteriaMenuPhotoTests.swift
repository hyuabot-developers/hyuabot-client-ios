//
//  CafeteriaMenuPhotoTests.swift
//  hyuabotTests
//

import Api
@testable import hyuabot
import XCTest

final class CafeteriaMenuPhotoTests: XCTestCase {
    private let photo = "https://life.hanyang.ac.kr/uploads/facilities/menu_1.jpg"

    func testRowsCarryTheirOwnPhoto() {
        let source = CafeteriaSource(seq: 15, runningTimes: [], menus: [
            CafeteriaMenuSource(type: "중식", food: "돈카츠동, 쌀밥", price: "4,500", imageURL: photo),
            CafeteriaMenuSource(type: "중식", food: "잔치국수", price: "4,500")
        ])
        let rows = CafeteriaDisplayLogic.cards(from: [source], meal: .lunch, showsStatus: false, now: .now)[0].rows
        XCTAssertEqual(rows.map { $0.photoURL?.absoluteString }, [photo, nil])
    }

    func testOnlySecureAbsoluteURLsAreUsed() {
        XCTAssertEqual(CafeteriaDisplayLogic.photoURL(photo)?.absoluteString, photo)
        for text in [nil, "", "http://life.hanyang.ac.kr/a.jpg", "/uploads/a.jpg", "https://"] {
            XCTAssertNil(CafeteriaDisplayLogic.photoURL(text), text ?? "nil")
        }
    }

    func testMenusAreRefreshedAfterFiveMinutes() {
        let now = Foundation.Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(CafeteriaDisplayLogic.shouldRefreshMenus(checkedAt: nil, now: now))
        XCTAssertFalse(CafeteriaDisplayLogic.shouldRefreshMenus(checkedAt: now.addingTimeInterval(-299), now: now))
        XCTAssertTrue(CafeteriaDisplayLogic.shouldRefreshMenus(checkedAt: now.addingTimeInterval(-300), now: now))
        XCTAssertTrue(CafeteriaDisplayLogic.shouldRefreshMenus(checkedAt: now.addingTimeInterval(3600), now: now), "clock set back")
    }

    @MainActor
    func testPhotoAppearsOnlyOnRowsThatHaveOne() {
        func row(_ url: URL?) -> CafeteriaMenuRowModel {
            var row = CafeteriaMenuRowModel(tag: nil, main: "돈카츠동", sides: "쌀밥", price: "₩4,500")
            row.photoURL = url
            return row
        }
        let card = CafeteriaMenuCardView()
        // A file URL fails to load without touching the network.
        let url = URL(fileURLWithPath: "/missing.jpg")
        card.configure(CafeteriaCardModel(seq: 13, name: "식당", timeText: nil, status: nil, rows: [row(url), row(nil)]))
        let buttons = Self.descendants(of: card).compactMap { $0 as? CafeteriaMenuPhotoButton }
        XCTAssertEqual(buttons.count, 1)
        var opened: (URL, String)?
        card.onPhotoTap = { opened = ($0, $1) }
        buttons.first?.sendActions(for: .touchUpInside)
        XCTAssertEqual(opened?.0, url)
        XCTAssertEqual(opened?.1, "돈카츠동")
        let actionCounts = ["cafeteria.row.0", "cafeteria.row.1"].map { id in
            Self.descendants(of: card).first { $0.accessibilityIdentifier == id }?.accessibilityCustomActions?.count ?? 0
        }
        XCTAssertEqual(actionCounts, [1, 0])
    }

    @MainActor
    func testTallPhotoDoesNotStretchTheText() throws {
        var row = CafeteriaMenuRowModel(tag: nil, main: "돈카츠동", sides: "쌀밥", price: "₩4,500")
        row.photoURL = URL(fileURLWithPath: "/missing.jpg")
        let card = CafeteriaMenuCardView()
        card.configure(CafeteriaCardModel(seq: 13, name: "식당", timeText: nil, status: nil, rows: [row]))
        let height = UIView.layoutFittingCompressedSize.height
        let size = card.systemLayoutSizeFitting(
            CGSize(width: 358, height: height), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
        )
        card.frame = CGRect(origin: .zero, size: size)
        card.layoutIfNeeded()
        let main = try XCTUnwrap(Self.descendants(of: card).compactMap { $0 as? UILabel }.first { $0.text == "돈카츠동" })
        XCTAssertEqual(main.frame.height, main.intrinsicContentSize.height, accuracy: 1)
        let photo = try XCTUnwrap(Self.descendants(of: card).first { $0 is CafeteriaMenuPhotoButton })
        XCTAssertEqual(photo.frame.size, CGSize(width: 96, height: 72))
        XCTAssertEqual(photo.superview?.frame.height, 72, "the price sits beside the photo, so a short row is only as tall as it")
    }

    func testDownsamplingLimitsTheLongEdge() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let data = UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 500), format: format).jpegData(withCompressionQuality: 0.8) {
            UIColor.red.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 1000, height: 500))
        }
        let image = try XCTUnwrap(MenuPhotoLoader.downsample(data, maxPixel: 200))
        XCTAssertEqual(image.size, CGSize(width: 200, height: 100))
        XCTAssertNil(MenuPhotoLoader.downsample(Data("not an image".utf8), maxPixel: 200))
    }

    @MainActor
    func testOnlyReadablePhotosAreStored() async throws {
        let url = try XCTUnwrap(URL(string: photo))
        let files = URLCache(memoryCapacity: 4 * 1024 * 1024, diskCapacity: 0, directory: nil)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PhotoServerStub.self]
        let jpeg = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 30)).jpegData(withCompressionQuality: 0.8) {
            $0.fill(CGRect(x: 0, y: 0, width: 40, height: 30))
        }
        // A new loader each time has no decoded photo, like a new launch.
        func load() async -> UIImage? {
            await MenuPhotoLoader(configuration: configuration, files: files).image(for: url, maxPixel: 40)
        }
        for (status, body) in [(404, jpeg), (200, Data("maintenance".utf8))] {
            PhotoServerStub.reply = (status, body)
            let image = await load()
            XCTAssertNil(image)
            XCTAssertNil(files.cachedResponse(for: URLRequest(url: url)))
        }
        PhotoServerStub.reply = (200, jpeg)
        let recovered = await load()
        XCTAssertNotNil(recovered)
        PhotoServerStub.reply = (500, Data())
        let stored = await load()
        XCTAssertNotNil(stored, "a stored photo needs no server")
    }

    @MainActor
    private static func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}

private final class PhotoServerStub: URLProtocol {
    nonisolated(unsafe) static var reply: (status: Int, body: Data) = (200, Data())

    override static func canInit(with request: URLRequest) -> Bool {
        true
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: Self.reply.status, httpVersion: nil, headerFields: nil) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .allowed)
        client?.urlProtocol(self, didLoad: Self.reply.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
