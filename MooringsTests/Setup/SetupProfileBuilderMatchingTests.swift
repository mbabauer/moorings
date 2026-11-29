import XCTest
@testable import Moorings

final class SetupProfileBuilderMatchingTests: XCTestCase {
    private typealias Fix = SetupFixtures

    func test_titlePattern_nilTitle_returnsNil() {
        XCTAssertNil(SetupProfileBuilder.titlePattern(for: nil))
    }

    func test_titlePattern_emptyTitle_returnsNil() {
        XCTAssertNil(SetupProfileBuilder.titlePattern(for: ""))
    }

    func test_titlePattern_plainTitle_isAnchored() {
        XCTAssertEqual(SetupProfileBuilder.titlePattern(for: "Doc"), "^Doc$")
    }

    func test_titlePattern_metacharacters_matchOnlyExactTitle() throws {
        let pattern = try XCTUnwrap(SetupProfileBuilder.titlePattern(for: "a.b (1)"))
        let regex = try NSRegularExpression(pattern: pattern)
        func matches(_ text: String) -> Bool {
            regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        }
        XCTAssertTrue(matches("a.b (1)"))
        XCTAssertFalse(matches("axb (1)"))
        XCTAssertFalse(matches("a.b (1) extra"))
    }

    func test_profileFor_exactStableID_returnsThatProfile() {
        let match = DisplayConfigProfile(name: "m", signature: Fix.signature(["D1"]), windowRules: [])
        let other = DisplayConfigProfile(name: "o", signature: Fix.signature(["D1", "D2"]), windowRules: [])
        XCTAssertEqual(SetupProfileBuilder.profile(for: Fix.signature(["D1"]), in: [other, match]), match)
    }

    func test_profileFor_noMatchingStableID_returnsNil() {
        let other = DisplayConfigProfile(name: "o", signature: Fix.signature(["D1", "D2"]), windowRules: [])
        XCTAssertNil(SetupProfileBuilder.profile(for: Fix.signature(["D1"]), in: [other]))
    }

    func test_lockedFlags_noRules_allFalse() {
        XCTAssertEqual(
            SetupProfileBuilder.lockedFlags(for: [Fix.window(), Fix.window(pid: 101)], rules: []),
            [false, false]
        )
    }

    func test_lockedFlags_wildcardRuleSameBundle_marksWindowLocked() {
        let flags = SetupProfileBuilder.lockedFlags(
            for: [Fix.window("com.a"), Fix.window("com.b", pid: 101)],
            rules: [Fix.rule("com.a")]
        )
        XCTAssertEqual(flags, [true, false])
    }

    func test_lockedFlags_titlePatternMismatch_notLocked() {
        let flags = SetupProfileBuilder.lockedFlags(
            for: [Fix.window(title: "Other")],
            rules: [Fix.rule(regex: "^Doc$")]
        )
        XCTAssertEqual(flags, [false])
    }

    func test_lockedFlags_nilTitleWithPattern_notLocked() {
        let flags = SetupProfileBuilder.lockedFlags(for: [Fix.window(title: nil)], rules: [Fix.rule(regex: "^Doc$")])
        XCTAssertEqual(flags, [false])
    }

    func test_lockedFlags_oneWildcardRuleTwoWindows_onlyFirstClaimsIt() {
        let flags = SetupProfileBuilder.lockedFlags(
            for: [Fix.window(pid: 100), Fix.window(pid: 101)],
            rules: [Fix.rule()]
        )
        XCTAssertEqual(flags, [true, false])
    }

    func test_lockedFlags_wildcardAndExactRule_wildcardDoesNotStealExactWindow() {
        let windows = [Fix.window(pid: 100, title: "Doc"), Fix.window(pid: 101, title: "Other")]
        let rules = [Fix.rule(), Fix.rule(regex: "^Doc$")]
        XCTAssertEqual(SetupProfileBuilder.lockedFlags(for: windows, rules: rules), [true, true])
    }

    func test_lockedFlags_wildcardAndExactRuleOnlyExactWindowPresent_exactClaimsLeavingWildcardUnused() {
        let windows = [Fix.window(pid: 100, title: "Doc")]
        let rules = [Fix.rule(display: "WILD"), Fix.rule(regex: "^Doc$", display: "EXACT")]
        let states = [TrackedWindowState(window: windows[0], isLocked: false)]
        // Exact rule is claimed (and removed as unlocked); the wildcard rule stays untouched.
        let updated = SetupProfileBuilder.updatedRules(existing: rules, states: states, displays: [Fix.display1])
        XCTAssertEqual(updated.map(\.targetDisplayUUID), ["WILD"])
    }
}
