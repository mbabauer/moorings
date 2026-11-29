import XCTest
@testable import Moorings

final class MissingAppLauncherTests: MissingAppLauncherTestCase {
    // MARK: - launchIfNeeded Preconditions Tests

    func test_launchIfNeeded_noOpWhenShouldBeRunningIsFalse() {
        let rule = WindowRule(
            bundleIdentifier: "com.test.app",
            targetDisplayUUID: "UUID-1",
            position: CGPoint.zero,
            size: CGSize(width: 800, height: 600),
            shouldBeRunning: false,
            launchIfMissing: true
        )

        DispatchQueue.main.async {
            self.launcher.launchIfNeeded(rule: rule)
        }

        let expectation = XCTestExpectation(description: "Main queue async task")
        DispatchQueue.main.async {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 0, "Should not emit any state when shouldBeRunning is false")
        XCTAssertEqual(mockApplicationLauncher.openApplicationCalls.count, 0, "Should not call openApplication")
    }

    func test_launchIfNeeded_noOpWhenLaunchIfMissingIsFalse() {
        let rule = WindowRule(
            bundleIdentifier: "com.test.app",
            targetDisplayUUID: "UUID-1",
            position: CGPoint.zero,
            size: CGSize(width: 800, height: 600),
            shouldBeRunning: true,
            launchIfMissing: false
        )

        DispatchQueue.main.async {
            self.launcher.launchIfNeeded(rule: rule)
        }

        let expectation = XCTestExpectation(description: "Main queue async task")
        DispatchQueue.main.async {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 0, "Should not emit any state when launchIfMissing is false")
        XCTAssertEqual(mockApplicationLauncher.openApplicationCalls.count, 0, "Should not call openApplication")
    }

    func test_launchIfNeeded_noOpWhenBothFalse() {
        let rule = WindowRule(
            bundleIdentifier: "com.test.app",
            targetDisplayUUID: "UUID-1",
            position: CGPoint.zero,
            size: CGSize(width: 800, height: 600),
            shouldBeRunning: false,
            launchIfMissing: false
        )

        DispatchQueue.main.async {
            self.launcher.launchIfNeeded(rule: rule)
        }

        let expectation = XCTestExpectation(description: "Main queue async task")
        DispatchQueue.main.async {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 0, "Should not emit any state when both flags are false")
        XCTAssertEqual(mockApplicationLauncher.openApplicationCalls.count, 0, "Should not call openApplication")
    }

    // MARK: - Already Running Tests

    func test_launchIfNeeded_noOpWhenAppAlreadyRunning() {
        let bundleIdentifier = "com.test.app"
        let runningApp = RunningApplicationDescriptor(bundleIdentifier: bundleIdentifier, processIdentifier: 100)
        mockAppProvider.applicationsToReturn[bundleIdentifier] = [runningApp]

        let rule = makeLaunchRule(bundleIdentifier: bundleIdentifier)

        DispatchQueue.main.async {
            self.launcher.launchIfNeeded(rule: rule)
        }

        let expectation = XCTestExpectation(description: "Main queue async task")
        DispatchQueue.main.async {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 0, "Should not emit state when app already running")
        XCTAssertEqual(mockApplicationLauncher.openApplicationCalls.count, 0, "Should not call openApplication")
    }

    // MARK: - Application Not Found Tests

    func test_launchIfNeeded_failsWhenApplicationNotFound() {
        let bundleIdentifier = "com.test.app"

        let rule = makeLaunchRule(bundleIdentifier: bundleIdentifier)

        DispatchQueue.main.async {
            self.launcher.launchIfNeeded(rule: rule)
        }

        let expectation = XCTestExpectation(description: "Main queue async task")
        DispatchQueue.main.async {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 1)
        XCTAssertEqual(launchStateChanges[0].rule.bundleIdentifier, bundleIdentifier)
        guard case let .failed(reason) = launchStateChanges[0].state else {
            XCTFail("Expected .failed state")
            return
        }
        XCTAssertEqual(reason, .applicationURLNotFound)
        XCTAssertEqual(mockApplicationLauncher.openApplicationCalls.count, 0, "Should not call openApplication")
    }

    // MARK: - Successful Launch Tests

    func test_launchIfNeeded_successfulLaunch() {
        let bundleIdentifier = "com.test.app"
        let appURL = URL(fileURLWithPath: "/Applications/TestApp.app")
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = appURL

        let rule = makeLaunchRule(bundleIdentifier: bundleIdentifier)

        let launchingExpectation = XCTestExpectation(description: "Launching state")
        launchingExpectation.expectedFulfillmentCount = 1

        let launchCompleteExpectation = XCTestExpectation(description: "Launch complete")

        DispatchQueue.main.async {
            self.launcher.launchIfNeeded(rule: rule)
            launchingExpectation.fulfill()
        }

        // Wait for launching state
        wait(for: [launchingExpectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 1)
        guard case .launching = launchStateChanges[0].state else {
            XCTFail("Expected .launching state")
            return
        }

        // Now simulate the launch notification
        let notification = stubLaunchNotification(bundleIdentifier: bundleIdentifier)

        DispatchQueue.main.async {
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didLaunchApplicationNotification
            )
            launchCompleteExpectation.fulfill()
        }

        wait(for: [launchCompleteExpectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 2)
        XCTAssertEqual(launchStateChanges[1].rule.bundleIdentifier, bundleIdentifier)
        guard case .launched = launchStateChanges[1].state else {
            XCTFail("Expected .launched state")
            return
        }
    }

    // MARK: - Launch Failure Tests

    func test_launchIfNeeded_emitsLaunchingBeforeAnyOutcome() {
        let bundleIdentifier = "com.test.app"
        let appURL = URL(fileURLWithPath: "/Applications/TestApp.app")
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = appURL

        let rule = makeLaunchRule(bundleIdentifier: bundleIdentifier)

        launcher.launchIfNeeded(rule: rule)

        // Verify that .launching state was emitted immediately
        XCTAssertGreaterThanOrEqual(launchStateChanges.count, 1, "Should emit at least .launching state")
        guard case .launching = launchStateChanges[0].state else {
            XCTFail("First state emitted should be .launching")
            return
        }
        XCTAssertEqual(launchStateChanges[0].rule.bundleIdentifier, bundleIdentifier)
    }
}
