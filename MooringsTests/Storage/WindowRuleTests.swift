import XCTest
@testable import Moorings

final class WindowRuleTests: XCTestCase {
    // MARK: - Codable Round-Trip Tests

    func test_windowRule_roundTrip_preservesAllFields() throws {
        let original = WindowRule(
            bundleIdentifier: "com.apple.Safari",
            matchTitleRegex: ".*GitHub.*",
            targetDisplayUUID: "UUID-EXTERNAL",
            position: CGPoint(x: 100.5, y: 200.5),
            size: CGSize(width: 1920, height: 1080),
            shouldBeRunning: true,
            launchIfMissing: true
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        XCTAssertEqual(decoded.bundleIdentifier, original.bundleIdentifier)
        XCTAssertEqual(decoded.matchTitleRegex, original.matchTitleRegex)
        XCTAssertEqual(decoded.targetDisplayUUID, original.targetDisplayUUID)
        XCTAssertEqual(decoded.positionX, original.positionX)
        XCTAssertEqual(decoded.positionY, original.positionY)
        XCTAssertEqual(decoded.width, original.width)
        XCTAssertEqual(decoded.height, original.height)
        XCTAssertEqual(decoded.shouldBeRunning, original.shouldBeRunning)
        XCTAssertEqual(decoded.launchIfMissing, original.launchIfMissing)
    }

    func test_windowRule_roundTrip_nullRegex() throws {
        let original = WindowRule(
            bundleIdentifier: "com.jetbrains.rider",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-MAIN",
            position: CGPoint.zero,
            size: CGSize(width: 3840, height: 2160),
            shouldBeRunning: false,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        XCTAssertEqual(decoded, original)
        XCTAssertNil(decoded.matchTitleRegex)
    }

    func test_windowRule_positionAccessor_mapsFromStoredFields() throws {
        let original = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-1",
            position: CGPoint(x: 123.45, y: 678.90),
            size: CGSize(width: 500, height: 400),
            shouldBeRunning: true,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        // Verify the convenience accessor works correctly
        let position = decoded.position
        XCTAssertEqual(position.x, 123.45)
        XCTAssertEqual(position.y, 678.90)
    }

    func test_windowRule_sizeAccessor_mapsFromStoredFields() throws {
        let original = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-1",
            position: CGPoint(x: 100, y: 200),
            size: CGSize(width: 1920, height: 1080),
            shouldBeRunning: true,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        // Verify the convenience accessor works correctly
        let size = decoded.size
        XCTAssertEqual(size.width, 1920)
        XCTAssertEqual(size.height, 1080)
    }

    func test_windowRule_storedAsDoubles_notCGTypes() throws {
        let rule = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-1",
            position: CGPoint(x: 10.5, y: 20.5),
            size: CGSize(width: 300.5, height: 400.5),
            shouldBeRunning: true,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(rule)
        let jsonString = try XCTUnwrap(String(data: encoded, encoding: .utf8))

        // Verify JSON uses positionX/positionY/width/height, not CGPoint/CGSize
        XCTAssertTrue(jsonString.contains("positionX"))
        XCTAssertTrue(jsonString.contains("positionY"))
        XCTAssertFalse(jsonString.contains("\"x\""))
        XCTAssertFalse(jsonString.contains("\"y\""))
    }

    func test_windowRule_distinctCoordinateValues_notSwapped() throws {
        // Use distinct values for x/y and width/height to verify they're in the right order
        let original = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-1",
            position: CGPoint(x: 1, y: 2), // Distinct values
            size: CGSize(width: 3, height: 4), // Distinct values
            shouldBeRunning: true,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        // Verify each field is correctly positioned
        XCTAssertEqual(decoded.positionX, 1)
        XCTAssertEqual(decoded.positionY, 2)
        XCTAssertEqual(decoded.width, 3)
        XCTAssertEqual(decoded.height, 4)

        // Verify accessors return correct values
        XCTAssertEqual(decoded.position.x, 1)
        XCTAssertEqual(decoded.position.y, 2)
        XCTAssertEqual(decoded.size.width, 3)
        XCTAssertEqual(decoded.size.height, 4)
    }

    func test_windowRule_roundTrip_zeroCoordinates() throws {
        let original = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-1",
            position: CGPoint.zero,
            size: CGSize.zero,
            shouldBeRunning: false,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        XCTAssertEqual(decoded.positionX, 0)
        XCTAssertEqual(decoded.positionY, 0)
        XCTAssertEqual(decoded.width, 0)
        XCTAssertEqual(decoded.height, 0)
        XCTAssertEqual(decoded, original)
    }

    func test_windowRule_roundTrip_negativeCoordinates() throws {
        let original = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-1",
            position: CGPoint(x: -100.5, y: -50.5),
            size: CGSize(width: 1920, height: 1080),
            shouldBeRunning: true,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        XCTAssertEqual(decoded.positionX, -100.5)
        XCTAssertEqual(decoded.positionY, -50.5)
        XCTAssertEqual(decoded, original)
    }

    func test_windowRule_roundTrip_largeCoordinates() throws {
        let original = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: nil,
            targetDisplayUUID: "UUID-1",
            position: CGPoint(x: 99999.999, y: 88888.888),
            size: CGSize(width: 77777.777, height: 66666.666),
            shouldBeRunning: true,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        XCTAssertEqual(decoded.positionX, 99999.999)
        XCTAssertEqual(decoded.positionY, 88888.888)
        XCTAssertEqual(decoded.width, 77777.777)
        XCTAssertEqual(decoded.height, 66666.666)
        XCTAssertEqual(decoded, original)
    }

    func test_windowRule_roundTrip_complexRegex() throws {
        let complexRegex = "^(Safari|Chrome|Firefox).*\\[.*\\d{4}.*\\]$"
        let original = WindowRule(
            bundleIdentifier: "com.test.app",
            matchTitleRegex: complexRegex,
            targetDisplayUUID: "UUID-COMPLEX",
            position: CGPoint(x: 50, y: 100),
            size: CGSize(width: 800, height: 600),
            shouldBeRunning: true,
            launchIfMissing: false
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        XCTAssertEqual(decoded.matchTitleRegex, complexRegex)
    }

    func test_windowRule_equality_afterRoundTrip() throws {
        let original = WindowRule(
            bundleIdentifier: "com.example.app",
            matchTitleRegex: "Test.*",
            targetDisplayUUID: "UUID-TEST",
            position: CGPoint(x: 10, y: 20),
            size: CGSize(width: 500, height: 600),
            shouldBeRunning: true,
            launchIfMissing: true
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WindowRule.self, from: encoded)

        XCTAssertEqual(decoded, original)
    }
}
