import XCTest
@testable import Moorings

final class ProfileMatcherFuzzyMatchTests: ProfileMatcherTestCase {
    // MARK: - Fuzzy Match Tests

    func test_fuzzyMatch_ignoresUUIDStaysSameVendorModelSerial() {
        let savedDisplay = DisplaySignature(
            uuidString: "UUID-OLD",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Saved with old UUID",
            signature: savedSignature,
            windowRules: []
        )

        // Live display with different UUID but same vendor/model/serial
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-NEW",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        let result = matcher.match(signature: liveSignature, against: [profile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected fuzzy match when UUID changed but hardware ID stayed same, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_fuzzyMatch_onlyEvaluatedWhenExactMatchFails() {
        let display1 = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let display2 = DisplaySignature(
            uuidString: "UUID-2",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )

        let profileSignature = DisplayConfigurationSignature(displays: [display1])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Profile 1",
            signature: profileSignature,
            windowRules: []
        )

        // Live display: UUID differs from profile (no exact match), but vendor/model/serial match (fuzzy match)
        let liveSignature = DisplayConfigurationSignature(displays: [display2])

        let result = matcher.match(signature: liveSignature, against: [profile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected fuzzy match, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_fuzzyMatch_ignoresWidthHeightIsMainInFuzzyTier() {
        let savedDisplay = DisplaySignature(
            uuidString: "UUID-OLD",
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

        // Live display: different UUID, different resolution/mode, but same vendor/model/serial
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-NEW",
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
            XCTFail("Expected fuzzy match, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_fuzzyMatch_noMatchWhenVendorModelSerialDiffers() {
        let savedDisplay = DisplaySignature(
            uuidString: "UUID-OLD",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Hardware A",
            signature: savedSignature,
            windowRules: []
        )

        // Live display: different UUID, different vendor (fuzzy tier should fail)
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-NEW",
            vendorNumber: 999,
            modelNumber: 200,
            serialNumber: 300
        )
        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        let result = matcher.match(signature: liveSignature, against: [profile])

        XCTAssertEqual(result, .noMatch, "Should not fuzzy-match when vendor differs")
    }

    func test_fuzzyMatch_noMatchWhenModelDiffers() {
        let savedDisplay = DisplaySignature(
            uuidString: "UUID-OLD",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Hardware A",
            signature: savedSignature,
            windowRules: []
        )

        // Live display: different UUID, different model (fuzzy tier should fail)
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-NEW",
            vendorNumber: 100,
            modelNumber: 999,
            serialNumber: 300
        )
        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        let result = matcher.match(signature: liveSignature, against: [profile])

        XCTAssertEqual(result, .noMatch, "Should not fuzzy-match when model differs")
    }

    func test_fuzzyMatch_noMatchWhenSerialDiffers() {
        let savedDisplay = DisplaySignature(
            uuidString: "UUID-OLD",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay])
        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Hardware A",
            signature: savedSignature,
            windowRules: []
        )

        // Live display: different UUID, different serial (fuzzy tier should fail)
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-NEW",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 999
        )
        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        let result = matcher.match(signature: liveSignature, against: [profile])

        XCTAssertEqual(result, .noMatch, "Should not fuzzy-match when serial differs")
    }

    // MARK: - Identical Displays (Multiset Semantics)

    private func identicalDisplays(uuids: [String]) -> DisplayConfigurationSignature {
        DisplayConfigurationSignature(
            displays: uuids.map {
                DisplaySignature(uuidString: $0, vendorNumber: 100, modelNumber: 200, serialNumber: 0)
            }
        )
    }

    func test_fuzzyMatch_oneLiveDisplayDoesNotMatchProfileWithTwoIdenticalDisplays() {
        let profile = DisplayConfigProfile(
            name: "Two identical",
            signature: identicalDisplays(uuids: ["UUID-A", "UUID-B"]),
            windowRules: []
        )

        let result = matcher.match(signature: identicalDisplays(uuids: ["UUID-C"]), against: [profile])

        XCTAssertEqual(result, .noMatch)
    }

    func test_fuzzyMatch_twoIdenticalLiveDisplaysDoNotMatchProfileWithOne() {
        let profile = DisplayConfigProfile(
            name: "One display",
            signature: identicalDisplays(uuids: ["UUID-A"]),
            windowRules: []
        )

        let result = matcher.match(signature: identicalDisplays(uuids: ["UUID-C", "UUID-D"]), against: [profile])

        XCTAssertEqual(result, .noMatch)
    }

    func test_fuzzyMatch_twoIdenticalLiveDisplaysMatchProfileWithSameTwo() {
        let profile = DisplayConfigProfile(
            name: "Two identical",
            signature: identicalDisplays(uuids: ["UUID-A", "UUID-B"]),
            windowRules: []
        )

        let result = matcher.match(signature: identicalDisplays(uuids: ["UUID-C", "UUID-D"]), against: [profile])

        XCTAssertEqual(result, .matched(profile))
    }
}
