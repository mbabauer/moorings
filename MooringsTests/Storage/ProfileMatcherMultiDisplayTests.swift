import XCTest
@testable import Moorings

final class ProfileMatcherMultiDisplayTests: ProfileMatcherTestCase {
    // MARK: - Complex Multi-Display Scenarios

    func test_multiDisplay_fuzzyMatchIgnoresOrderAndUUID() {
        let savedDisplay1 = DisplaySignature(
            uuidString: "UUID-A-OLD",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedDisplay2 = DisplaySignature(
            uuidString: "UUID-B-OLD",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )

        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay1, savedDisplay2])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Two Display Profile",
            signature: savedSignature,
            windowRules: []
        )

        // Live: different UUIDs, reversed order, but same vendor/model/serial
        let liveDisplay1 = DisplaySignature(
            uuidString: "UUID-B-NEW",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )
        let liveDisplay2 = DisplaySignature(
            uuidString: "UUID-A-NEW",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )

        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay1, liveDisplay2])

        let result = matcher.match(signature: liveSignature, against: [profile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected fuzzy match for multi-display config with UUIDs changed, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_multiDisplay_oneDisplayUUIDChangedButOtherExact() {
        let savedDisplay1 = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedDisplay2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )

        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay1, savedDisplay2])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Two Display Profile",
            signature: savedSignature,
            windowRules: []
        )

        // Live: first UUID changed (UUID mismatch for exact), but set as a whole differs from exact
        let liveDisplay1 = DisplaySignature(
            uuidString: "UUID-1-NEW",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let liveDisplay2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )

        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay1, liveDisplay2])

        let result = matcher.match(signature: liveSignature, against: [profile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected fuzzy match when one display UUID changed in multi-display set, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_multiDisplay_partialVendorModelSerialMatch() {
        let savedDisplay1 = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedDisplay2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 111,
            modelNumber: 222,
            serialNumber: 333
        )

        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay1, savedDisplay2])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Two Display Profile",
            signature: savedSignature,
            windowRules: []
        )

        // Live: only one display matches vendor/model/serial (should not fuzzy-match the whole set)
        let liveDisplay1 = DisplaySignature(
            uuidString: "UUID-1-NEW",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let liveDisplay2 = DisplaySignature(
            uuidString: "UUID-2-NEW",
            vendorNumber: 999,
            modelNumber: 222,
            serialNumber: 333
        )

        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay1, liveDisplay2])

        let result = matcher.match(signature: liveSignature, against: [profile])

        XCTAssertEqual(result, .noMatch, "Should not match when display set differs")
    }
}
