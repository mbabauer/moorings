import CoreGraphics
import XCTest
@testable import Moorings

final class CGWindowStackReaderTests: XCTestCase {
    private func info(
        number: Any? = 1,
        pid: Any? = 100,
        layer: Any? = 0,
        alpha: Any? = 1.0,
        bounds: Any? = ["X": 10, "Y": 20, "Width": 300, "Height": 200] as [String: Any]
    ) -> [String: Any] {
        var dict: [String: Any] = [:]
        dict[kCGWindowNumber as String] = number
        dict[kCGWindowOwnerPID as String] = pid
        dict[kCGWindowLayer as String] = layer
        dict[kCGWindowAlpha as String] = alpha
        dict[kCGWindowBounds as String] = bounds
        return dict
    }

    func test_entries_validInfo_parsesAllFields() {
        let result = CGWindowStackReader.entries(from: [info(number: 7, pid: 42, layer: 3)])
        XCTAssertEqual(result, [
            WindowStackEntry(
                windowNumber: 7,
                ownerProcessIdentifier: 42,
                layer: 3,
                alpha: 1,
                bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
            ),
        ])
    }

    func test_entries_preservesInputOrder() {
        let result = CGWindowStackReader.entries(from: [info(number: 3), info(number: 1), info(number: 2)])
        XCTAssertEqual(result.map(\.windowNumber), [3, 1, 2])
    }

    func test_entries_missingKeys_skipsOnlyThoseEntries() {
        let result = CGWindowStackReader.entries(from: [
            info(number: nil),
            info(number: 2),
            info(pid: nil),
            info(layer: nil),
            info(bounds: nil),
            info(number: 6),
        ])
        XCTAssertEqual(result.map(\.windowNumber), [2, 6])
    }

    func test_entries_badBoundsDictionary_skipsEntry() {
        let result = CGWindowStackReader.entries(from: [
            info(number: 1, bounds: ["X": 1] as [String: Any]),
            info(number: 2, bounds: "nope"),
            info(number: 3),
        ])
        XCTAssertEqual(result.map(\.windowNumber), [3])
    }

    func test_entries_wrongValueTypes_skipsEntry() {
        let result = CGWindowStackReader.entries(from: [info(number: "x"), info(pid: "y"), info(layer: "z")])
        XCTAssertEqual(result, [])
    }

    func test_entries_invisibleWindow_isDropped() {
        let result = CGWindowStackReader.entries(from: [
            info(number: 1, alpha: 0.0),
            info(number: 2, alpha: 0.01),
            info(number: 3, alpha: 0.5),
        ])
        XCTAssertEqual(result.map(\.windowNumber), [3])
    }

    func test_entries_missingAlpha_treatedAsOpaque() {
        let result = CGWindowStackReader.entries(from: [info(number: 1, alpha: nil)])
        XCTAssertEqual(result.map(\.windowNumber), [1])
        XCTAssertEqual(result.first?.alpha, 1)
    }

    func test_entries_emptyList_returnsEmpty() {
        XCTAssertEqual(CGWindowStackReader.entries(from: []), [])
    }
}
