import XCTest
@testable import Moorings

final class ProfileMatcherExactMatchTests: ProfileMatcherTestCase {
    // MARK: - Exact Match Tests

    func test_exactMatch_identicalStableID() {
        let display = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let signature = DisplayConfigurationSignature(displays: [display])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Test Profile",
            signature: signature,
            windowRules: []
        )

        let result = matcher.match(signature: signature, against: [profile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected .matched, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_exactMatch_orderIndependentDisplays() {
        let displayA = DisplaySignature(
            uuidString: "UUID-A",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let displayB = DisplaySignature(
            uuidString: "UUID-B",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )

        // Create profile with A, B order
        let profileSignature = DisplayConfigurationSignature(displays: [displayA, displayB])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Profile A-B",
            signature: profileSignature,
            windowRules: []
        )

        // Create live signature with B, A order (reversed)
        let liveSignature = DisplayConfigurationSignature(displays: [displayB, displayA])

        let result = matcher.match(signature: liveSignature, against: [profile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected .matched despite display order difference, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_exactMatch_ignoresWidthHeightIsMain() {
        // Saved profile with display in one resolution/mode
        let savedDisplay = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 1920,
            heightPx: 1080,
            isMain: true
        )
        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Saved at 1920x1080",
            signature: savedSignature,
            windowRules: []
        )

        // Live display in different resolution/mode
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300,
            widthPx: 3840,
            heightPx: 2160,
            isMain: false
        )
        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        let result = matcher.match(signature: liveSignature, against: [profile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected exact match despite resolution change, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_noMatch_uuidDiffersAndVendorModelSerialDiffersButFuzzyFails() {
        let profileDisplay = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )

        let profileSignature = DisplayConfigurationSignature(displays: [profileDisplay])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Profile with UUID-1",
            signature: profileSignature,
            windowRules: []
        )

        // Live display: different UUID AND different vendor (fuzzy tier will fail)
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 999,
            modelNumber: 200,
            serialNumber: 300
        )

        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        let result = matcher.match(signature: liveSignature, against: [profile])

        XCTAssertEqual(result, .noMatch, "Should not match when exact tier fails and fuzzy tier fails (vendor differs)")
    }
}
