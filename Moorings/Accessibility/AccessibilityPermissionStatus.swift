/// Distinguishes "permission not granted" from the known TCC flakiness
/// where `AXIsProcessTrusted()` reports `true` while real AX calls still
/// silently fail (empty/failed data) until the user re-toggles the
/// permission or reboots — see AGENTS.md's "Permissions" hard constraint.
/// Callers that only need a coarse yes/no gate should use
/// `permitsAccessibilityCalls` rather than switching on every case.
enum AccessibilityPermissionStatus: Equatable {
    /// `AXIsProcessTrusted()` returned `false`. No AX call should be
    /// attempted; UI should direct the user to grant permission.
    case notTrusted

    /// `AXIsProcessTrusted()` returned `true`, but a cheap real AX call
    /// (see `AccessibilityFunctionalProbe`) still failed. UI should guide
    /// the user to re-toggle the permission or restart the app/machine
    /// rather than claiming success.
    case trustedButNotFunctional

    /// `AXIsProcessTrusted()` returned `true` and the functional probe
    /// succeeded. Safe to proceed with AX reads/writes.
    case trusted

    /// `true` only for `.trusted` — `.trustedButNotFunctional` counts as
    /// "not safe to proceed" since real AX calls are known to fail in that
    /// state despite `AXIsProcessTrusted()` reporting success.
    var permitsAccessibilityCalls: Bool {
        self == .trusted
    }
}
