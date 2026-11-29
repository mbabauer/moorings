import XCTest
@testable import Moorings

final class MissingAppLauncherTimeoutTests: MissingAppLauncherTestCase {
    // MARK: - Timeout Tests

    func test_launchIfNeeded_timeoutWhenNotificationNeverArrives() {
        let bundleIdentifier = "com.test.app"
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = URL(fileURLWithPath: "/Applications/TestApp.app")
        let scheduler = ManualScheduler()
        let timeoutLauncher = makeLauncher(launchTimeout: 15, scheduler: scheduler)
        var changes: [(rule: WindowRule, state: AppLaunchState)] = []
        timeoutLauncher.onLaunchStateChanged = { changes.append((rule: $0, state: $1)) }
        let rule = makeLaunchRule(bundleIdentifier: bundleIdentifier)

        timeoutLauncher.launchIfNeeded(rule: rule)

        XCTAssertEqual(scheduler.scheduledDelays, [15])
        XCTAssertEqual(changes.count, 1)
        guard case .launching = changes[0].state else {
            return XCTFail("Expected .launching state")
        }

        scheduler.advance(by: 14.9)
        XCTAssertEqual(changes.count, 1, "Must not time out before launchTimeout")

        scheduler.advance(by: 0.2)
        XCTAssertEqual(changes.count, 2)
        guard case let .failed(reason) = changes[1].state else {
            return XCTFail("Expected .failed state after timeout")
        }
        XCTAssertEqual(reason, .timedOut)
        XCTAssertEqual(changes[1].rule, rule)

        timeoutLauncher.stop()
    }

    func test_launchIfNeeded_launchNotificationBeforeTimeout_cancelsTimeout() {
        let bundleIdentifier = "com.test.app"
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = URL(fileURLWithPath: "/Applications/TestApp.app")
        let scheduler = ManualScheduler()
        let timeoutLauncher = makeLauncher(launchTimeout: 15, scheduler: scheduler)
        var states: [AppLaunchState] = []
        timeoutLauncher.onLaunchStateChanged = { states.append($1) }
        timeoutLauncher.launchIfNeeded(rule: makeLaunchRule(bundleIdentifier: bundleIdentifier))
        let notification = stubLaunchNotification(bundleIdentifier: bundleIdentifier)

        mockNotificationCenter.simulateNotification(notification, name: NSWorkspace.didLaunchApplicationNotification)
        scheduler.advance(by: 60)

        XCTAssertEqual(states.count, 2)
        guard case .launched = states[1] else {
            return XCTFail("Expected .launched, then no timeout failure")
        }
        XCTAssertEqual(scheduler.pendingCount, 0)

        timeoutLauncher.stop()
    }

    // MARK: - Multi-Rule Fan-Out Tests (B4 Bug Fix)

    func test_launchIfNeeded_fanOutToMultipleRulesSameBundle() {
        let bundleIdentifier = "com.test.app"
        let appURL = URL(fileURLWithPath: "/Applications/TestApp.app")
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = appURL

        let rule1 = makeLaunchRule(bundleIdentifier: bundleIdentifier, matchTitleRegex: ".*Window1.*")

        let rule2 = makeLaunchRule(
            bundleIdentifier: bundleIdentifier,
            matchTitleRegex: ".*Window2.*",
            targetDisplayUUID: "UUID-2",
            position: CGPoint(x: 100, y: 100)
        )

        let scheduler = ManualScheduler()
        let fanOutLauncher = makeLauncher(launchTimeout: 15, scheduler: scheduler)
        fanOutLauncher.onLaunchStateChanged = { [weak self] in self?.launchStateChanges.append((rule: $0, state: $1)) }

        fanOutLauncher.launchIfNeeded(rule: rule1)
        scheduler.advance(by: 0.02)
        fanOutLauncher.launchIfNeeded(rule: rule2)

        XCTAssertEqual(launchStateChanges.count, 2, "Both rules should emit launching state")
        XCTAssertEqual(launchStateChanges[0].rule.matchTitleRegex, ".*Window1.*")
        XCTAssertEqual(launchStateChanges[1].rule.matchTitleRegex, ".*Window2.*")

        // Only one openApplication call should have been made (not duplicated)
        XCTAssertEqual(mockApplicationLauncher.openApplicationCalls.count, 1, "Should only call openApplication once")

        // Now simulate the launch notification
        let notification = stubLaunchNotification(bundleIdentifier: bundleIdentifier)

        mockNotificationCenter.simulateNotification(
            notification,
            name: NSWorkspace.didLaunchApplicationNotification
        )
        fanOutLauncher.stop()

        // Both rules should receive .launched
        XCTAssertEqual(launchStateChanges.count, 4, "Both rules should emit launched state")
        assertLaunched(at: 2, matchTitleRegex: ".*Window1.*")
        assertLaunched(at: 3, matchTitleRegex: ".*Window2.*")
    }

    func test_launchIfNeeded_doesNotDuplicateLaunchWhenSecondRuleAdded() {
        let bundleIdentifier = "com.test.app"
        let appURL = URL(fileURLWithPath: "/Applications/TestApp.app")
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = appURL

        let rule1 = makeLaunchRule(bundleIdentifier: bundleIdentifier)

        let rule2 = WindowRule(
            bundleIdentifier: bundleIdentifier,
            targetDisplayUUID: "UUID-2",
            position: CGPoint(x: 100, y: 100),
            size: CGSize(width: 800, height: 600),
            shouldBeRunning: true,
            launchIfMissing: true
        )

        let scheduler = ManualScheduler()
        let dedupLauncher = makeLauncher(launchTimeout: 15, scheduler: scheduler)

        dedupLauncher.launchIfNeeded(rule: rule1)
        dedupLauncher.launchIfNeeded(rule: rule2)
        dedupLauncher.stop()

        XCTAssertEqual(mockApplicationLauncher.openApplicationCalls.count, 1, "Should only call openApplication once")
    }

    private func assertLaunched(
        at index: Int,
        matchTitleRegex: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(launchStateChanges[index].rule.matchTitleRegex, matchTitleRegex, file: file, line: line)
        guard case .launched = launchStateChanges[index].state else {
            XCTFail("Expected \(matchTitleRegex) rule to be in .launched state", file: file, line: line)
            return
        }
    }
}
