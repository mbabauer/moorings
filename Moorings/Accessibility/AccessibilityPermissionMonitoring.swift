/// Small, mockable boundary around Accessibility (TCC) permission state so
/// consumers — app/window enumeration, a future onboarding UI —
/// never call `AXIsProcessTrusted()`/`AXIsProcessTrustedWithOptions`
/// directly. Mirrors the decoupled-hook pattern of `DisplayChangeMonitor`'s
/// `onConfigurationChanged`: this module owns no UI and knows nothing about
/// onboarding, only "what is the current permission state".
protocol AccessibilityPermissionMonitoring: AnyObject {
    /// The most recently determined status. Updated by `refreshStatus()`
    /// and, once `start()` has been called, automatically on every app
    /// activation (TCC grants can be revoked externally at any time).
    var status: AccessibilityPermissionStatus { get }

    /// Begins observing app activation so `status` stays current. Safe to
    /// call more than once.
    func start()

    /// Re-checks trust and functional status right now (does not prompt)
    /// and updates `status`, invoking `onStatusChanged` if it changed.
    @discardableResult
    func refreshStatus() -> AccessibilityPermissionStatus

    /// Triggers the system Accessibility permission dialog via
    /// `AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt: true])`.
    /// Must only be called from an explicit user action (e.g. an onboarding
    /// "Grant Permission" button) — never from a background/periodic check,
    /// per AGENTS.md.
    func requestPermission()
}
