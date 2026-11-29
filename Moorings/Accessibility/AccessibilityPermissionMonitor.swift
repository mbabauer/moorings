import AppKit

// `kAXTrustedCheckOptionPrompt` is an un-audited global `CFString` constant
// in ApplicationServices; `@preconcurrency` suppresses the resulting
// "not concurrency-safe" warning for this known-immutable system constant
// without weakening strict-concurrency checking anywhere else.
@preconcurrency import ApplicationServices
import os

/// Real `AccessibilityPermissionMonitoring` implementation. Registers for
/// `NSApplication.didBecomeActiveNotification` so permission is re-checked
/// on every activation (TCC grants can be revoked externally at any time,
/// per AGENTS.md), and exposes an `onStatusChanged` hook mirroring
/// `DisplayChangeMonitor.onConfigurationChanged`.
///
/// Like `DisplayChangeMonitor`, every call path here (init, `start()`,
/// `stop()`, the notification closure) is only ever exercised from the main
/// thread in practice — `NotificationCenter` is registered with
/// `queue: .main` — so this type is marked `@unchecked Sendable` rather
/// than actor-isolated, which would make it impossible for the plain
/// `NotificationCenter` closure to call instance methods directly.
final class AccessibilityPermissionMonitor: AccessibilityPermissionMonitoring, @unchecked Sendable {
    private(set) var status: AccessibilityPermissionStatus = .notTrusted

    /// Fired whenever `refreshStatus()` observes a change, mirroring
    /// `DisplayChangeMonitor.onConfigurationChanged`'s decoupled-hook shape.
    var onStatusChanged: ((AccessibilityPermissionStatus) -> Void)?

    private let isTrusted: () -> Bool
    private let promptForTrust: () -> Bool
    private let functionalProbe: () -> Bool
    private let logger = Logger(
        subsystem: LoggingSubsystem.bundleIdentifier,
        category: "AccessibilityPermissionMonitor"
    )

    private var activationObserver: NSObjectProtocol?

    init(
        isTrusted: @escaping () -> Bool = AXIsProcessTrusted,
        promptForTrust: @escaping () -> Bool = AccessibilityPermissionMonitor.defaultPromptForTrust,
        functionalProbe: @escaping () -> Bool = AccessibilityFunctionalProbe.probe
    ) {
        self.isTrusted = isTrusted
        self.promptForTrust = promptForTrust
        self.functionalProbe = functionalProbe
    }

    deinit {
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
        }
    }

    /// Begins re-checking `status` on every app activation. Does not itself
    /// perform an initial check — call `refreshStatus()` first if the
    /// caller needs a status before the first activation.
    func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard activationObserver == nil else { return }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshStatus()
        }
    }

    func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
            self.activationObserver = nil
        }
    }

    @discardableResult
    func refreshStatus() -> AccessibilityPermissionStatus {
        dispatchPrecondition(condition: .onQueue(.main))
        let newStatus = resolveStatus()
        if newStatus != status {
            logger.notice("Accessibility permission status changed: \(String(describing: newStatus), privacy: .public)")
            status = newStatus
            onStatusChanged?(newStatus)
        }
        return newStatus
    }

    func requestPermission() {
        dispatchPrecondition(condition: .onQueue(.main))
        _ = promptForTrust()
        refreshStatus()
    }

    /// The cheap `isTrusted()` boolean is always re-checked, since TCC grants
    /// can be revoked externally at any time. The expensive `functionalProbe`
    /// — a synchronous AX IPC round-trip to Finder — is skipped once `status`
    /// is already `.trusted`: if AX is known to be genuinely functional,
    /// re-probing on every single app activation risks blocking the main
    /// thread for the AX messaging timeout should Finder be transiently
    /// busy/unresponsive, for no additional information (a revoked grant will
    /// still be caught by the cheap `isTrusted()` check above on the next
    /// activation).
    private func resolveStatus() -> AccessibilityPermissionStatus {
        guard isTrusted() else { return .notTrusted }
        guard status == .trusted else {
            return functionalProbe() ? .trusted : .trustedButNotFunctional
        }
        return .trusted
    }

    private static func defaultPromptForTrust() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}
