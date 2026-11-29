import AppKit
import ApplicationServices

/// Failure reasons when resolving a target app's first AX window. Kept as an
/// explicit enum (never a swallowed `nil`) so callers can log *why*
/// lookup failed.
enum AXWindowLookupError: Error {
    case notTrusted
    case appNotRunning
    case noWindowFound
    case axFailure(AXError)
}

/// Resolves a running app's first `AXUIElement` window by bundle
/// identifier. This is deliberately not behind a protocol: it is thin,
/// one-shot glue over `AXUIElementCopyAttributeValue` with no branching
/// logic worth unit testing in isolation — the testable logic
/// (`WindowGeometrySequencer`) lives one layer up from here.
enum AXWindowLocator {
    /// Gated on `permissionMonitor.status` rather than raw
    /// `AXIsProcessTrusted()` so `.trustedButNotFunctional` is honored.
    static func firstWindow(
        forBundleIdentifier bundleID: String,
        permissionMonitor: AccessibilityPermissionMonitoring
    ) -> Result<AXUIElement, AXWindowLookupError> {
        guard permissionMonitor.status.permitsAccessibilityCalls else { return .failure(.notTrusted) }
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else {
            return .failure(.appNotRunning)
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var windowsRef: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)
        guard error == .success else {
            return .failure(.axFailure(error))
        }
        guard let windows = windowsRef as? [AXUIElement], let first = windows.first else {
            return .failure(.noWindowFound)
        }
        return .success(first)
    }
}
