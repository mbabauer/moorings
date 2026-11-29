import XCTest
@testable import Moorings

final class MissingAppLauncherObserverTests: MissingAppLauncherTestCase {
    // MARK: - Observer Lifecycle Tests

    func test_stop_removesLaunchObserver() {
        let bundleIdentifier = "com.test.app"
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = URL(fileURLWithPath: "/Applications/TestApp.app")
        let observedLauncher = makeLauncher(launchTimeout: 15, scheduler: ManualScheduler())
        observedLauncher.launchIfNeeded(rule: makeLaunchRule(bundleIdentifier: bundleIdentifier))
        let removalsBeforeStop = mockNotificationCenter.removeObserverCalls

        observedLauncher.stop()

        XCTAssertEqual(mockNotificationCenter.removeObserverCalls, removalsBeforeStop + 1)
    }

    func test_stop_cancelsPendingTimeouts() {
        let bundleIdentifier = "com.test.app"
        mockApplicationLauncher.urlsToReturn[bundleIdentifier] = URL(fileURLWithPath: "/Applications/TestApp.app")
        let scheduler = ManualScheduler()
        let timeoutLauncher = makeLauncher(launchTimeout: 15, scheduler: scheduler)
        var states: [AppLaunchState] = []
        timeoutLauncher.onLaunchStateChanged = { states.append($1) }
        timeoutLauncher.launchIfNeeded(rule: makeLaunchRule(bundleIdentifier: bundleIdentifier))
        XCTAssertEqual(scheduler.pendingCount, 1, "launch should schedule a timeout")
        let stateCountBeforeStop = states.count

        timeoutLauncher.stop()
        scheduler.advance(by: 30)

        XCTAssertEqual(scheduler.pendingCount, 0)
        XCTAssertEqual(states.count, stateCountBeforeStop, "a cancelled timeout must not report .failed")
    }

    // MARK: - Notification Handling Tests

    func test_launchNotification_ignoredForUnknownBundle() {
        let notification = Notification(name: NSWorkspace.didLaunchApplicationNotification)
        let descriptor = RunningApplicationDescriptor(bundleIdentifier: "com.unknown.app", processIdentifier: 999)
        mockNotificationDecoder.descriptorsToReturn[notification] = descriptor

        DispatchQueue.main.async {
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didLaunchApplicationNotification
            )
        }

        let expectation = XCTestExpectation(description: "Notification handled")
        DispatchQueue.main.async {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 0, "Should not emit state for unknown bundle")
    }

    func test_launchNotification_ignoredForNullBundleIdentifier() {
        let notification = Notification(name: NSWorkspace.didLaunchApplicationNotification)
        let descriptor = RunningApplicationDescriptor(bundleIdentifier: nil, processIdentifier: 999)
        mockNotificationDecoder.descriptorsToReturn[notification] = descriptor

        DispatchQueue.main.async {
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didLaunchApplicationNotification
            )
        }

        let expectation = XCTestExpectation(description: "Notification handled")
        DispatchQueue.main.async {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(launchStateChanges.count, 0, "Should not crash or emit state for null bundle identifier")
    }
}
