import XCTest
@testable import Moorings

final class ProfileMatcherAmbiguityTests: ProfileMatcherTestCase {
    // MARK: - No Match Tests

    func test_noMatch_emptyProfileList() {
        let display = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let signature = DisplayConfigurationSignature(displays: [display])

        let result = matcher.match(signature: signature, against: [])

        XCTAssertEqual(result, .noMatch)
    }

    func test_noMatch_noProfilesMatch() {
        let display1 = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let profile1 = DisplayConfigProfile(
            id: UUID(),
            name: "Profile 1",
            signature: DisplayConfigurationSignature(displays: [display1]),
            windowRules: []
        )

        let display2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 200,
            modelNumber: 300,
            serialNumber: 400
        )
        let liveSignature = DisplayConfigurationSignature(displays: [display2])

        let result = matcher.match(signature: liveSignature, against: [profile1])

        XCTAssertEqual(result, .noMatch)
    }

    func test_noMatch_differentDisplayCount() {
        let display1 = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )

        let profileSignature = DisplayConfigurationSignature(displays: [display1, display2])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Two Display Profile",
            signature: profileSignature,
            windowRules: []
        )

        // Live signature with only one display
        let liveSignature = DisplayConfigurationSignature(displays: [display1])

        let result = matcher.match(signature: liveSignature, against: [profile])

        XCTAssertEqual(result, .noMatch, "Should not match when display count differs")
    }

    // MARK: - Ambiguous Match Tests

    func test_ambiguousMatch_twoProfilesMatchExact() {
        let display = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let signature = DisplayConfigurationSignature(displays: [display])

        let profile1 = DisplayConfigProfile(
            id: UUID(),
            name: "Profile 1",
            signature: signature,
            windowRules: []
        )
        let profile2 = DisplayConfigProfile(
            id: UUID(),
            name: "Profile 2",
            signature: signature,
            windowRules: []
        )

        let result = matcher.match(signature: signature, against: [profile1, profile2])

        guard case let .ambiguous(profiles) = result else {
            XCTFail("Expected .ambiguous, got \(result)")
            return
        }
        XCTAssertEqual(profiles.count, 2)
        XCTAssertTrue(profiles.map(\.id).contains(profile1.id))
        XCTAssertTrue(profiles.map(\.id).contains(profile2.id))
    }

    func test_ambiguousMatch_twoProfilesMatchFuzzy() {
        let savedDisplay1 = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedDisplay2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )

        let profile1 = DisplayConfigProfile(
            id: UUID(),
            name: "Profile 1 (old UUID)",
            signature: DisplayConfigurationSignature(displays: [savedDisplay1]),
            windowRules: []
        )
        let profile2 = DisplayConfigProfile(
            id: UUID(),
            name: "Profile 2 (different old UUID)",
            signature: DisplayConfigurationSignature(displays: [savedDisplay2]),
            windowRules: []
        )

        // Live display with yet another UUID but same vendor/model/serial
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-NEW",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        let result = matcher.match(signature: liveSignature, against: [profile1, profile2])

        guard case let .ambiguous(profiles) = result else {
            XCTFail("Expected .ambiguous for two fuzzy matches, got \(result)")
            return
        }
        XCTAssertEqual(profiles.count, 2)
    }

    func test_ambiguousMatch_threeProfilesMatch() {
        let display = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let signature = DisplayConfigurationSignature(displays: [display])

        let profiles = (0..<3).map { index in
            DisplayConfigProfile(
                id: UUID(),
                name: "Profile \(index)",
                signature: signature,
                windowRules: []
            )
        }

        let result = matcher.match(signature: signature, against: profiles)

        guard case let .ambiguous(matchedProfiles) = result else {
            XCTFail("Expected .ambiguous, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfiles.count, 3)
    }
}
