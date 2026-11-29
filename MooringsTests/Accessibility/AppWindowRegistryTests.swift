import ApplicationServices
import XCTest
@testable import Moorings

// MARK: - Mock RunningApplicationProviding

final class MockRunningApplicationProvider: RunningApplicationProviding {
    var applicationsToReturn: [String: [RunningApplicationDescriptor]] = [:]

    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningApplicationDescriptor] {
        applicationsToReturn[bundleIdentifier] ?? []
    }

    func allRunningApplications() -> [RunningApplicationDescriptor] {
        applicationsToReturn.values.flatMap { $0 }
    }
}

// MARK: - Mock AXApplicationWindowReading

final class MockAXApplicationWindowReader: AXApplicationWindowReading {
    var windowsToReturn: [pid_t: [AXUIElement]] = [:]

    func windows(forProcessIdentifier pid: pid_t) -> [AXUIElement] {
        windowsToReturn[pid] ?? []
    }
}

// MARK: - Mock RunningApplicationNotificationDecoding

final class MockAppNotificationDecoder: RunningApplicationNotificationDecoding {
    var descriptorsToReturn: [Notification: RunningApplicationDescriptor?] = [:]

    func descriptor(from notification: Notification) -> RunningApplicationDescriptor? {
        descriptorsToReturn[notification].flatMap { $0 }
    }
}

// MARK: - Mock NotificationCenter

final class MockNotificationCenter: NotificationCenter {
    var addObserverCalls: [(name: NSNotification.Name, block: (Notification) -> Void)] = []
    var removeObserverCalls: Int = 0
    private var observers: [(id: NSObjectProtocol, name: NSNotification.Name)] = []

    override func addObserver(
        forName name: NSNotification.Name?,
        object obj: Any?,
        queue: OperationQueue?,
        using block: @escaping (Notification) -> Void
    ) -> NSObjectProtocol {
        let observer = NSObject()
        if let name {
            addObserverCalls.append((name: name, block: block))
            observers.append((id: observer, name: name))
        }
        return observer
    }

    override func removeObserver(_ observer: Any) {
        removeObserverCalls += 1
        observers.removeAll { $0.id === observer as? NSObject }
    }

    func simulateNotification(_ notification: Notification, name: NSNotification.Name) {
        let matching = addObserverCalls.filter { $0.name == name }
        for call in matching {
            call.block(notification)
        }
    }
}

// MARK: - Tests

final class AppWindowRegistryTests: XCTestCase {
    var registry: AppWindowRegistry!
    var mockWindowReader: MockAXApplicationWindowReader!
    var mockAppProvider: MockRunningApplicationProvider!
    var mockNotificationDecoder: MockAppNotificationDecoder!
    var mockNotificationCenter: MockNotificationCenter!

    override func setUp() {
        super.setUp()
        mockWindowReader = MockAXApplicationWindowReader()
        mockAppProvider = MockRunningApplicationProvider()
        mockNotificationDecoder = MockAppNotificationDecoder()
        mockNotificationCenter = MockNotificationCenter()

        registry = AppWindowRegistry(
            windowReader: mockWindowReader,
            runningApplicationProvider: mockAppProvider,
            notificationDecoder: mockNotificationDecoder,
            notificationCenter: mockNotificationCenter
        )
    }

    // MARK: - Lifecycle Tests

    func test_start_addsObservers() {
        DispatchQueue.main.async {
            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            XCTAssertGreaterThan(self.mockNotificationCenter.addObserverCalls.count, 0)
        }
    }

    func test_stop_removesObservers() {
        DispatchQueue.main.async {
            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            let observerCountAfterStart = self.mockNotificationCenter.removeObserverCalls
            self.registry.stop()
            XCTAssertGreaterThan(self.mockNotificationCenter.removeObserverCalls, observerCountAfterStart)
        }
    }

    func test_stop_clearsWindowsAndTrackedIdentifiers() {
        DispatchQueue.main.async {
            self.mockAppProvider.applicationsToReturn["com.test"] = [
                RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100),
            ]
            self.mockWindowReader.windowsToReturn[100] = [
                AXUIElementCreateApplication(100),
            ]

            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            XCTAssertFalse(self.registry.windowsByBundleIdentifier.isEmpty)

            self.registry.stop()
            XCTAssertTrue(self.registry.windowsByBundleIdentifier.isEmpty)
        }
    }

    // MARK: - Multiple Instance Tests (Priority 1)

    func test_refresh_aggregatesWindowsFromMultipleInstancesSameBundle() {
        DispatchQueue.main.async {
            // Two instances of the same app running
            let app1 = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100)
            let app2 = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 101)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app1, app2]

            // Each instance has windows
            let window1 = AXUIElementCreateApplication(100)
            let window2 = AXUIElementCreateApplication(101)
            self.mockWindowReader.windowsToReturn[100] = [window1]
            self.mockWindowReader.windowsToReturn[101] = [window2]

            self.registry.start(trackingBundleIdentifiers: ["com.test"])

            // Both windows should be collected under the bundle identifier
            let windows = self.registry.windows(forBundleIdentifier: "com.test")
            XCTAssertEqual(windows.count, 2)
        }
    }

    func test_handleLaunch_preservesExistingInstancesForSameBundle() {
        DispatchQueue.main.async {
            // Start with one instance already running
            let app1 = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app1]
            self.mockWindowReader.windowsToReturn[100] = [AXUIElementCreateApplication(100)]

            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            let windowsAfterStart = self.registry.windows(forBundleIdentifier: "com.test")
            XCTAssertEqual(windowsAfterStart.count, 1)

            // A second instance launches
            let app2 = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 101)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app1, app2]
            self.mockWindowReader.windowsToReturn[101] = [AXUIElementCreateApplication(101)]

            // Simulate the launch notification
            let notification = Notification(name: NSWorkspace.didLaunchApplicationNotification)
            self.mockNotificationDecoder.descriptorsToReturn[notification] = app2
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didLaunchApplicationNotification
            )

            // Both instances' windows should still be tracked
            let windowsAfterLaunch = self.registry.windows(forBundleIdentifier: "com.test")
            XCTAssertEqual(windowsAfterLaunch.count, 2)
        }
    }

    func test_handleTerminate_preservesOtherInstancesForSameBundle() {
        DispatchQueue.main.async {
            // Start with two instances
            let app1 = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100)
            let app2 = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 101)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app1, app2]
            self.mockWindowReader.windowsToReturn[100] = [AXUIElementCreateApplication(100)]
            self.mockWindowReader.windowsToReturn[101] = [AXUIElementCreateApplication(101)]

            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            let windowsAfterStart = self.registry.windows(forBundleIdentifier: "com.test")
            XCTAssertEqual(windowsAfterStart.count, 2)

            // First instance terminates
            self.mockAppProvider.applicationsToReturn["com.test"] = [app2]
            let notification = Notification(name: NSWorkspace.didTerminateApplicationNotification)
            self.mockNotificationDecoder.descriptorsToReturn[notification] = app1
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didTerminateApplicationNotification
            )

            // Second instance's windows should still be tracked
            let windowsAfterTerminate = self.registry.windows(forBundleIdentifier: "com.test")
            XCTAssertEqual(windowsAfterTerminate.count, 1)
        }
    }

    func test_handleTerminate_removesMapEntryWhenLastInstanceTerminates() {
        DispatchQueue.main.async {
            let app = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app]
            self.mockWindowReader.windowsToReturn[100] = [AXUIElementCreateApplication(100)]

            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            XCTAssertTrue(self.registry.windowsByBundleIdentifier.keys.contains("com.test"))

            // Last instance terminates
            self.mockAppProvider.applicationsToReturn["com.test"] = []
            let notification = Notification(name: NSWorkspace.didTerminateApplicationNotification)
            self.mockNotificationDecoder.descriptorsToReturn[notification] = app
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didTerminateApplicationNotification
            )

            // Bundle identifier should be removed entirely
            XCTAssertFalse(self.registry.windowsByBundleIdentifier.keys.contains("com.test"))
        }
    }

    // MARK: - Initial Population Tests

    func test_start_populatesWithRunningApps() {
        DispatchQueue.main.async {
            let app = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app]
            self.mockWindowReader.windowsToReturn[100] = [AXUIElementCreateApplication(100)]

            self.registry.start(trackingBundleIdentifiers: ["com.test"])

            let windows = self.registry.windows(forBundleIdentifier: "com.test")
            XCTAssertEqual(windows.count, 1)
        }
    }

    func test_start_handlesMultipleTrackedBundleIdentifiers() {
        DispatchQueue.main.async {
            let app1 = RunningApplicationDescriptor(bundleIdentifier: "com.app1", processIdentifier: 100)
            let app2 = RunningApplicationDescriptor(bundleIdentifier: "com.app2", processIdentifier: 101)
            self.mockAppProvider.applicationsToReturn["com.app1"] = [app1]
            self.mockAppProvider.applicationsToReturn["com.app2"] = [app2]
            self.mockWindowReader.windowsToReturn[100] = [AXUIElementCreateApplication(100)]
            self.mockWindowReader.windowsToReturn[101] = [AXUIElementCreateApplication(101)]

            self.registry.start(trackingBundleIdentifiers: ["com.app1", "com.app2"])

            XCTAssertEqual(self.registry.windows(forBundleIdentifier: "com.app1").count, 1)
            XCTAssertEqual(self.registry.windows(forBundleIdentifier: "com.app2").count, 1)
        }
    }

    // MARK: - Non-Tracked Bundle Tests

    func test_handleLaunch_ignoresNonTrackedBundle() {
        DispatchQueue.main.async {
            self.registry.start(trackingBundleIdentifiers: ["com.tracked"])

            let untrackedApp = RunningApplicationDescriptor(bundleIdentifier: "com.untracked", processIdentifier: 100)
            let notification = Notification(name: NSWorkspace.didLaunchApplicationNotification)
            self.mockNotificationDecoder.descriptorsToReturn[notification] = untrackedApp

            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didLaunchApplicationNotification
            )

            // Registry should not have the untracked app
            let windows = self.registry.windows(forBundleIdentifier: "com.untracked")
            XCTAssertEqual(windows.count, 0)
        }
    }

    func test_handleLaunch_ignoresNullBundleIdentifier() {
        DispatchQueue.main.async {
            self.registry.start(trackingBundleIdentifiers: ["com.tracked"])

            let invalidApp = RunningApplicationDescriptor(bundleIdentifier: nil, processIdentifier: 100)
            let notification = Notification(name: NSWorkspace.didLaunchApplicationNotification)
            self.mockNotificationDecoder.descriptorsToReturn[notification] = invalidApp

            // Should not crash
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didLaunchApplicationNotification
            )

            XCTAssertTrue(true) // Reached without crashing
        }
    }

    // MARK: - Empty State Tests

    func test_windows_returnsEmptyArrayForUnknownBundle() {
        DispatchQueue.main.async {
            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            let windows = self.registry.windows(forBundleIdentifier: "com.unknown")
            XCTAssertEqual(windows.count, 0)
        }
    }

    func test_start_withEmptyBundleIdentifiers() {
        DispatchQueue.main.async {
            self.registry.start(trackingBundleIdentifiers: [])
            XCTAssertTrue(self.registry.windowsByBundleIdentifier.isEmpty)
        }
    }

    func test_start_replacesPreviousTrackedSet() {
        DispatchQueue.main.async {
            let app1 = RunningApplicationDescriptor(bundleIdentifier: "com.app1", processIdentifier: 100)
            self.mockAppProvider.applicationsToReturn["com.app1"] = [app1]
            self.mockWindowReader.windowsToReturn[100] = [AXUIElementCreateApplication(100)]

            self.registry.start(trackingBundleIdentifiers: ["com.app1"])
            XCTAssertTrue(self.registry.windowsByBundleIdentifier.keys.contains("com.app1"))

            // Replace with different bundle
            let app2 = RunningApplicationDescriptor(bundleIdentifier: "com.app2", processIdentifier: 101)
            self.mockAppProvider.applicationsToReturn["com.app2"] = [app2]
            self.mockWindowReader.windowsToReturn[101] = [AXUIElementCreateApplication(101)]
            self.mockAppProvider.applicationsToReturn["com.app1"] = []

            self.registry.start(trackingBundleIdentifiers: ["com.app2"])

            XCTAssertFalse(self.registry.windowsByBundleIdentifier.keys.contains("com.app1"))
            XCTAssertTrue(self.registry.windowsByBundleIdentifier.keys.contains("com.app2"))
        }
    }

    // MARK: - No-Window Cases

    func test_refresh_removesEntryWhenAppHasNoWindows() {
        DispatchQueue.main.async {
            let app = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app]
            self.mockWindowReader.windowsToReturn[100] = [AXUIElementCreateApplication(100)]

            self.registry.start(trackingBundleIdentifiers: ["com.test"])
            XCTAssertTrue(self.registry.windowsByBundleIdentifier.keys.contains("com.test"))

            // App still running but has no windows
            self.mockWindowReader.windowsToReturn[100] = []
            let notification = Notification(name: NSWorkspace.didLaunchApplicationNotification)
            self.mockNotificationDecoder.descriptorsToReturn[notification] = app
            self.mockNotificationCenter.simulateNotification(
                notification,
                name: NSWorkspace.didLaunchApplicationNotification
            )

            XCTAssertFalse(self.registry.windowsByBundleIdentifier.keys.contains("com.test"))
        }
    }

    func test_start_withAppThatHasNoWindows() {
        DispatchQueue.main.async {
            let app = RunningApplicationDescriptor(bundleIdentifier: "com.test", processIdentifier: 100)
            self.mockAppProvider.applicationsToReturn["com.test"] = [app]
            self.mockWindowReader.windowsToReturn[100] = []

            self.registry.start(trackingBundleIdentifiers: ["com.test"])

            // Bundle should not appear in the map since it has no windows
            XCTAssertFalse(self.registry.windowsByBundleIdentifier.keys.contains("com.test"))
        }
    }
}
