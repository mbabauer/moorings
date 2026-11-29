import AppKit
import Foundation
import os

/// Launches a `WindowRule`'s app when the rule says it should be running
/// but currently isn't, and reports launch progress via
/// `onLaunchStateChanged` for a future overlay to render as its
/// red "state B" border. Rendering itself is out of scope here —
/// this type only ever produces `AppLaunchState` values.
///
/// Reuses `RunningApplicationProviding` (the "is it already
/// running" check) and `RunningApplicationNotificationDecoding` (the same
/// `NSWorkspace.didLaunchApplicationNotification` decoding
/// `AppWindowRegistry` already uses) rather than polling or re-inventing app
/// enumeration. A launch is only considered complete once that notification
/// actually names the launched bundle identifier — a bare "we asked
/// `NSWorkspace` to open it" is not treated as `.launched`.
///
/// Like `DisplayChangeMonitor`/`AppWindowRegistry`, every call path here is
/// only ever exercised from the main thread in practice
/// (`NotificationCenter` is registered with `queue: .main`). The one
/// exception is `openApplication`'s completion handler, whose entry point
/// runs off-main; it immediately hops to `DispatchQueue.main` before
/// touching any state, so no state is ever mutated off the main thread. That
/// is why this type is `@unchecked Sendable` rather than actor-isolated.
final class MissingAppLauncher: @unchecked Sendable {
    /// Fired whenever a launch this instance initiated changes state.
    /// Mirrors `DisplayChangeMonitor.onConfigurationChanged`'s decoupled-hook
    /// shape — this module knows nothing about overlay rendering.
    var onLaunchStateChanged: ((WindowRule, AppLaunchState) -> Void)?

    private let runningApplicationProvider: RunningApplicationProviding
    private let notificationDecoder: RunningApplicationNotificationDecoding
    private let applicationLauncher: ApplicationLaunching
    private let notificationCenter: NotificationCenter
    private let launchTimeout: TimeInterval
    private let scheduler: MainThreadScheduling
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "MissingAppLauncher")

    private struct PendingLaunch {
        /// All rules currently waiting on this bundle identifier's in-flight
        /// launch. Multiple `WindowRule`s can legitimately share a bundle
        /// identifier (disambiguated by `matchTitleRegex` for multi-window
        /// apps — see `SetupProfileBuilder`), so a single in-flight launch
        /// must be able to resolve for all of them, not just the rule that
        /// happened to trigger it.
        var rules: [WindowRule]
        let timeoutHandle: SchedulerCancellable
    }

    /// Keyed by bundle identifier — at most one in-flight `NSWorkspace`
    /// launch request per bundle identifier at a time. A second
    /// `launchIfNeeded` call for a bundle identifier that already has a
    /// pending launch does not issue a duplicate launch request; instead its
    /// rule is appended to the existing `PendingLaunch.rules`, so it still
    /// receives every subsequent `onLaunchStateChanged` callback.
    private var pendingLaunches: [String: PendingLaunch] = [:]
    private var launchObserver: NSObjectProtocol?

    init(
        runningApplicationProvider: RunningApplicationProviding = WorkspaceRunningApplicationProvider(),
        notificationDecoder: RunningApplicationNotificationDecoding = WorkspaceAppNotificationDecoder(),
        applicationLauncher: ApplicationLaunching = WorkspaceApplicationLauncher(),
        notificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        launchTimeout: TimeInterval = 15,
        scheduler: MainThreadScheduling = MainQueueScheduler()
    ) {
        self.runningApplicationProvider = runningApplicationProvider
        self.notificationDecoder = notificationDecoder
        self.applicationLauncher = applicationLauncher
        self.notificationCenter = notificationCenter
        self.launchTimeout = launchTimeout
        self.scheduler = scheduler
    }

    deinit {
        if let launchObserver {
            notificationCenter.removeObserver(launchObserver)
        }
    }

    /// Launches `rule`'s app if, and only if, the rule itself asks for it
    /// (`shouldBeRunning && launchIfMissing`) and no instance of it is
    /// currently running. Respects user intent per AGENTS.md: this method
    /// never launches anything the rule didn't explicitly opt into. A
    /// second call for a bundle identifier that already has a launch
    /// pending does not issue a duplicate launch request — `rule` is instead
    /// appended to the existing `PendingLaunch` so it still receives its own
    /// `.launching` callback now and the eventual resolution later.
    func launchIfNeeded(rule: WindowRule) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard rule.shouldBeRunning, rule.launchIfMissing else { return }
        if pendingLaunches[rule.bundleIdentifier] != nil {
            pendingLaunches[rule.bundleIdentifier]?.rules.append(rule)
            onLaunchStateChanged?(rule, .launching)
            return
        }
        guard runningApplicationProvider.runningApplications(withBundleIdentifier: rule.bundleIdentifier).isEmpty else {
            return
        }
        guard let url = applicationLauncher.urlForApplication(withBundleIdentifier: rule.bundleIdentifier) else {
            logger
                .error(
                    "No installed application found for bundle identifier \(rule.bundleIdentifier, privacy: .public)"
                )
            onLaunchStateChanged?(rule, .failed(.applicationURLNotFound))
            return
        }

        beginWaiting(for: rule)
        onLaunchStateChanged?(rule, .launching)
        let bundleIdentifier = rule.bundleIdentifier
        applicationLauncher.openApplication(at: url) { [weak self] error in
            guard let self else { return }
            DispatchQueue.main.async {
                self.handleOpenApplicationResult(bundleIdentifier: bundleIdentifier, error: error)
            }
        }
    }

    func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        if let launchObserver {
            notificationCenter.removeObserver(launchObserver)
            self.launchObserver = nil
        }
        for pending in pendingLaunches.values {
            pending.timeoutHandle.cancel()
        }
        pendingLaunches = [:]
    }

    /// `error == nil` means the launch *request* succeeded — that only
    /// means macOS accepted the request, not that the app has started, so
    /// no state change is reported here. `handleLaunchNotification`/the
    /// timeout handle are what eventually resolve this pending launch to
    /// `.launched` or `.failed(.timedOut)`.
    private func handleOpenApplicationResult(bundleIdentifier: String, error: Error?) {
        guard let error else { return }
        fail(bundleIdentifier: bundleIdentifier, reason: .openApplicationFailed(error.localizedDescription))
    }

    private func beginWaiting(for rule: WindowRule) {
        registerLaunchObserverIfNeeded()
        let bundleIdentifier = rule.bundleIdentifier
        let timeoutHandle = scheduler.schedule(after: launchTimeout) { [weak self] in
            self?.fail(bundleIdentifier: bundleIdentifier, reason: .timedOut)
        }
        pendingLaunches[bundleIdentifier] = PendingLaunch(rules: [rule], timeoutHandle: timeoutHandle)
    }

    private func registerLaunchObserverIfNeeded() {
        guard launchObserver == nil else { return }
        launchObserver = notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleLaunchNotification(notification)
        }
    }

    private func handleLaunchNotification(_ notification: Notification) {
        guard let descriptor = notificationDecoder.descriptor(from: notification),
              let bundleIdentifier = descriptor.bundleIdentifier,
              let pending = pendingLaunches[bundleIdentifier] else {
            return
        }
        pending.timeoutHandle.cancel()
        pendingLaunches.removeValue(forKey: bundleIdentifier)
        logger.notice("Launched missing app: \(bundleIdentifier, privacy: .public)")
        for pendingRule in pending.rules {
            onLaunchStateChanged?(pendingRule, .launched)
        }
    }

    /// Safe to call even when no pending entry exists for `bundleIdentifier`
    /// — `removeValue(forKey:)` simply returns `nil` in that case and only
    /// the failure is logged, since there is no accumulated rule list left
    /// to fan a callback out to.
    private func fail(bundleIdentifier: String, reason: AppLaunchFailureReason) {
        logger
            .error(
                """
                Launch failed for \(bundleIdentifier, privacy: .public): \(String(describing: reason), privacy: .public)
                """
            )
        guard let pending = pendingLaunches.removeValue(forKey: bundleIdentifier) else { return }
        pending.timeoutHandle.cancel()
        for pendingRule in pending.rules {
            onLaunchStateChanged?(pendingRule, .failed(reason))
        }
    }
}
