import CoreGraphics
import XCTest
@testable import Moorings

final class HexColorTests: XCTestCase {
    private func components(_ hex: String, file: StaticString = #filePath, line: UInt = #line) -> [CGFloat]? {
        guard let color = HexColor.cgColor(from: hex) else { return nil }
        let srgb = color.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)
        return srgb?.components
    }

    private func assertComponents(_ hex: String, _ expected: [CGFloat], line: UInt = #line) {
        guard let actual = components(hex) else { return XCTFail("nil for \(hex)", line: line) }
        XCTAssertEqual(actual.count, 4, line: line)
        for (value, want) in zip(actual, expected) {
            XCTAssertEqual(value, want, accuracy: 0.01, line: line)
        }
    }

    func test_cgColor_hashPrefixedSixDigits_parsesOpaque() {
        assertComponents("#FF8000", [1, 128.0 / 255, 0, 1])
    }

    func test_cgColor_noHashPrefix_parses() {
        assertComponents("00FF00", [0, 1, 0, 1])
    }

    func test_cgColor_eightDigits_parsesAlpha() {
        assertComponents("#0000FF80", [0, 0, 1, 128.0 / 255])
    }

    func test_cgColor_lowercase_parses() {
        assertComponents("#ff0000", [1, 0, 0, 1])
    }

    func test_cgColor_wrongLength_returnsNil() {
        XCTAssertNil(HexColor.cgColor(from: "#FFF"))
        XCTAssertNil(HexColor.cgColor(from: "#FF00FF0"))
    }

    func test_cgColor_nonHexCharacters_returnsNil() {
        XCTAssertNil(HexColor.cgColor(from: "#GG0000"))
    }

    func test_cgColor_emptyString_returnsNil() {
        XCTAssertNil(HexColor.cgColor(from: ""))
    }
}
