import AppKit
import ApplicationServices

/// Detects the documented TCC flakiness where `AXIsProcessTrusted()` reports
/// `true` but AX calls still silently fail until the user re-toggles the
/// permission or reboots (AGENTS.md "Permissions"). Performs one cheap,
/// known-safe AX read — `kAXWindowsAttribute` on Finder, which is
/// effectively always running — and treats an AX failure as "trusted but
/// not functional yet". A successful read of an *empty* windows array (e.g.
/// Finder has no windows open) still counts as functional: the AX call
/// itself succeeded, which is the only thing this probe is checking.
///
/// Deliberately not behind a protocol like `WindowGeometryControlling`:
/// this is thin, one-shot glue with no branching logic worth unit testing
/// in isolation (mirrors `AXWindowLocator`'s reasoning). Callers that need
/// to mock this behavior (e.g. `AccessibilityPermissionMonitor`) inject it
/// as a plain closure instead.
enum AccessibilityFunctionalProbe {
    private static let probeBundleIdentifier = "com.apple.finder"

    /// Bounds the one-shot AX call below so an unresponsive Finder blocks
    /// the caller for at most this long rather than the (multi-second,
    /// undocumented-length) default AX messaging timeout. `element`-scoped
    /// via `AXUIElementSetMessagingTimeout` — there is no global/per-call
    /// timeout knob for `AXUIElementCopyAttributeValue` itself, but the
    /// timeout set on an `AXUIElement` does apply to calls made through it.
    private static let messagingTimeoutSeconds: Float = 1.5

    static func probe() -> Bool {
        let candidates = NSRunningApplication.runningApplications(withBundleIdentifier: probeBundleIdentifier)
        guard let app = candidates.first else {
            // Finder not running is exceptionally unlikely but is an
            // environment quirk unrelated to TCC flakiness — don't fail the
            // probe on it.
            return true
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, messagingTimeoutSeconds)
        var windowsRef: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)
        return error == .success
    }
}
