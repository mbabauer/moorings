import AppKit
import CoreGraphics
import os

/// Registers and removes the CoreGraphics display reconfiguration callback.
/// Injectable so tests never register a real CG callback.
protocol DisplayReconfigurationRegistering {
    /// Registers `callback` with `userInfo`; returns the CG result
    /// (`.success` means the callback will fire and `remove` must be paired).
    func register(
        _ callback: @escaping CGDisplayReconfigurationCallBack,
        userInfo: UnsafeMutableRawPointer?
    ) -> CGError

    /// Removes a previously registered callback/`userInfo` pair.
    func remove(_ callback: @escaping CGDisplayReconfigurationCallBack, userInfo: UnsafeMutableRawPointer?)
}

struct CGDisplayReconfigurationRegistrar: DisplayReconfigurationRegistering {
    func register(
        _ callback: @escaping CGDisplayReconfigurationCallBack,
        userInfo: UnsafeMutableRawPointer?
    ) -> CGError {
        CGDisplayRegisterReconfigurationCallback(callback, userInfo)
    }

    func remove(_ callback: @escaping CGDisplayReconfigurationCallBack, userInfo: UnsafeMutableRawPointer?) {
        CGDisplayRemoveReconfigurationCallback(callback, userInfo)
    }
}

/// Watches for display configuration changes via
/// `NSApplication.didChangeScreenParametersNotification`,
/// `CGDisplayRegisterReconfigurationCallback`, and
/// `NSWorkspace.didWakeNotification`; coalesces the (frequently duplicate)
/// events from all three paths with a debounce; and publishes the resulting
/// composite `DisplayConfigurationSignature` via `onConfigurationChanged`.
///
/// **Begin/end bracketing.** Per Apple's documented
/// `CGDisplayChangeSummaryFlags` semantics, the reconfiguration callback
/// fires *twice* per change: once with `.beginConfigurationFlag` set,
/// announcing the change is about to happen (geometry at this point is still
/// the *old* configuration, mid-transition), and once more, without that
/// flag, after the change has completed. Reacting only to the second
/// (no-flag) call — as `reconfigurationCallback` does — is required to avoid
/// reading transient, not-yet-final geometry.
///
/// **Clamshell mode.** Closing the lid with an external display attached
/// causes the built-in display to drop out of `CGGetActiveDisplayList`,
/// which surfaces through the ordinary reconfiguration-callback path like
/// any other display disconnect. There is no dedicated clamshell code path
/// here by design — see `DisplayConfigurationSignature` for the reasoning.
///
/// **Sleep/wake.** Some sleep/wake cycles do not reliably re-fire a CG
/// reconfiguration callback even though the display set should be
/// re-validated (e.g. an external display that silently dropped off during
/// sleep). `NSWorkspace.didWakeNotification` is therefore also wired to
/// force a re-evaluation through the same debounced path.
///
/// **Thrashing.** Rapid connect/disconnect events (from any of the three
/// sources above) are coalesced by `scheduleEvaluation` cancelling any
/// pending work item and rescheduling — only the last event within
/// `debounceInterval` actually triggers an evaluation.
///
/// The CG callback is a plain C function pointer and cannot capture a Swift
/// closure, so `self` is threaded through as a retained `Unmanaged` pointer
/// via `userInfo`, per AGENTS.md. All public entry points and the callback
/// trampoline are only ever invoked from the main thread in practice
/// (`NotificationCenter` is registered with `queue: .main`; the CG
/// trampoline hops to main before touching any state), so this type is
/// marked `@unchecked Sendable` rather than actor-isolated — actor
/// isolation would make it impossible to call instance methods directly
/// from the nonisolated C callback trampoline.
final class DisplayChangeMonitor: @unchecked Sendable {
    private let reader: DisplayConfigurationReading
    private let debounceInterval: TimeInterval
    private let scheduler: MainThreadScheduling
    private let notificationCenter: NotificationCenter
    private let workspaceNotificationCenter: NotificationCenter
    private let callbackRegistrar: DisplayReconfigurationRegistering
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "DisplayChangeMonitor")

    /// Fired once per debounced (or manually forced) evaluation with the
    /// current composite signature. Intentionally decoupled from any
    /// profile-matching consumer — this module knows nothing about
    /// profiles, only "the display set changed, here is its signature".
    var onConfigurationChanged: ((DisplayConfigurationSignature) -> Void)?

    private var debounceHandle: SchedulerCancellable?
    private var notificationObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var reconfigurationContext: UnsafeMutableRawPointer?
    /// Main-confined. Blocks the CG trampoline queued on main before `stop()`
    /// can still arrive afterwards; this flag lets them be dropped. Tracks
    /// "explicitly stopped" rather than "started" so a never-started monitor
    /// still schedules when driven directly (tests, manual evaluation).
    private var isStopped = false

    init(
        reader: DisplayConfigurationReading = CGDisplayConfigurationReader(),
        debounceInterval: TimeInterval = 0.4,
        scheduler: MainThreadScheduling = MainQueueScheduler(),
        notificationCenter: NotificationCenter = .default,
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        callbackRegistrar: DisplayReconfigurationRegistering = CGDisplayReconfigurationRegistrar()
    ) {
        self.reader = reader
        self.debounceInterval = debounceInterval
        self.scheduler = scheduler
        self.notificationCenter = notificationCenter
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.callbackRegistrar = callbackRegistrar
    }

    /// While the reconfiguration callback is registered, `start()` holds a
    /// retain on `self` (`passRetained`), so deinit can only run after
    /// `stop()` or a failed registration; the context branch below is a
    /// defensive backstop, not the normal cleanup path.
    deinit {
        if let observer = notificationObserver {
            notificationCenter.removeObserver(observer)
        }
        if let observer = wakeObserver {
            workspaceNotificationCenter.removeObserver(observer)
        }
        if let context = reconfigurationContext {
            callbackRegistrar.remove(Self.reconfigurationCallback, userInfo: context)
            Unmanaged<DisplayChangeMonitor>.fromOpaque(context).release()
        }
    }

    func start() {
        guard notificationObserver == nil else { return }
        isStopped = false
        notificationObserver = notificationCenter.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleEvaluation(source: "NSApplication notification")
        }

        wakeObserver = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.scheduleEvaluation(source: "NSWorkspace wake notification")
        }

        let context = Unmanaged.passRetained(self).toOpaque()
        let result = callbackRegistrar.register(Self.reconfigurationCallback, userInfo: context)
        if result == .success {
            reconfigurationContext = context
        } else {
            // Registration failed: balance the retain now since the
            // callback that would otherwise release it will never fire.
            Unmanaged<DisplayChangeMonitor>.fromOpaque(context).release()
            logger.error("Failed to register CGDisplayRegisterReconfigurationCallback: \(result.rawValue)")
        }
    }

    func stop() {
        isStopped = true
        if let observer = notificationObserver {
            notificationCenter.removeObserver(observer)
            notificationObserver = nil
        }
        if let observer = wakeObserver {
            workspaceNotificationCenter.removeObserver(observer)
            wakeObserver = nil
        }
        if let context = reconfigurationContext {
            callbackRegistrar.remove(Self.reconfigurationCallback, userInfo: context)
            Unmanaged<DisplayChangeMonitor>.fromOpaque(context).release()
            reconfigurationContext = nil
        }
        debounceHandle?.cancel()
        debounceHandle = nil
    }

    /// Evaluates the current signatures immediately, bypassing the debounce
    /// — for manual and test-driven evaluation.
    func logCurrentSignaturesNow() {
        evaluateConfiguration(source: "manual request")
    }

    /// Funnel for CG reconfiguration events (the C trampoline calls this on
    /// main). Ignores the `.beginConfigurationFlag` pass; internal so tests
    /// can simulate a CG event without CoreGraphics.
    func handleReconfiguration(flags: CGDisplayChangeSummaryFlags) {
        guard !isStopped, !flags.contains(.beginConfigurationFlag) else { return }
        scheduleEvaluation(source: "CGDisplayReconfiguration callback")
    }

    private func scheduleEvaluation(source: String) {
        guard !isStopped else { return }
        debounceHandle?.cancel()
        debounceHandle = scheduler.schedule(after: debounceInterval) { [weak self] in
            self?.evaluateConfiguration(source: source)
        }
    }

    private func evaluateConfiguration(source: String) {
        // `reader.currentDisplaySignatures()` reads `NSScreen.screens`, which
        // requires main-thread access. Every current call path happens to
        // already be on main, but nothing enforces that at this call site
        // and this type is `@unchecked Sendable`, not actor-isolated — fail
        // loudly in debug builds instead of risking a future off-main crash.
        dispatchPrecondition(condition: .onQueue(.main))
        let signatures = reader.currentDisplaySignatures()
        let composite = DisplayConfigurationSignature(displays: signatures)
        logger.notice(
            """
            Display configuration changed (\(source, privacy: .public)): \
            \(signatures.count) display(s), stableID=\(composite.stableID, privacy: .public)
            """
        )
        for signature in signatures {
            // `description` embeds `CGDisplaySerialNumber`, a real hardware
            // identifier — more sensitive than typical debug output, so it
            // must not be logged as `.public`.
            logger.notice("  \(signature.description, privacy: .private)")
        }
        onConfigurationChanged?(composite)
    }

    private static let reconfigurationCallback: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
        guard let userInfo else { return }
        // Filter here as well as in `handleReconfiguration` to skip the main
        // hop for the begin pass (transient mid-change geometry).
        guard !flags.contains(.beginConfigurationFlag) else { return }
        let monitor = Unmanaged<DisplayChangeMonitor>.fromOpaque(userInfo).takeUnretainedValue()
        // CGDisplayRegisterReconfigurationCallback documents no thread
        // guarantee for this trampoline, so hop to main explicitly before
        // touching any of `monitor`'s non-synchronized state.
        DispatchQueue.main.async {
            monitor.handleReconfiguration(flags: flags)
        }
    }
}
