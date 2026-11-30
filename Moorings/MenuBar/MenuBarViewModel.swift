import Combine
import Foundation

@MainActor protocol SetupSessionControlling: AnyObject {
    var isActive: Bool { get }

    func enter() -> SetupSession.EnterResult
    func exit() -> SetupSession.ExitResult
}

extension SetupSession: SetupSessionControlling {}

protocol DisplayChangeObserving: AnyObject {
    var onConfigurationChanged: ((DisplayConfigurationSignature) -> Void)? { get set }

    func start()
}

extension DisplayChangeMonitor: DisplayChangeObserving {}

enum MenuBarText {
    static let enterSetup = "Enter Setup Mode"
    static let exitSetup = "Exit Setup Mode (Save)"
    static let accessibilityNeeded = "Accessibility access is needed first."
    static let noWindows = "No windows found to set up."
    static let unchanged = "No changes to save."
    static let displaysChanged = "Displays changed during setup, so nothing was saved."
    static let saveFailed = "Couldn't save the layout."
    static let loadFailed = "Couldn't read the saved layouts, so nothing was saved."
    static let alreadyInPlace = "Windows are already in place."
    static let noProfile = "No saved layout for these displays."
    static let ambiguous = "More than one saved layout matches these displays."
    static let exitSetupFirst = "Exit setup mode first."
    static let statusNotTrusted = "Accessibility access needed"
    static let statusNotFunctional = "Accessibility isn't responding. Try re-granting access."
}

@MainActor final class MenuBarViewModel: ObservableObject {
    /// While trust is granted but AX doesn't respond, each refresh runs a
    /// synchronous probe of Finder, so polling backs off to avoid stalling.
    static let unresponsivePollInterval: TimeInterval = 30
    @Published private(set) var isSetupActive: Bool
    @Published private(set) var accessibilityStatus: AccessibilityPermissionStatus
    @Published private(set) var statusMessage: String?

    var setupButtonTitle: String {
        isSetupActive ? MenuBarText.exitSetup : MenuBarText.enterSetup
    }

    var canUseAccessibility: Bool {
        accessibilityStatus.permitsAccessibilityCalls
    }

    /// `nil` when Accessibility is usable and no banner is needed.
    var accessibilityStatusText: String? {
        switch accessibilityStatus {
        case .notTrusted: MenuBarText.statusNotTrusted
        case .trustedButNotFunctional: MenuBarText.statusNotFunctional
        case .trusted: nil
        }
    }

    private let permissionMonitor: AccessibilityPermissionMonitoring
    private let setupSession: SetupSessionControlling
    private let restorer: WindowRestoring
    private let displayMonitor: DisplayChangeObserving
    private let scheduler: MainThreadScheduling
    private let restoresAutomatically: Bool
    private let restoresOnLaunch: () -> Bool
    private let permissionPollInterval: TimeInterval
    private let openAccessibilitySettings: () -> Void
    private let showOptions: () -> Void
    private let terminate: () -> Void
    private var pollHandle: SchedulerCancellable?
    private var hasStarted = false

    init(
        permissionMonitor: AccessibilityPermissionMonitoring,
        setupSession: SetupSessionControlling,
        restorer: WindowRestoring,
        displayMonitor: DisplayChangeObserving,
        scheduler: MainThreadScheduling,
        restoresAutomatically: Bool,
        restoresOnLaunch: @escaping () -> Bool = { true },
        permissionPollInterval: TimeInterval = 2,
        openAccessibilitySettings: @escaping () -> Void,
        openOptions: @escaping () -> Void = {},
        terminate: @escaping () -> Void
    ) {
        self.permissionMonitor = permissionMonitor
        self.setupSession = setupSession
        self.restorer = restorer
        self.displayMonitor = displayMonitor
        self.scheduler = scheduler
        self.restoresAutomatically = restoresAutomatically
        self.restoresOnLaunch = restoresOnLaunch
        self.permissionPollInterval = permissionPollInterval
        self.openAccessibilitySettings = openAccessibilitySettings
        showOptions = openOptions
        self.terminate = terminate
        isSetupActive = setupSession.isActive
        accessibilityStatus = permissionMonitor.status
    }

    /// Idempotent. Never prompts for permission; that only happens from the menu.
    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        permissionMonitor.start()
        publish(permissionMonitor.refreshStatus())
        displayMonitor.start()
        displayMonitor.onConfigurationChanged = { [weak self] signature in
            // The monitor delivers on the main queue.
            MainActor.assumeIsolated {
                guard let self, self.restoresAutomatically else { return }
                self.publish(self.permissionMonitor.refreshStatus())
                guard self.canUseAccessibility else { return }
                self.restorer.restore(for: signature)
            }
        }
        if restoresAutomatically, restoresOnLaunch(), canUseAccessibility {
            restorer.restoreNow()
        }
        schedulePoll()
    }

    func toggleSetup() {
        if setupSession.isActive {
            // Exiting must work even if permission was revoked meanwhile.
            statusMessage = message(for: setupSession.exit())
        } else {
            publish(permissionMonitor.refreshStatus())
            guard canUseAccessibility else {
                statusMessage = MenuBarText.accessibilityNeeded
                return
            }
            // Setup opens on the saved layout: a locked window moved since saving
            // snaps back first, otherwise exit would re-save its drifted frame.
            restorer.restoreNow()
            statusMessage = message(for: setupSession.enter())
        }
        isSetupActive = setupSession.isActive
    }

    func requestAccessibility() {
        permissionMonitor.requestPermission()
        openAccessibilitySettings()
    }

    func restoreNow() {
        publish(permissionMonitor.refreshStatus())
        guard canUseAccessibility else {
            statusMessage = MenuBarText.accessibilityNeeded
            return
        }
        statusMessage = message(for: restorer.restoreNow())
    }

    func openOptions() {
        showOptions()
    }

    func quit() {
        terminate()
    }

    private func publish(_ status: AccessibilityPermissionStatus) {
        if accessibilityStatus != status {
            accessibilityStatus = status
            // A message like "access is needed first" no longer describes the state.
            statusMessage = nil
        }
    }

    private func schedulePoll() {
        let interval = accessibilityStatus == .trustedButNotFunctional
            ? Self.unresponsivePollInterval
            : permissionPollInterval
        pollHandle = scheduler.schedule(after: interval) { [weak self] in
            // The scheduler contract is main-queue delivery.
            MainActor.assumeIsolated { self?.pollTick() }
        }
    }

    /// AX trust can be granted while the app runs and no notification
    /// announces it, so poll to unlock the menu and restore once access arrives
    /// (when the launch restore is enabled). This runs on every grant, so access
    /// revoked and granted again mid-session restores again too.
    private func pollTick() {
        let wasPermitted = canUseAccessibility
        publish(permissionMonitor.refreshStatus())
        if !wasPermitted, canUseAccessibility, restoresAutomatically, restoresOnLaunch() {
            statusMessage = message(for: restorer.restoreNow())
        }
        schedulePoll()
    }

    private func message(for result: SetupSession.EnterResult) -> String? {
        switch result {
        case .started, .alreadyActive: nil
        case .noWindows: MenuBarText.noWindows
        }
    }

    private func message(for result: SetupSession.ExitResult) -> String? {
        switch result {
        case let .saved(count): "Saved \(count) locked \(count == 1 ? "window" : "windows")."
        case .unchanged: MenuBarText.unchanged
        case .noDisplays, .displaysChanged: MenuBarText.displaysChanged
        case .saveFailed: MenuBarText.saveFailed
        case .loadFailed: MenuBarText.loadFailed
        case .notActive: nil
        }
    }

    private func message(for result: RestoreResult) -> String? {
        switch result {
        case let .restored(summary): message(for: summary)
        case .noProfile: MenuBarText.noProfile
        case .ambiguous: MenuBarText.ambiguous
        case .setupActive: MenuBarText.exitSetupFirst
        case .disabled: nil
        }
    }

    private func message(for summary: RestoreSummary) -> String {
        guard summary.applied > 0 || summary.failed > 0 else { return MenuBarText.alreadyInPlace }
        var text = "Restored \(summary.applied) \(summary.applied == 1 ? "window" : "windows")."
        if summary.failed > 0 {
            text += " \(summary.failed) couldn't be moved."
        }
        return text
    }
}
