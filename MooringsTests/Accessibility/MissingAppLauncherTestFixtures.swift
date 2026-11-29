import XCTest
@testable import Moorings

// MARK: - Mock RunningApplicationProviding

final class MockLauncherAppProvider: RunningApplicationProviding {
    var applicationsToReturn: [String: [RunningApplicationDescriptor]] = [:]

    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningApplicationDescriptor] {
        applicationsToReturn[bundleIdentifier] ?? []
    }

    func allRunningApplications() -> [RunningApplicationDescriptor] {
        applicationsToReturn.values.flatMap { $0 }
    }
}

// MARK: - Mock RunningApplicationNotificationDecoding

final class MockLauncherNotificationDecoder: RunningApplicationNotificationDecoding {
    var descriptorsToReturn: [Notification: RunningApplicationDescriptor?] = [:]

    func descriptor(from notification: Notification) -> RunningApplicationDescriptor? {
        descriptorsToReturn[notification].flatMap { $0 }
    }
}

// MARK: - Mock ApplicationLaunching

final class MockApplicationLauncher: ApplicationLaunching {
    var urlsToReturn: [String: URL] = [:]
    var shouldFailOnOpen: [String: Error] = [:]
    var openApplicationCalls: [(bundleIdentifier: String, url: URL)] = []
    var openApplicationCompletions: [String: @Sendable (Error?) -> Void] = [:]

    func urlForApplication(withBundleIdentifier bundleIdentifier: String) -> URL? {
        urlsToReturn[bundleIdentifier]
    }

    func openApplication(at url: URL, completion: @escaping @Sendable (Error?) -> Void) {
        // Extract bundle identifier from URL if possible, or use the full path
        let bundleIdentifier = url.deletingPathExtension().lastPathComponent
        openApplicationCalls.append((bundleIdentifier: bundleIdentifier, url: url))
        openApplicationCompletions[bundleIdentifier] = completion

        // Call completion on the main thread immediately after this function returns
        // This simulates the NSWorkspace behavior of calling completion after the request is dispatched
        let error = shouldFailOnOpen[bundleIdentifier]
        // Use a very small delay to ensure this runs before the timeout
        DispatchQueue.main.async(qos: .userInitiated) {
            completion(error)
        }
    }
}

// MARK: - Mock NotificationCenter

final class MissingAppLauncherMockNotificationCenter: NotificationCenter {
    var addObserverCalls: [(name: NSNotification.Name, block: (Notification) -> Void)] = []
    var removeObserverCalls: Int = 0

    override func addObserver(
        forName name: NSNotification.Name?,
        object obj: Any?,
        queue: OperationQueue?,
        using block: @escaping (Notification) -> Void
    ) -> NSObjectProtocol {
        if let name {
            addObserverCalls.append((name: name, block: block))
        }
        return NSObject()
    }

    override func removeObserver(_ observer: Any) {
        removeObserverCalls += 1
    }

    func simulateNotification(_ notification: Notification, name: NSNotification.Name) {
        let matching = addObserverCalls.filter { $0.name == name }
        for call in matching {
            call.block(notification)
        }
    }
}

class MissingAppLauncherTestCase: XCTestCase {
    var launcher: MissingAppLauncher!
    var mockAppProvider: MockLauncherAppProvider!
    var mockNotificationDecoder: MockLauncherNotificationDecoder!
    var mockApplicationLauncher: MockApplicationLauncher!
    var mockNotificationCenter: MissingAppLauncherMockNotificationCenter!
    var launchStateChanges: [(rule: WindowRule, state: AppLaunchState)] = []

    override func setUp() {
        super.setUp()
        mockAppProvider = MockLauncherAppProvider()
        mockNotificationDecoder = MockLauncherNotificationDecoder()
        mockApplicationLauncher = MockApplicationLauncher()
        mockNotificationCenter = MissingAppLauncherMockNotificationCenter()
        launchStateChanges = []

        launcher = makeLauncher(launchTimeout: 1.0)

        launcher.onLaunchStateChanged = { [weak self] rule, state in
            self?.launchStateChanges.append((rule: rule, state: state))
        }
    }

    override func tearDown() {
        super.tearDown()
        launcher.stop()
    }

    func makeLauncher(
        launchTimeout: TimeInterval,
        scheduler: MainThreadScheduling = MainQueueScheduler()
    ) -> MissingAppLauncher {
        MissingAppLauncher(
            runningApplicationProvider: mockAppProvider,
            notificationDecoder: mockNotificationDecoder,
            applicationLauncher: mockApplicationLauncher,
            notificationCenter: mockNotificationCenter,
            launchTimeout: launchTimeout,
            scheduler: scheduler
        )
    }

    func makeLaunchRule(
        bundleIdentifier: String,
        matchTitleRegex: String? = nil,
        targetDisplayUUID: String = "UUID-1",
        position: CGPoint = .zero
    ) -> WindowRule {
        WindowRule(
            bundleIdentifier: bundleIdentifier,
            matchTitleRegex: matchTitleRegex,
            targetDisplayUUID: targetDisplayUUID,
            position: position,
            size: CGSize(width: 800, height: 600),
            shouldBeRunning: true,
            launchIfMissing: true
        )
    }

    /// Registers a launch descriptor for the returned notification so the
    /// mock decoder resolves it to `bundleIdentifier`.
    func stubLaunchNotification(bundleIdentifier: String) -> Notification {
        let notification = Notification(name: NSWorkspace.didLaunchApplicationNotification)
        let descriptor = RunningApplicationDescriptor(bundleIdentifier: bundleIdentifier, processIdentifier: 100)
        mockNotificationDecoder.descriptorsToReturn[notification] = descriptor
        return notification
    }
}
