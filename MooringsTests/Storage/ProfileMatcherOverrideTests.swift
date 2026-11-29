import XCTest
@testable import Moorings

final class ProfileMatcherOverrideTests: ProfileMatcherTestCase {
    // MARK: - Override Tests

    func test_override_winsBothExactAndFuzzyTiers() {
        let display = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let signature = DisplayConfigurationSignature(displays: [display])

        let overriddenProfile = DisplayConfigProfile(
            id: UUID(),
            name: "Overridden Profile",
            signature: signature,
            windowRules: []
        )
        let otherProfile = DisplayConfigProfile(
            id: UUID(),
            name: "Other Profile",
            signature: signature,
            windowRules: []
        )

        matcher.recordOverride(profileID: overriddenProfile.id, for: signature)

        let result = matcher.match(signature: signature, against: [overriddenProfile, otherProfile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Expected override to resolve ambiguity, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, overriddenProfile.id)
    }

    func test_override_instanceScoped_notPersisted() {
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

        // Record override in first matcher instance
        matcher.recordOverride(profileID: profile1.id, for: signature)
        let result1 = matcher.match(signature: signature, against: [profile1, profile2])
        guard case let .matched(matched1) = result1 else {
            XCTFail("Override should work in same instance")
            return
        }
        XCTAssertEqual(matched1.id, profile1.id)

        // Create new matcher instance — should NOT remember the override
        let newMatcher = ProfileMatcher()
        let result2 = newMatcher.match(signature: signature, against: [profile1, profile2])
        guard case .ambiguous = result2 else {
            XCTFail("New matcher instance should not remember override, expected .ambiguous, got \(result2)")
            return
        }
    }

    func test_override_withNonexistentProfileID_fallsThroughToNormalMatching() {
        let display = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let signature = DisplayConfigurationSignature(displays: [display])

        let profile = DisplayConfigProfile(
            id: UUID(),
            name: "Profile",
            signature: signature,
            windowRules: []
        )

        // Record override with a nonexistent ID
        let nonexistentID = UUID()
        matcher.recordOverride(profileID: nonexistentID, for: signature)

        let result = matcher.match(signature: signature, against: [profile])

        // When override ID doesn't exist in profiles, it's silently ignored and normal matching proceeds
        guard case let .matched(matchedProfile) = result else {
            XCTFail("Should fall through to normal matching when override ID not found, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, profile.id)
    }

    func test_override_resolvesSingleMatch() {
        let display = DisplaySignature(
            uuidString: "UUID-1",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let signature = DisplayConfigurationSignature(displays: [display])

        let onlyProfile = DisplayConfigProfile(
            id: UUID(),
            name: "Only Profile",
            signature: signature,
            windowRules: []
        )

        matcher.recordOverride(profileID: onlyProfile.id, for: signature)

        let result = matcher.match(signature: signature, against: [onlyProfile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Override should still return .matched even for single profile, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, onlyProfile.id)
    }

    func test_override_checkedBeforeExactTier() {
        let savedDisplay = DisplaySignature(
            uuidString: "UUID-SAVED",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let savedSignature = DisplayConfigurationSignature(displays: [savedDisplay])

        let overriddenProfile = DisplayConfigProfile(
            id: UUID(),
            name: "Overridden",
            signature: savedSignature,
            windowRules: []
        )

        // Live display with a different UUID (so exact tier won't match)
        let liveDisplay = DisplaySignature(
            uuidString: "UUID-LIVE",
            vendorNumber: 100,
            modelNumber: 200,
            serialNumber: 300
        )
        let liveSignature = DisplayConfigurationSignature(displays: [liveDisplay])

        // Record override on the live signature
        matcher.recordOverride(profileID: overriddenProfile.id, for: liveSignature)

        let result = matcher.match(signature: liveSignature, against: [overriddenProfile])

        guard case let .matched(matchedProfile) = result else {
            XCTFail("Override should be checked first, got \(result)")
            return
        }
        XCTAssertEqual(matchedProfile.id, overriddenProfile.id)
    }

    func test_override_canChangeWhenRecordedAgain() {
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

        // Record override to profile1
        matcher.recordOverride(profileID: profile1.id, for: signature)
        var result = matcher.match(signature: signature, against: [profile1, profile2])
        guard case let .matched(matched) = result else {
            XCTFail("Should match profile1")
            return
        }
        XCTAssertEqual(matched.id, profile1.id)

        // Change override to profile2
        matcher.recordOverride(profileID: profile2.id, for: signature)
        result = matcher.match(signature: signature, against: [profile1, profile2])
        guard case let .matched(matched) = result else {
            XCTFail("Should match profile2 after re-recording")
            return
        }
        XCTAssertEqual(matched.id, profile2.id)
    }
}
