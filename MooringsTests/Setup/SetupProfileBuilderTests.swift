import XCTest
@testable import Moorings

final class SetupProfileBuilderTests: XCTestCase {
    private typealias Fix = SetupFixtures

    private func state(_ window: VisibleWindow, locked: Bool = true) -> TrackedWindowState {
        TrackedWindowState(window: window, isLocked: locked)
    }

    // MARK: updatedRules

    func test_updatedRules_unmatchedExistingRules_keptFirstInOrder() {
        let r1 = Fix.rule("com.x", display: "X1")
        let r2 = Fix.rule("com.y", display: "Y1")
        let states = [state(Fix.window("com.a"))]
        let result = SetupProfileBuilder.updatedRules(existing: [r1, r2], states: states, displays: [Fix.display1])
        XCTAssertEqual(result.map(\.bundleIdentifier), ["com.x", "com.y", "com.a"])
        XCTAssertEqual(Array(result.prefix(2)), [r1, r2])
    }

    func test_updatedRules_matchedRuleWindowNowUnlocked_ruleRemoved() {
        let result = SetupProfileBuilder.updatedRules(
            existing: [Fix.rule("com.a")],
            states: [state(Fix.window("com.a"), locked: false)],
            displays: [Fix.display1]
        )
        XCTAssertEqual(result, [])
    }

    func test_updatedRules_lockedWindow_createsRuleRelativeToDisplay() {
        let window = Fix.window("com.a", origin: CGPoint(x: 2100, y: 50), size: CGSize(width: 640, height: 480))
        let result = SetupProfileBuilder.updatedRules(
            existing: [],
            states: [state(window)],
            displays: [Fix.display1, Fix.display2]
        )
        let expected = WindowRule(
            bundleIdentifier: "com.a",
            matchTitleRegex: nil,
            targetDisplayUUID: "D2",
            position: CGPoint(x: 180, y: 50),
            size: CGSize(width: 640, height: 480),
            shouldBeRunning: true,
            launchIfMissing: false
        )
        XCTAssertEqual(result, [expected])
    }

    func test_updatedRules_lockedWindowWithMatchedRule_replacesRuleAtEnd() {
        let old = Fix.rule("com.a", display: "OLD")
        let keep = Fix.rule("com.x", display: "KEEP")
        let result = SetupProfileBuilder.updatedRules(
            existing: [old, keep],
            states: [state(Fix.window("com.a"))],
            displays: [Fix.display1]
        )
        XCTAssertEqual(result.map(\.bundleIdentifier), ["com.x", "com.a"])
        XCTAssertEqual(result.last?.targetDisplayUUID, "D1")
    }

    func test_updatedRules_lockedWindowWithMatchedRule_preservesRunAndLaunchFlags() {
        let old = WindowRule(
            bundleIdentifier: "com.a",
            targetDisplayUUID: "OLD",
            position: .zero,
            size: CGSize(width: 1, height: 1),
            shouldBeRunning: false,
            launchIfMissing: true
        )
        let result = SetupProfileBuilder.updatedRules(
            existing: [old],
            states: [state(Fix.window("com.a"))],
            displays: [Fix.display1]
        )
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.targetDisplayUUID, "D1")
        XCTAssertEqual(result.first?.shouldBeRunning, false)
        XCTAssertEqual(result.first?.launchIfMissing, true)
    }

    func test_updatedRules_newRulesAppendedInStatesOrder() {
        let states = [state(Fix.window("com.b", pid: 101)), state(Fix.window("com.a", pid: 100))]
        let result = SetupProfileBuilder.updatedRules(existing: [], states: states, displays: [Fix.display1])
        XCTAssertEqual(result.map(\.bundleIdentifier), ["com.b", "com.a"])
    }

    func test_updatedRules_singleWindowForBundle_titleRegexNil() {
        let result = SetupProfileBuilder.updatedRules(
            existing: [],
            states: [state(Fix.window("com.a", title: "Doc"))],
            displays: [Fix.display1]
        )
        XCTAssertNil(result.first?.matchTitleRegex)
    }

    func test_updatedRules_multipleWindowsSameBundle_titleRegexSet() {
        let states = [
            state(Fix.window("com.a", pid: 100, title: "One")),
            state(Fix.window("com.a", pid: 101, title: nil)),
        ]
        let result = SetupProfileBuilder.updatedRules(existing: [], states: states, displays: [Fix.display1])
        XCTAssertEqual(result.map(\.matchTitleRegex), ["^One$", nil])
    }

    func test_updatedRules_unlockedWindowSharingBundle_stillCountsTowardTitleRegex() {
        let states = [
            state(Fix.window("com.a", pid: 100, title: "One")),
            state(Fix.window("com.a", pid: 101, title: "Two"), locked: false),
        ]
        let result = SetupProfileBuilder.updatedRules(existing: [], states: states, displays: [Fix.display1])
        XCTAssertEqual(result.map(\.matchTitleRegex), ["^One$"])
    }

    func test_updatedRules_emptyDisplays_lockedWindowKeepsMatchedRule() {
        let old = Fix.rule("com.a", display: "OLD")
        let result = SetupProfileBuilder.updatedRules(
            existing: [old],
            states: [state(Fix.window("com.a"))],
            displays: []
        )
        XCTAssertEqual(result, [old])
    }

    func test_updatedRules_emptyDisplays_lockedWindowWithoutRuleCreatesNone() {
        let result = SetupProfileBuilder.updatedRules(existing: [], states: [state(Fix.window("com.a"))], displays: [])
        XCTAssertEqual(result, [])
    }

    // MARK: upsert

    func test_upsert_sameStableID_replacesRulesKeepsIDNameAndPosition() {
        let first = DisplayConfigProfile(
            name: "First",
            signature: Fix.signature(["D1"]),
            windowRules: [Fix.rule("com.old")]
        )
        let second = DisplayConfigProfile(name: "Second", signature: Fix.signature(["D2"]), windowRules: [])
        let newRules = [Fix.rule("com.new")]
        let result = SetupProfileBuilder.upsert(
            rules: newRules,
            signature: Fix.signature(["D1"]),
            into: [second, first]
        )
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.first, second)
        XCTAssertEqual(result.last?.id, first.id)
        XCTAssertEqual(result.last?.name, "First")
        XCTAssertEqual(result.last?.windowRules, newRules)
    }

    func test_upsert_sameStableID_replacesSignatureWithPassedOne() {
        let existing = DisplayConfigProfile(name: "P", signature: Fix.signature(["D1"]), windowRules: [])
        let renamed = DisplayConfigurationSignature(displays: [Fix.displaySignature("D1", name: "Studio")])
        let result = SetupProfileBuilder.upsert(rules: [Fix.rule()], signature: renamed, into: [existing])
        XCTAssertEqual(result.first?.signature.displays.first?.localizedName, "Studio")
    }

    func test_upsert_sameStableIDEmptyRules_stillReplacesRules() {
        let existing = DisplayConfigProfile(name: "P", signature: Fix.signature(["D1"]), windowRules: [Fix.rule()])
        let result = SetupProfileBuilder.upsert(rules: [], signature: Fix.signature(["D1"]), into: [existing])
        XCTAssertEqual(result.first?.windowRules, [])
    }

    func test_upsert_noProfileAndRules_appendsProfileNamedFromDisplays() {
        let sig = DisplayConfigurationSignature(displays: [
            Fix.displaySignature("A", name: "Built-in"),
            Fix.displaySignature("B", name: nil),
            Fix.displaySignature("C", name: "Studio"),
        ])
        let other = DisplayConfigProfile(name: "o", signature: Fix.signature(["Z"]), windowRules: [])
        let result = SetupProfileBuilder.upsert(rules: [Fix.rule()], signature: sig, into: [other])
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.first, other)
        XCTAssertEqual(result.last?.name, "Built-in + Studio")
        XCTAssertEqual(result.last?.signature, sig)
        XCTAssertEqual(result.last?.windowRules, [Fix.rule()])
    }

    func test_upsert_noProfileAndNoDisplayNames_usesDefaultName() {
        let result = SetupProfileBuilder.upsert(rules: [Fix.rule()], signature: Fix.signature(["D1"]), into: [])
        XCTAssertEqual(result.first?.name, "Display setup")
    }

    func test_upsert_noProfileAndEmptyRules_returnsProfilesUnchanged() {
        let other = DisplayConfigProfile(name: "o", signature: Fix.signature(["Z"]), windowRules: [Fix.rule()])
        XCTAssertEqual(SetupProfileBuilder.upsert(rules: [], signature: Fix.signature(["D1"]), into: [other]), [other])
    }
}
