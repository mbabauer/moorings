import XCTest
@testable import Moorings

final class DisplayConfigProfileTests: XCTestCase {
    // MARK: - Codable Round-Trip Tests

    func test_displayConfigProfile_roundTrip_empty() throws {
        let original = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "12345678-1234-1234-1234-123456789012")),
            name: "Empty Profile",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: []
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.name, original.name)
        XCTAssertEqual(decoded.signature.displays.count, 0)
        XCTAssertEqual(decoded.windowRules.count, 0)
    }

    func test_displayConfigProfile_roundTrip_withSingleDisplay() throws {
        let original = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "87654321-4321-4321-4321-210987654321")),
            name: "Single Display",
            signature: DisplayConfigurationSignature(
                displays: [
                    DisplaySignature(
                        uuidString: "UUID-MAIN",
                        vendorNumber: 4268,
                        modelNumber: 40961,
                        serialNumber: 0,
                        widthPx: 1920,
                        heightPx: 1080,
                        isMain: true,
                        localizedName: "Built-in Display"
                    ),
                ]
            ),
            windowRules: []
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.name, original.name)
        XCTAssertEqual(decoded.signature.displays.count, 1)
        XCTAssertEqual(decoded.signature.displays[0].uuidString, "UUID-MAIN")
    }

    func test_displayConfigProfile_roundTrip_withWindowRules() throws {
        let windowRules = developerSetupRules()

        let original = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "11111111-2222-3333-4444-555555555555")),
            name: "Developer Setup",
            signature: DisplayConfigurationSignature(
                displays: [
                    DisplaySignature(
                        uuidString: "UUID-MAIN",
                        vendorNumber: 4268,
                        modelNumber: 40961,
                        serialNumber: 0
                    ),
                    DisplaySignature(
                        uuidString: "UUID-EXTERNAL",
                        vendorNumber: 1552,
                        modelNumber: 21825,
                        serialNumber: 101
                    ),
                ]
            ),
            windowRules: windowRules
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.name, original.name)
        XCTAssertEqual(decoded.windowRules.count, 2)

        let rule1 = decoded.windowRules[0]
        XCTAssertEqual(rule1.bundleIdentifier, "com.apple.Safari")
        XCTAssertEqual(rule1.matchTitleRegex, ".*GitHub.*")
        XCTAssertEqual(rule1.launchIfMissing, true)

        let rule2 = decoded.windowRules[1]
        XCTAssertEqual(rule2.bundleIdentifier, "com.jetbrains.rider")
        XCTAssertNil(rule2.matchTitleRegex)
        XCTAssertEqual(rule2.launchIfMissing, false)
    }

    func test_displayConfigProfile_roundTrip_preservesSignatureStableID() throws {
        let displays = [
            DisplaySignature(uuidString: "UUID-A", vendorNumber: 100, modelNumber: 200, serialNumber: 300),
            DisplaySignature(uuidString: "UUID-B", vendorNumber: 111, modelNumber: 222, serialNumber: 333),
        ]

        let original = DisplayConfigProfile(
            id: UUID(),
            name: "Test Profile",
            signature: DisplayConfigurationSignature(displays: displays),
            windowRules: []
        )

        let originalStableID = original.signature.stableID

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

        XCTAssertEqual(decoded.signature.stableID, originalStableID)
    }

    func test_displayConfigProfile_roundTrip_multipleWindowRules() throws {
        var rules: [WindowRule] = []
        for index in 0..<5 {
            rules.append(
                WindowRule(
                    bundleIdentifier: "com.app.\(index)",
                    matchTitleRegex: index.isMultiple(of: 2) ? ".*\(index).*" : nil,
                    targetDisplayUUID: index.isMultiple(of: 2) ? "UUID-1" : "UUID-2",
                    position: CGPoint(x: Double(index * 10), y: Double(index * 20)),
                    size: CGSize(width: Double(100 + index * 50), height: Double(200 + index * 50)),
                    shouldBeRunning: index.isMultiple(of: 2),
                    launchIfMissing: index.isMultiple(of: 3)
                )
            )
        }

        let original = DisplayConfigProfile(
            id: UUID(),
            name: "Multi-App",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: rules
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

        XCTAssertEqual(decoded.windowRules.count, 5)

        for (index, rule) in decoded.windowRules.enumerated() {
            XCTAssertEqual(rule.bundleIdentifier, "com.app.\(index)")
            if index.isMultiple(of: 2) {
                XCTAssertEqual(rule.matchTitleRegex, ".*\(index).*")
            } else {
                XCTAssertNil(rule.matchTitleRegex)
            }
        }
    }

    func test_displayConfigProfile_equality_afterRoundTrip() throws {
        let original = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "99999999-9999-9999-9999-999999999999")),
            name: "Test",
            signature: DisplayConfigurationSignature(displays: []),
            windowRules: []
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

        XCTAssertEqual(decoded, original)
    }

    func test_displayConfigProfile_roundTrip_complexScenario() throws {
        let displays = professionalDisplays()
        let windowRules = professionalRules()

        let original = try DisplayConfigProfile(
            id: XCTUnwrap(UUID(uuidString: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")),
            name: "Professional Workstation",
            signature: DisplayConfigurationSignature(displays: displays),
            windowRules: windowRules
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.signature.displays.count, 3)
        XCTAssertEqual(decoded.windowRules.count, 3)
        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.name, original.name)
    }

    func test_displayConfigProfile_nameFieldPreserved() throws {
        let specialNames = [
            "Profile with spaces",
            "Profile-with-dashes",
            "Profile_with_underscores",
            "Profile.with.dots",
            "Profile(with)parens",
            "Profile[with]brackets",
            "Profile{with}braces",
            "Profile with émojis 🎯",
            "", // Empty name
        ]

        for name in specialNames {
            let original = DisplayConfigProfile(
                id: UUID(),
                name: name,
                signature: DisplayConfigurationSignature(displays: []),
                windowRules: []
            )

            let encoded = try JSONEncoder().encode(original)
            let decoded = try JSONDecoder().decode(DisplayConfigProfile.self, from: encoded)

            XCTAssertEqual(decoded.name, name, "Name '\(name)' should be preserved")
        }
    }
}

extension DisplayConfigProfileTests {
    private func developerSetupRules() -> [WindowRule] {
        [
            WindowRule(
                bundleIdentifier: "com.apple.Safari",
                matchTitleRegex: ".*GitHub.*",
                targetDisplayUUID: "UUID-EXTERNAL",
                position: CGPoint(x: 100.5, y: 200.5),
                size: CGSize(width: 1920, height: 1080),
                shouldBeRunning: true,
                launchIfMissing: true
            ),
            WindowRule(
                bundleIdentifier: "com.jetbrains.rider",
                matchTitleRegex: nil,
                targetDisplayUUID: "UUID-MAIN",
                position: CGPoint.zero,
                size: CGSize(width: 3840, height: 2160),
                shouldBeRunning: true,
                launchIfMissing: false
            ),
        ]
    }

    private func professionalDisplays() -> [DisplaySignature] {
        [
            DisplaySignature(
                uuidString: "550e8400-e29b-41d4-a716-446655440000",
                vendorNumber: 4268,
                modelNumber: 40961,
                serialNumber: 101,
                widthPx: 1920,
                heightPx: 1080,
                isMain: true,
                localizedName: "Built-in Display"
            ),
            DisplaySignature(
                uuidString: "550e8400-e29b-41d4-a716-446655440001",
                vendorNumber: 1552,
                modelNumber: 21825,
                serialNumber: 202,
                widthPx: 3840,
                heightPx: 2160,
                isMain: false,
                localizedName: "LG UltraFine"
            ),
            DisplaySignature(
                uuidString: "550e8400-e29b-41d4-a716-446655440002",
                vendorNumber: 1234,
                modelNumber: 5678,
                serialNumber: 303,
                widthPx: 2560,
                heightPx: 1440,
                isMain: false,
                localizedName: "Dell Monitor"
            ),
        ]
    }

    private func professionalRules() -> [WindowRule] {
        [
            WindowRule(
                bundleIdentifier: "com.apple.Safari",
                matchTitleRegex: ".*GitHub.*Pull Requests.*",
                targetDisplayUUID: "550e8400-e29b-41d4-a716-446655440001",
                position: CGPoint.zero,
                size: CGSize(width: 1920, height: 1080),
                shouldBeRunning: true,
                launchIfMissing: true
            ),
            WindowRule(
                bundleIdentifier: "com.jetbrains.rider",
                matchTitleRegex: nil,
                targetDisplayUUID: "550e8400-e29b-41d4-a716-446655440000",
                position: CGPoint(x: 1920, y: 0),
                size: CGSize(width: 1920, height: 1080),
                shouldBeRunning: true,
                launchIfMissing: false
            ),
            WindowRule(
                bundleIdentifier: "com.apple.mail",
                matchTitleRegex: ".*Inbox.*",
                targetDisplayUUID: "550e8400-e29b-41d4-a716-446655440002",
                position: CGPoint(x: 3840, y: 0),
                size: CGSize(width: 2560, height: 1440),
                shouldBeRunning: false,
                launchIfMissing: false
            ),
        ]
    }
}
