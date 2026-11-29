import AppKit
import ApplicationServices
import os

/// Maintains a live `{ bundleIdentifier: [AXUIElement] }` map for a
/// caller-chosen set of "tracked" bundle identifiers, kept current by
/// subscribing to `NSWorkspace.didLaunchApplicationNotification` /
/// `didTerminateApplicationNotification` rather than by re-enumerating
/// every running app on every query.
///
/// Like `DisplayChangeMonitor`/`AccessibilityPermissionMonitor`, every call
/// path here is only ever exercised from the main thread in practice
/// (`NotificationCenter` is registered with `queue: .main`), so this type
/// is `@unchecked Sendable` rather than actor-isolated.
final class AppWindowRegistry: @unchecked Sendable {
    private(set) var windowsByBundleIdentifier: [String: [AXUIElement]] = [:]

    private var trackedBundleIdentifiers: Set<String> = []

    private let runningApplicationProvider: RunningApplicationProviding
    private let windowReader: AXApplicationWindowReading
    private let notificationDecoder: RunningApplicationNotificationDecoding
    private let notificationCenter: NotificationCenter
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "AppWindowRegistry")

    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?

    init(
        windowReader: AXApplicationWindowReading,
        runningApplicationProvider: RunningApplicationProviding = WorkspaceRunningApplicationProvider(),
        notificationDecoder: RunningApplicationNotificationDecoding = WorkspaceAppNotificationDecoder(),
        notificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter
    ) {
        self.windowReader = windowReader
        self.runningApplicationProvider = runningApplicationProvider
        self.notificationDecoder = notificationDecoder
        self.notificationCenter = notificationCenter
    }

    deinit {
        removeObservers()
    }

    /// Populates the map with any already-running instances of
    /// `bundleIdentifiers`, then keeps it current via launch/terminate
    /// notifications. Calling this again replaces the tracked set (apps no
    /// longer listed are dropped from the map).
    func start(trackingBundleIdentifiers bundleIdentifiers: Set<String>) {
        dispatchPrecondition(condition: .onQueue(.main))
        trackedBundleIdentifiers = bundleIdentifiers
        windowsByBundleIdentifier = windowsByBundleIdentifier.filter { bundleIdentifiers.contains($0.key) }
        for bundleIdentifier in bundleIdentifiers {
            refresh(bundleIdentifier: bundleIdentifier)
        }
        registerObservers()
    }

    func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        removeObservers()
        trackedBundleIdentifiers = []
        windowsByBundleIdentifier = [:]
    }

    func windows(forBundleIdentifier bundleIdentifier: String) -> [AXUIElement] {
        dispatchPrecondition(condition: .onQueue(.main))
        return windowsByBundleIdentifier[bundleIdentifier] ?? []
    }

    private func registerObservers() {
        guard launchObserver == nil else { return }
        launchObserver = notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleLaunch(notification)
        }
        terminateObserver = notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleTerminate(notification)
        }
    }

    private func removeObservers() {
        if let launchObserver {
            notificationCenter.removeObserver(launchObserver)
        }
        if let terminateObserver {
            notificationCenter.removeObserver(terminateObserver)
        }
        launchObserver = nil
        terminateObserver = nil
    }

    /// Re-derives the full window set for this bundle identifier via
    /// `refresh(bundleIdentifier:)` rather than overwriting the map with only
    /// the just-launched instance's windows — apps with multiple running
    /// instances sharing a bundle ID would otherwise have any other
    /// instance's already-tracked windows silently discarded.
    private func handleLaunch(_ notification: Notification) {
        guard let bundleIdentifier = trackedBundleIdentifier(from: notification) else { return }
        refresh(bundleIdentifier: bundleIdentifier)
        logger.notice("Tracked app launched: \(bundleIdentifier, privacy: .public)")
    }

    /// Re-derives the full window set for this bundle identifier via
    /// `refresh(bundleIdentifier:)` rather than deleting the map entry
    /// outright — deleting would wipe out windows belonging to any other
    /// still-running instance of this bundle ID. `refresh` naturally leaves
    /// no entry behind once zero instances remain (see its implementation).
    private func handleTerminate(_ notification: Notification) {
        guard let bundleIdentifier = trackedBundleIdentifier(from: notification) else { return }
        refresh(bundleIdentifier: bundleIdentifier)
        logger.notice("Tracked app terminated: \(bundleIdentifier, privacy: .public)")
    }

    /// Decodes `notification` and returns its bundle identifier only if that
    /// bundle identifier is one this registry is tracking — centralizes the
    /// "decode, then filter to tracked" guard shared by both handlers. Both
    /// handlers re-derive their window set via `refresh(bundleIdentifier:)`
    /// rather than the notification's own pid, so no pid needs to be
    /// returned here.
    private func trackedBundleIdentifier(from notification: Notification) -> String? {
        guard let descriptor = notificationDecoder.descriptor(from: notification),
              let bundleIdentifier = descriptor.bundleIdentifier,
              trackedBundleIdentifiers.contains(bundleIdentifier) else {
            return nil
        }
        return bundleIdentifier
    }

    /// Re-derives the full window set for `bundleIdentifier` from scratch by
    /// querying every currently-running instance of it, rather than trusting
    /// any single pid — this is what makes `refresh` safe to call from both
    /// `start()` and the launch/terminate handlers regardless of how many
    /// instances of a shared bundle ID are running. If zero instances remain
    /// (e.g. the last one just terminated), `windows` is empty and the map
    /// entry is removed entirely rather than left behind as an empty array.
    private func refresh(bundleIdentifier: String) {
        let descriptors = runningApplicationProvider.runningApplications(withBundleIdentifier: bundleIdentifier)
        let windows = descriptors.flatMap { windowReader.windows(forProcessIdentifier: $0.processIdentifier) }
        if windows.isEmpty {
            windowsByBundleIdentifier.removeValue(forKey: bundleIdentifier)
        } else {
            windowsByBundleIdentifier[bundleIdentifier] = windows
        }
    }
}
