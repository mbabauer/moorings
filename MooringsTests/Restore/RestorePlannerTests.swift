import CoreGraphics
import XCTest
@testable import Moorings

final class RestorePlannerTests: XCTestCase {
    private typealias Fixture = SetupFixtures

    private func rule(
        _ bundle: String = "com.a",
        regex: String? = nil,
        display: String = "D1",
        position: CGPoint = CGPoint(x: 180, y: 50),
        size: CGSize = CGSize(width: 640, height: 480)
    ) -> WindowRule {
        WindowRule(
            bundleIdentifier: bundle,
            matchTitleRegex: regex,
            targetDisplayUUID: display,
            position: position,
            size: size,
            shouldBeRunning: true,
            launchIfMissing: false
        )
    }

    private func hardwareSignature(_ uuid: String, vendor: UInt32) -> DisplayConfigurationSignature {
        DisplayConfigurationSignature(displays: [
            DisplaySignature(uuidString: uuid, vendorNumber: vendor, modelNumber: 8, serialNumber: 7),
        ])
    }

    private func plan(
        rules: [WindowRule],
        windows: [VisibleWindow],
        running: Set<String>? = nil,
        displays: [DisplayBoundsDescriptor] = [Fixture.display1, Fixture.display2],
        profileSignature: DisplayConfigurationSignature = Fixture.signature(["D1", "D2"]),
        currentSignature: DisplayConfigurationSignature = Fixture.signature(["D1", "D2"])
    ) -> RestorePlan {
        RestorePlanner.plan(
            rules: rules,
            context: RestoreContext(
                profileSignature: profileSignature,
                currentSignature: currentSignature,
                displays: displays,
                windows: windows,
                runningBundleIdentifiers: running ?? Set(rules.map(\.bundleIdentifier))
            )
        )
    }

    func test_plan_matchingWindow_producesActionWithTargetOnRuleDisplay() {
        let window = Fixture.window("com.a")
        let rule = rule(display: "D2")

        let result = plan(rules: [rule], windows: [window])

        let target = WindowFrame(origin: CGPoint(x: 2100, y: 50), size: CGSize(width: 640, height: 480))
        XCTAssertEqual(result.actions, [RestoreAction(rule: rule, window: window, target: target)])
        XCTAssertEqual(result.skipped, [])
    }

    func test_plan_appNotRunning_skipsWithAppNotRunning() {
        let rule = rule("com.a")

        let result = plan(rules: [rule], windows: [], running: [])

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: rule, reason: .appNotRunning)])
        XCTAssertEqual(result.actions, [])
    }

    func test_plan_appRunningWithoutWindow_skipsWithNoWindow() {
        let rule = rule("com.a")

        let result = plan(rules: [rule], windows: [Fixture.window("com.other")], running: ["com.a"])

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: rule, reason: .noWindow)])
    }

    func test_plan_windowAlreadyWithinOnePoint_skipsAlreadyInPlace() {
        let rule = rule(display: "D1")
        let window = Fixture.window(
            "com.a", origin: CGPoint(x: 180.9, y: 49.1), size: CGSize(width: 640.5, height: 479.5)
        )

        let result = plan(rules: [rule], windows: [window])

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: rule, reason: .alreadyInPlace)])
        XCTAssertEqual(result.actions, [])
    }

    func test_plan_windowOffByMoreThanOnePoint_producesAction() {
        let rule = rule(display: "D1")
        let window = Fixture.window("com.a", origin: CGPoint(x: 182, y: 50), size: CGSize(width: 640, height: 480))

        let result = plan(rules: [rule], windows: [window])

        XCTAssertEqual(result.actions.count, 1)
        XCTAssertEqual(result.skipped, [])
    }

    func test_plan_sizeOffByMoreThanOnePoint_producesAction() {
        let rule = rule(display: "D1")
        let window = Fixture.window("com.a", origin: CGPoint(x: 180, y: 50), size: CGSize(width: 640, height: 470))

        let result = plan(rules: [rule], windows: [window])

        XCTAssertEqual(result.actions.count, 1)
    }

    func test_plan_patternRuleBeatsWildcardForMatchingTitle() {
        let wildcard = rule(position: .zero)
        let pattern = rule(regex: "^Notes$", position: CGPoint(x: 500, y: 0))
        let notes = Fixture.window("com.a", pid: 1, title: "Notes")
        let other = Fixture.window("com.a", pid: 2, title: "Other")

        let result = plan(rules: [wildcard, pattern], windows: [notes, other])

        XCTAssertEqual(result.actions.map(\.window.processIdentifier), [2, 1])
        XCTAssertEqual(result.actions.map(\.rule), [wildcard, pattern])
    }

    func test_plan_patternRuleWithChangedTitle_skipsNoWindowAndLeavesOtherWindowsAlone() {
        let pattern = rule(regex: "^Old title$")
        let window = Fixture.window("com.a", pid: 7, title: "New title")

        let result = plan(rules: [pattern], windows: [window])

        XCTAssertEqual(result.actions, [])
        XCTAssertEqual(result.skipped, [RestoreSkip(rule: pattern, reason: .noWindow)])
    }

    func test_plan_twoWildcardRulesOneWindow_secondRuleHasNoWindow() {
        let first = rule()
        let second = rule(position: CGPoint(x: 9, y: 9))

        let result = plan(rules: [first, second], windows: [Fixture.window("com.a")])

        XCTAssertEqual(result.actions.map(\.rule), [first])
        XCTAssertEqual(result.skipped, [RestoreSkip(rule: second, reason: .noWindow)])
    }

    func test_plan_displayUUIDChanged_resolvesViaMatchingHardwareIdentity() {
        let rule = rule(display: "OLD")
        let profileSignature = hardwareSignature("OLD", vendor: 9)
        let currentSignature = hardwareSignature("D2", vendor: 9)

        let result = plan(
            rules: [rule],
            windows: [Fixture.window("com.a")],
            displays: [Fixture.display2],
            profileSignature: profileSignature,
            currentSignature: currentSignature
        )

        XCTAssertEqual(result.actions.map(\.target.origin), [CGPoint(x: 2100, y: 50)])
    }

    func test_plan_displayUUIDGoneAndTwoIdenticalMonitorsConnected_skipsDisplayMissing() {
        let rule = rule(display: "OLD")
        let profileSignature = hardwareSignature("OLD", vendor: 9)
        let currentSignature = DisplayConfigurationSignature(displays: [
            DisplaySignature(uuidString: "D1", vendorNumber: 9, modelNumber: 8, serialNumber: 7),
            DisplaySignature(uuidString: "D2", vendorNumber: 9, modelNumber: 8, serialNumber: 7),
        ])

        let result = plan(
            rules: [rule],
            windows: [Fixture.window("com.a")],
            profileSignature: profileSignature,
            currentSignature: currentSignature
        )

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: rule, reason: .displayMissing)])
        XCTAssertEqual(result.actions, [])
    }

    func test_plan_noDisplayWithMatchingHardwareIdentity_skipsDisplayMissing() {
        let rule = rule(display: "OLD")
        let profileSignature = hardwareSignature("OLD", vendor: 9)
        let currentSignature = hardwareSignature("D2", vendor: 1)

        let result = plan(
            rules: [rule],
            windows: [Fixture.window("com.a")],
            displays: [Fixture.display2],
            profileSignature: profileSignature,
            currentSignature: currentSignature
        )

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: rule, reason: .displayMissing)])
        XCTAssertEqual(result.actions, [])
    }

    func test_plan_displayUUIDAbsentFromProfileSignature_skipsDisplayMissing() {
        let rule = rule(display: "UNKNOWN")

        let result = plan(rules: [rule], windows: [Fixture.window("com.a")])

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: rule, reason: .displayMissing)])
    }

    func test_plan_mappedDisplayNotInBounds_skipsDisplayMissing() {
        let rule = rule(display: "D1")

        let result = plan(
            rules: [rule],
            windows: [Fixture.window("com.a")],
            displays: [],
            profileSignature: Fixture.signature(["D1"]),
            currentSignature: Fixture.signature(["D1"])
        )

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: rule, reason: .displayMissing)])
    }

    func test_plan_skippedRuleDoesNotBlockLaterRules() {
        let missing = rule("com.gone")
        let present = rule("com.a")
        let window = Fixture.window("com.a")

        let result = plan(rules: [missing, present], windows: [window], running: ["com.a"])

        XCTAssertEqual(result.skipped, [RestoreSkip(rule: missing, reason: .appNotRunning)])
        XCTAssertEqual(result.actions.map(\.rule), [present])
    }

    func test_plan_actionsFollowRulesOrder() {
        let ruleB = rule("com.b")
        let ruleA = rule("com.a")
        let windowA = Fixture.window("com.a", pid: 1)
        let windowB = Fixture.window("com.b", pid: 2)

        let result = plan(rules: [ruleB, ruleA], windows: [windowA, windowB])

        XCTAssertEqual(result.actions.map(\.window.processIdentifier), [2, 1])
    }
}
