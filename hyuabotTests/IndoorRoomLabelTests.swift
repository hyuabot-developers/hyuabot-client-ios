//
//  IndoorRoomLabelTests.swift
//  hyuabotTests
//

import CoreGraphics
@testable import hyuabot
import XCTest

/// The text written on a room of the floor plan, measured with a font whose every character is 10 pt wide and
/// 12 pt high at the normal size.
final class IndoorRoomLabelTests: XCTestCase {
    private func measure(_ text: String, _ scale: CGFloat) -> CGSize {
        CGSize(width: CGFloat(text.count) * 10 * scale, height: 12 * scale)
    }

    /// The box that leaves `width` × `height` inside the margins.
    private func label(_ name: String, number: String = "301", width: CGFloat, height: CGFloat) -> IndoorRoomLabel? {
        let margin = IndoorMapLogic.labelMargin * 2
        return IndoorMapLogic.roomLabel(
            name: name, number: number, box: CGSize(width: width + margin, height: height + margin), measure: measure
        )
    }

    func testANameThatFitsIsOneLine() {
        XCTAssertEqual(label("Lab one", width: 70, height: 12), IndoorRoomLabel(lines: ["Lab one"], fontScale: 1))
        XCTAssertEqual(label("  Lab one\n", width: 70, height: 12), IndoorRoomLabel(lines: ["Lab one"], fontScale: 1))
    }

    func testTheMarginCountsOnEverySide() {
        // 70 × 12 of text needs a box of 74 × 16.
        let fits = IndoorMapLogic.roomLabel(name: "Lab one", number: "", box: CGSize(width: 74, height: 16), measure: measure)
        XCTAssertEqual(fits?.lines, ["Lab one"])
        XCTAssertEqual(fits?.fontScale, 1)
        let narrow = IndoorMapLogic.roomLabel(name: "Labones", number: "", box: CGSize(width: 73, height: 16), measure: measure)
        XCTAssertEqual(narrow, IndoorRoomLabel(lines: ["Labones"], fontScale: 0.8))
        XCTAssertNil(IndoorMapLogic.roomLabel(name: "Labones", number: "", box: CGSize(width: 74, height: 12), measure: measure))
    }

    func testANameWrapsByWord() {
        XCTAssertEqual(label("Lab one two", width: 70, height: 24), IndoorRoomLabel(lines: ["Lab one", "two"], fontScale: 1))
        XCTAssertEqual(label("aaa bbb ccc", width: 30, height: 36), IndoorRoomLabel(lines: ["aaa", "bbb", "ccc"], fontScale: 1))
        XCTAssertEqual(label("a", width: 10, height: 12), IndoorRoomLabel(lines: ["a"], fontScale: 1))
        XCTAssertEqual(label("aa  bb\tcc dd", width: 50, height: 36), IndoorRoomLabel(lines: ["aa bb", "cc dd"], fontScale: 1))
    }

    func testAWordWiderThanTheBoxIsCutBetweenCharacters() {
        XCTAssertEqual(label("abcdefgh", width: 30, height: 36), IndoorRoomLabel(lines: ["abc", "def", "gh"], fontScale: 1))
        // The words after the long one go on after its last piece; the word before it keeps its own line.
        XCTAssertEqual(label("ab cdefgh i", width: 40, height: 36), IndoorRoomLabel(lines: ["ab", "cdef", "gh i"], fontScale: 1))
        XCTAssertEqual(label("교수연구실", width: 30, height: 24), IndoorRoomLabel(lines: ["교수연", "구실"], fontScale: 1))
    }

    func testNoLineIsASingleCharacter() {
        // The last piece of a cut word takes a character from the piece before it.
        XCTAssertEqual(label("abcdefg", width: 30, height: 36), IndoorRoomLabel(lines: ["abc", "de", "fg"], fontScale: 1))
        XCTAssertEqual(label("ab cdefg h", width: 40, height: 36), IndoorRoomLabel(lines: ["ab", "cde", "fg h"], fontScale: 1))
        XCTAssertEqual(label("컴퓨터네트워크연구실", width: 90, height: 24), IndoorRoomLabel(lines: ["컴퓨터네트워크연", "구실"], fontScale: 1))
        // A word of one character on a line of its own fails the step: here both sizes, so the number is drawn.
        XCTAssertEqual(label("Lab 2", number: "301", width: 30, height: 36), IndoorRoomLabel(lines: ["301"], fontScale: 1))
        // "abcde" would be "ab", "c", "de" at the normal size; at 80% it is "abc", "de".
        XCTAssertEqual(label("abcde", width: 24, height: 36), IndoorRoomLabel(lines: ["abc", "de"], fontScale: 0.8))
    }

    func testTheSmallerFontIsTriedNext() {
        // Four lines at the normal size, three at 80%: 8 pt a character, 9.6 pt a line.
        XCTAssertEqual(
            label("aaa bbb ccc ddd", width: 60, height: 36),
            IndoorRoomLabel(lines: ["aaa bbb", "ccc ddd"], fontScale: 0.8)
        )
        // Too high at the normal size, low enough at 80%.
        XCTAssertEqual(label("aaa bbb", width: 30, height: 20), IndoorRoomLabel(lines: ["aaa", "bbb"], fontScale: 0.8))
        XCTAssertEqual(label("Lab one", width: 56, height: 10), IndoorRoomLabel(lines: ["Lab one"], fontScale: 0.8))
    }

    func testTheNumberIsTriedAfterTheName() {
        // More than three lines at either size.
        XCTAssertEqual(
            label("aaaa bbbb cccc dddd eeee", number: "301", width: 30, height: 100), IndoorRoomLabel(lines: ["301"], fontScale: 1)
        )
        // One line of the name is too wide and a second is too high.
        XCTAssertEqual(label("Laboratory", number: "301", width: 30, height: 12), IndoorRoomLabel(lines: ["301"], fontScale: 1))
    }

    /// The number alone, in a box of exactly this size.
    private func number(_ number: String, width: CGFloat, height: CGFloat = 0) -> IndoorRoomLabel? {
        IndoorMapLogic.roomLabel(name: "", number: number, box: CGSize(width: width, height: height), measure: measure)
    }

    func testTheNumberOnlyHasToBeNoWiderThanTheBox() {
        // No margin: 30 pt of text in a box of 30.
        XCTAssertEqual(number("301", width: 30, height: 12), IndoorRoomLabel(lines: ["301"], fontScale: 1))
        // The height is not looked at.
        XCTAssertEqual(number("301", width: 30, height: 1), IndoorRoomLabel(lines: ["301"], fontScale: 1))
        XCTAssertEqual(number("301", width: 30), IndoorRoomLabel(lines: ["301"], fontScale: 1))
        // A name still needs the margin and the height: 30 × 12 of text does not go into 33 × 100 or 34 × 15.
        let narrow = IndoorMapLogic.roomLabel(name: "Lab", number: "301", box: CGSize(width: 33, height: 100), measure: measure)
        XCTAssertEqual(narrow, IndoorRoomLabel(lines: ["Lab"], fontScale: 0.8))
        let low = IndoorMapLogic.roomLabel(name: "Lab", number: "3015", box: CGSize(width: 34, height: 9), measure: measure)
        XCTAssertEqual(low, IndoorRoomLabel(lines: ["3015"], fontScale: 0.8))
    }

    func testTheNumberIsTriedAtTheSmallerFontToo() {
        // 30 pt at the normal size, 24 pt at 80%.
        XCTAssertEqual(number("301", width: 29.9), IndoorRoomLabel(lines: ["301"], fontScale: 0.8))
        XCTAssertEqual(number("301", width: 24), IndoorRoomLabel(lines: ["301"], fontScale: 0.8))
        // The number is never wrapped.
        XCTAssertEqual(label("Laboratory", number: "3015", width: 30, height: 12), IndoorRoomLabel(lines: ["3015"], fontScale: 0.8))
    }

    func testNothingIsDrawnWhenNothingFits() {
        XCTAssertNil(number("301", width: 23.9, height: 100))
        XCTAssertNil(IndoorMapLogic.roomLabel(name: "Laboratory", number: "301", box: CGSize(width: 23, height: 100), measure: measure))
        XCTAssertNil(IndoorMapLogic.roomLabel(name: "Lab", number: "301", box: .zero, measure: measure))
    }

    func testARoomWithoutANameShowsItsNumber() {
        XCTAssertEqual(label("", number: "301", width: 30, height: 12), IndoorRoomLabel(lines: ["301"], fontScale: 1))
        XCTAssertEqual(label("  \n", number: "301-1", width: 50, height: 12), IndoorRoomLabel(lines: ["301-1"], fontScale: 1))
        XCTAssertNil(number("301-1", width: 39, height: 36))
        XCTAssertNil(label("", number: "", width: 100, height: 100))
    }

    func testWrap() {
        func wrap(_ text: String, _ width: CGFloat) -> [String]? {
            IndoorMapLogic.wrap(text, width: width) { self.measure($0, 1) }
        }
        XCTAssertEqual(wrap("a b c", 100), ["a b c"])
        XCTAssertEqual(wrap("a b cd", 30), ["a b", "cd"])
        XCTAssertNil(wrap("a b c", 30))
        XCTAssertEqual(wrap("abcdefg", 30), ["abc", "de", "fg"])
        XCTAssertNil(wrap("abcde", 20))
        XCTAssertEqual(wrap("a", 10), ["a"])
        XCTAssertEqual(wrap("", 20), [])
        XCTAssertNil(wrap("a", 9))
        XCTAssertNil(wrap("ab", 10))
    }

    // MARK: Box

    private func polygon(_ corners: [(Int, Int)]) -> [IndoorPoint] {
        corners.map { IndoorPoint(x: $0.0, y: $0.1) }
    }

    private func box(_ polygon: [IndoorPoint], _ point: (Int, Int), others: [(Int, Int)] = []) -> CGSize {
        IndoorMapLogic.labelBox(
            polygon: polygon, point: IndoorPoint(x: point.0, y: point.1), others: others.map { IndoorPoint(x: $0.0, y: $0.1) }
        )
    }

    func testTheBoxOfARectangleWithACentredPointIsTheRectangle() {
        let rectangle = polygon([(10, 20), (110, 20), (110, 60), (10, 60)])
        XCTAssertEqual(box(rectangle, (60, 40)), CGSize(width: 100, height: 40))
    }

    func testAPointOffCentreHasTheNearerSideTwice() {
        let rectangle = polygon([(10, 20), (110, 20), (110, 60), (10, 60)])
        XCTAssertEqual(box(rectangle, (30, 50)), CGSize(width: 40, height: 20))
        XCTAssertEqual(box(rectangle, (100, 25)), CGSize(width: 20, height: 10))
        // On the outline there is no room at all.
        XCTAssertEqual(box(rectangle, (10, 40)), CGSize(width: 0, height: 40))
    }

    func testTheBoxOfAnLShapeStopsAtTheInnerCorner() {
        // A wide foot, 100 × 40, under a narrow leg, 40 × 60, on its left.
        let shape = polygon([(0, 0), (40, 0), (40, 60), (100, 60), (100, 100), (0, 100)])
        // In the leg: 40 wide, and from the top down to the bottom of the foot.
        XCTAssertEqual(box(shape, (20, 50)), CGSize(width: 40, height: 100))
        XCTAssertEqual(box(shape, (20, 30)), CGSize(width: 40, height: 60))
        // In the foot, right of the leg: the inner edge above is 20 away, the bottom 20.
        XCTAssertEqual(box(shape, (70, 80)), CGSize(width: 60, height: 40))
        // In the foot, under the leg: the full height of the shape is open above.
        XCTAssertEqual(box(shape, (30, 80)), CGSize(width: 60, height: 40))
        // The bounding box would have said 100 × 100 every time.
    }

    func testAPointOutsideTheShapeCountsToTheBoundingBox() {
        let shape = polygon([(0, 0), (40, 0), (40, 60), (100, 60), (100, 100), (0, 100)])
        // In the notch: the leg's edge is 30 to the left, nothing to the right, so the bounding box edge, 30.
        // Above there is nothing either, so 30 to the top of the bounding box; the foot is 30 below.
        XCTAssertEqual(box(shape, (70, 30)), CGSize(width: 60, height: 60))
        // Right of the bounding box: less than nothing counts as nothing.
        XCTAssertEqual(box(shape, (120, 80)).width, 0)
        XCTAssertEqual(box([], (5, 5)), .zero)
    }

    func testRoomsSideBySideInOneSpaceShareItsWidth() {
        let rectangle = polygon([(0, 0), (120, 0), (120, 40), (0, 40)])
        // Alone, the left room's box would be 60 wide; the neighbour 60 px to the right leaves it 60 too,
        // and one 40 px away leaves 40.
        XCTAssertEqual(box(rectangle, (30, 20), others: [(90, 20)]), CGSize(width: 60, height: 40))
        XCTAssertEqual(box(rectangle, (60, 20), others: [(20, 20), (100, 20)]), CGSize(width: 40, height: 40))
        XCTAssertEqual(box(rectangle, (20, 20), others: [(60, 20), (100, 20)]), CGSize(width: 40, height: 40))
    }

    func testRoomsOneAboveTheOtherShareTheHeight() {
        let rectangle = polygon([(0, 0), (60, 0), (60, 120), (0, 120)])
        XCTAssertEqual(box(rectangle, (30, 60), others: [(30, 90)]), CGSize(width: 60, height: 30))
        // More to the side than above: the width is shared, the height is not. Equal distances count as sideways.
        XCTAssertEqual(box(rectangle, (20, 60), others: [(40, 70)]), CGSize(width: 20, height: 120))
        XCTAssertEqual(box(rectangle, (20, 60), others: [(40, 80)]), CGSize(width: 20, height: 120))
        XCTAssertEqual(box(rectangle, (20, 60), others: [(40, 90)]), CGSize(width: 40, height: 30))
    }
}
