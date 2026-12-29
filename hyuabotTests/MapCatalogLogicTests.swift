//
//  MapCatalogLogicTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

/// Floors, local search and recents against the real catalog (46 buildings, 2,256 rooms) in
/// `MapBuildingCatalogFixture.json`.
final class MapCatalogLogicTests: XCTestCase {
    private struct FixtureRoom: Decodable {
        let name: String
        let number: String
    }

    private struct FixtureBuilding: Decodable {
        let seq: String?
        let name: String
        let latitude: Double
        let longitude: Double
        let url: String?
        let rooms: [FixtureRoom]
    }

    private static let catalog: [MapCatalogBuilding] = {
        guard let url = Bundle(for: MapCatalogLogicTests.self).url(forResource: "MapBuildingCatalogFixture", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let buildings = try? JSONDecoder().decode([FixtureBuilding].self, from: data) else { return [] }
        return MapCatalogLogic.prepared(buildings.map { building in
            MapCatalogBuilding(
                seq: building.seq, name: building.name, latitude: building.latitude, longitude: building.longitude, url: building.url,
                rooms: building.rooms.map { MapCatalogRoom(name: $0.name, number: $0.number) }
            )
        })
    }()

    private var catalog: [MapCatalogBuilding] { Self.catalog }

    private func building(_ name: String) throws -> MapCatalogBuilding {
        try XCTUnwrap(MapCatalogLogic.building(named: name, in: catalog))
    }

    private func search(_ keyword: String) -> MapCatalogSearchResult {
        MapCatalogLogic.search(keyword, in: catalog)
    }

    private func pairs(_ result: MapCatalogSearchResult) -> [String] {
        result.rooms.map { "\($0.building.name) \($0.room.number)" }
    }

    func testFixtureLoads() {
        XCTAssertEqual(catalog.count, 46)
        XCTAssertEqual(catalog.reduce(0) { $0 + $1.rooms.count }, 2256)
    }

    // MARK: Floors

    func testFloorFromRoomNumber() {
        XCTAssertEqual(MapCatalogLogic.floor("B01"), .basement)
        XCTAssertEqual(MapCatalogLogic.floor("B01-1"), .basement)
        XCTAssertEqual(MapCatalogLogic.floor("b12-10"), .basement)
        XCTAssertEqual(MapCatalogLogic.floor("301"), .level(3))
        XCTAssertEqual(MapCatalogLogic.floor("301-1"), .level(3))
        XCTAssertEqual(MapCatalogLogic.floor("103-2"), .level(1))
        XCTAssertEqual(MapCatalogLogic.floor("101~105"), .level(1))
        XCTAssertEqual(MapCatalogLogic.floor("402 ~ 449"), .level(4))
        XCTAssertEqual(MapCatalogLogic.floor(" 510 "), .level(5))
        XCTAssertEqual(MapCatalogLogic.floor("M01"), .mezzanine)
        XCTAssertEqual(MapCatalogLogic.floor("m02-1"), .mezzanine)
        for other in ["01~22", "51~72", "47-1", "", "  ", "M", "MA1", "1234", "12", "001", "가101"] {
            XCTAssertEqual(MapCatalogLogic.floor(other), .other, other)
        }
        XCTAssertEqual(
            [MapFloor.other, .mezzanine, .level(2), .basement, .level(1)].sorted { $0.sortOrder < $1.sortOrder },
            [.basement, .level(1), .level(2), .mezzanine, .other]
        )
    }

    func testFloorClassifiesRealCatalog() {
        let floors = catalog.flatMap { building in building.rooms.map { (building.name, $0.number, MapCatalogLogic.floor($0.number)) } }
        let others = floors.filter { $0.2 == .other }.map { "\($0.0) \($0.1)" }
        XCTAssertEqual(others, ["창의인재관 01~22", "창의인재관 51~72", "행복관 01~12", "행복관 56~75"])
        XCTAssertEqual(floors.count - others.count, 2252)
        XCTAssertEqual(floors.filter { $0.2 == .basement }.count, 137)
        XCTAssertEqual(floors.filter { $0.2 == .mezzanine }.count, 9)
        XCTAssertEqual(floors.filter { $0.2 == .level(3) }.count, 460)
    }

    func testFloorsGroupAndSortRooms() throws {
        let sections = MapCatalogLogic.floors(try building("제5공학관"))
        XCTAssertEqual(sections.map(\.floor), [.basement, .level(1), .level(2), .level(3), .level(4), .level(5)])
        XCTAssertEqual(sections.map(\.rooms.count), [31, 32, 35, 35, 32, 37])
        XCTAssertEqual(MapCatalogLogic.floors(try building("창의인재관")).map(\.floor), [.basement, .level(1), .level(2), .other])
        XCTAssertEqual(MapCatalogLogic.floors(try building("컨퍼런스홀")).map(\.floor).suffix(1), [.mezzanine])
        XCTAssertEqual(MapCatalogLogic.floors(try building("BMR센터")), [])

        let numbers = ["102", "101-1", "B02", "101", "101~105", "B01-1", "B01", "1001", "201"]
        let mixed = MapCatalogBuilding(
            seq: nil, name: "x", latitude: 0, longitude: 0, url: nil, rooms: numbers.map { MapCatalogRoom(name: "", number: $0) }
        )
        let sorted = MapCatalogLogic.floors(mixed)
        XCTAssertEqual(sorted.map(\.floor), [.basement, .level(1), .level(2), .other])
        XCTAssertEqual(sorted[0].rooms.map(\.number), ["B01", "B01-1", "B02"])
        XCTAssertEqual(sorted[1].rooms.map(\.number), ["101", "101-1", "101~105", "102"])
        XCTAssertTrue(MapCatalogLogic.numberPrecedes("99", "101"))
        XCTAssertFalse(MapCatalogLogic.numberPrecedes("101", "101"))
    }

    func testInitialFloorAndLabels() throws {
        let sections = MapCatalogLogic.floors(try building("제5공학관"))
        XCTAssertEqual(MapCatalogLogic.initialFloor(sections, roomNumber: nil), .level(1))
        XCTAssertEqual(MapCatalogLogic.initialFloor(sections, roomNumber: "304"), .level(3))
        XCTAssertEqual(MapCatalogLogic.initialFloor(sections, roomNumber: "B01"), .basement)
        // A floor the building does not have falls back to floor 1.
        XCTAssertEqual(MapCatalogLogic.initialFloor(sections, roomNumber: "901"), .level(1))
        let noFirst = [MapFloorSection(floor: .basement, rooms: []), MapFloorSection(floor: .level(2), rooms: [])]
        XCTAssertEqual(MapCatalogLogic.initialFloor(noFirst, roomNumber: nil), .basement)
        XCTAssertNil(MapCatalogLogic.initialFloor([], roomNumber: nil))
        XCTAssertEqual(MapCatalogLogic.floorLabel(.basement), "지하 1층")
        XCTAssertEqual(MapCatalogLogic.floorLabel(.level(3)), "3층")
        XCTAssertEqual(MapCatalogLogic.floorLabel(.mezzanine), "M층")
        XCTAssertEqual(MapCatalogLogic.floorLabel(.other), "기타")
    }

    // MARK: Search

    func testAPreparedCatalogKeepsRoomsInNumberOrder() {
        let rooms = ["301", "B01", "102", "101"].map { MapCatalogRoom(name: "", number: $0) }
        let building = MapCatalogBuilding(seq: "1", name: "A", latitude: 0, longitude: 0, url: nil, rooms: rooms)
        let prepared = MapCatalogLogic.prepared([building])
        XCTAssertEqual(prepared.count, 1)
        XCTAssertEqual(prepared[0].rooms.map(\.number), MapCatalogLogic.floors(building).flatMap { $0.rooms.map(\.number) })
        XCTAssertEqual(prepared[0].key, "1")
        XCTAssertEqual(MapCatalogLogic.prepared(prepared), prepared)
    }

    func testSearchByNumber() {
        let result = search("301")
        XCTAssertEqual(result.buildings, [])
        XCTAssertEqual(result.roomTotal, 27)
        XCTAssertEqual(Array(pairs(result).prefix(3)), ["융합교육관 301", "본관 301", "제4공학관 301"])
        // 25 exact matches come before the two prefix matches.
        XCTAssertTrue(result.rooms.prefix(25).allSatisfy { $0.room.number == "301" })
        XCTAssertEqual(pairs(result).last, "맞춤의약연구원(HY-IPT) 301~304")
        XCTAssertEqual(search("301호"), result)
        XCTAssertEqual(search("  301 "), result)
    }

    func testSearchByBuildingAndRoom() {
        for keyword in ["제5공학관 301", "제5공학관301", "5공학관 301호", "제5공학관  301호"] {
            let result = search(keyword)
            XCTAssertEqual(pairs(result), ["제5공학관 301"], keyword)
            XCTAssertEqual(result.rooms.first?.room.name, "교수연구실 18", keyword)
            XCTAssertEqual(result.buildings, [], keyword)
        }
        XCTAssertEqual(pairs(search("5공학관 예비실")), ["제5공학관 324", "제5공학관 414", "제5공학관 506", "제5공학관 529"])
        // A building name alone is a building result, not all of its rooms.
        let named = search("제5공학관")
        XCTAssertEqual(named.buildings.map(\.name), ["제5공학관"])
        XCTAssertEqual(named.roomTotal, 0)
        XCTAssertEqual(search("제 5 공학관").buildings.map(\.name), ["제5공학관"])
    }

    func testSearchByName() {
        let result = search("예비실")
        XCTAssertEqual(result.roomTotal, 40)
        XCTAssertEqual(result.rooms.count, 40)
        XCTAssertEqual(Array(pairs(result).prefix(2)), ["제5공학관 324", "제5공학관 414"])
        XCTAssertEqual(pairs(result).last, "제3공학관 504")
        let engineering = search("공학")
        XCTAssertEqual(engineering.buildings.map(\.name), ["제4공학관", "제5공학관", "제2공학관", "제1공학관", "제3공학관"])
        XCTAssertEqual(engineering.roomTotal, 79)
    }

    func testSearchIsCaseInsensitive() {
        let result = search("b01")
        XCTAssertEqual(result.roomTotal, 10)
        XCTAssertEqual(Array(pairs(result).prefix(2)), ["제4공학관 B01", "제5공학관 B01"])
        XCTAssertTrue(result.rooms.prefix(7).allSatisfy { $0.room.number == "B01" })
        XCTAssertEqual(pairs(result).last, "제3공학관 B01-3")
        XCTAssertEqual(search("B01"), result)
        XCTAssertEqual(pairs(search("m01")).first, "컨퍼런스홀 M01")
        XCTAssertEqual(search("m01").roomTotal, 5)
        XCTAssertEqual(search("bmr").buildings.map(\.name), ["BMR센터"])
    }

    func testSearchCapsRoomsAndKeepsTotal() {
        let prefix = search("30")
        // 226 by number, and 5 whose name carries the digits ("교수연구실 30").
        XCTAssertEqual(prefix.roomTotal, 231)
        XCTAssertEqual(prefix.rooms.count, 200)
        let digit = search("3")
        XCTAssertEqual(digit.buildings.map(\.name), ["제3공학관"])
        XCTAssertEqual(digit.roomTotal, 592)
        XCTAssertEqual(digit.rooms.count, MapCatalogLogic.roomLimit)
        XCTAssertEqual(Set(pairs(digit)).count, 200)
    }

    func testSearchEmptyKeyword() {
        XCTAssertEqual(search(""), MapCatalogSearchResult(buildings: [], rooms: [], roomTotal: 0))
        XCTAssertEqual(search("   "), MapCatalogSearchResult(buildings: [], rooms: [], roomTotal: 0))
        XCTAssertEqual(MapCatalogLogic.normalized("  제5공학관   301호 "), "제5공학관 301호")
        XCTAssertEqual(MapCatalogLogic.numberQuery("301호"), "301")
        XCTAssertEqual(MapCatalogLogic.numberQuery("b01-1"), "b01-1")
        XCTAssertNil(MapCatalogLogic.numberQuery("호"))
        XCTAssertNil(MapCatalogLogic.numberQuery("301호호"))
        XCTAssertNil(MapCatalogLogic.numberQuery("예비실"))
    }

    // MARK: Catalog

    func testBuildingKeyAndRefresh() {
        let named = MapCatalogBuilding(seq: " ", name: "본관", latitude: 0, longitude: 0, url: nil, rooms: [])
        XCTAssertEqual(named.key, "본관")
        XCTAssertEqual(MapCatalogBuilding(seq: nil, name: "본관", latitude: 0, longitude: 0, url: nil, rooms: []).key, "본관")
        XCTAssertEqual(MapCatalogLogic.building(key: "305", in: catalog)?.name, "제5공학관")
        XCTAssertEqual(Set(catalog.map(\.key)).count, 46)

        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(MapCatalogLogic.needsRefresh(loadedAt: nil, now: now))
        XCTAssertFalse(MapCatalogLogic.needsRefresh(loadedAt: now.addingTimeInterval(-86_399), now: now))
        XCTAssertTrue(MapCatalogLogic.needsRefresh(loadedAt: now.addingTimeInterval(-86_400), now: now))
    }

    func testPanelActions() throws {
        let rooms = try building("제5공학관")
        let noInfo = try building("BMR센터")
        let guideOnly = try building("인재관")
        let actions = catalog.map { MapCatalogLogic.panelActions(catalogLoaded: true, building: $0, fallbackGuide: false) }
        XCTAssertEqual(actions.filter(\.showsNoInfo).count, 14)
        XCTAssertEqual(
            MapCatalogLogic.panelActions(catalogLoaded: true, building: rooms, fallbackGuide: false),
            MapPanelActions(showsRooms: true, roomsEnabled: true, showsGuide: true, guideEnabled: true, showsNoInfo: false)
        )
        XCTAssertEqual(
            MapCatalogLogic.panelActions(catalogLoaded: true, building: guideOnly, fallbackGuide: false),
            MapPanelActions(showsRooms: true, roomsEnabled: false, showsGuide: true, guideEnabled: true, showsNoInfo: false)
        )
        XCTAssertEqual(
            MapCatalogLogic.panelActions(catalogLoaded: true, building: noInfo, fallbackGuide: false),
            MapPanelActions(showsRooms: false, roomsEnabled: false, showsGuide: false, guideEnabled: false, showsNoInfo: true)
        )
        // The region lookup's guide still counts for a catalog building without a link.
        XCTAssertTrue(MapCatalogLogic.panelActions(catalogLoaded: true, building: noInfo, fallbackGuide: true).guideEnabled)
        XCTAssertEqual(
            MapCatalogLogic.panelActions(catalogLoaded: true, building: nil, fallbackGuide: true),
            MapPanelActions(showsRooms: false, roomsEnabled: false, showsGuide: true, guideEnabled: true, showsNoInfo: false)
        )
        XCTAssertEqual(
            MapCatalogLogic.panelActions(catalogLoaded: false, building: nil, fallbackGuide: false),
            MapPanelActions(showsRooms: true, roomsEnabled: false, showsGuide: true, guideEnabled: false, showsNoInfo: false)
        )
    }

    // MARK: Recents

    func testRecentsKeepLatestTenWithoutDuplicates() {
        var recents: [MapRecent] = []
        for index in 0..<12 { recents = MapCatalogLogic.recents(recents, adding: .room(key: "305", number: "\(300 + index)")) }
        XCTAssertEqual(recents.count, 10)
        XCTAssertEqual(recents.first, .room(key: "305", number: "311"))
        XCTAssertEqual(recents.last, .room(key: "305", number: "302"))
        recents = MapCatalogLogic.recents(recents, adding: .room(key: "305", number: "305"))
        XCTAssertEqual(recents.count, 10)
        XCTAssertEqual(recents.first, .room(key: "305", number: "305"))
        XCTAssertEqual(recents.filter { $0 == .room(key: "305", number: "305") }.count, 1)
        recents = MapCatalogLogic.recents(recents, adding: .building(key: "305"))
        XCTAssertEqual(Array(recents.prefix(2)), [.building(key: "305"), .room(key: "305", number: "305")])
    }

    func testRecentsResolveAgainstCatalogAndDropMissing() {
        let stored: [MapRecent] = [
            .room(key: "305", number: "301"), .building(key: "999"), .building(key: "303"), .room(key: "305", number: "999"),
            .room(key: "000", number: "301")
        ]
        let resolved = MapCatalogLogic.resolve(stored, in: catalog)
        XCTAssertEqual(resolved.count, 2)
        guard case .room(let match) = resolved[0], case .building(let building) = resolved[1] else { return XCTFail("order kept") }
        XCTAssertEqual(match.building.name, "제5공학관")
        XCTAssertEqual(match.room.name, "교수연구실 18")
        XCTAssertEqual(building.name, "제3공학관")
        XCTAssertEqual(MapCatalogLogic.resolve(stored, in: []), [])
    }

    func testRecentStorePersists() throws {
        let suite = "MapCatalogLogicTests.recents"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MapRecentStore(defaults: defaults)
        XCTAssertEqual(store.recents, [])
        store.add(.building(key: "305"))
        store.add(.room(key: "305", number: "301"))
        store.add(.building(key: "305"))
        XCTAssertEqual(MapRecentStore(defaults: defaults).recents, [.building(key: "305"), .room(key: "305", number: "301")])
        store.clear()
        XCTAssertEqual(store.recents, [])
    }
}
