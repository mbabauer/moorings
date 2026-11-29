import ApplicationServices
import os

/// Real `AXApplicationWindowReading` implementation. Gated behind the shared
/// `AccessibilityPermissionMonitoring` service rather than calling
/// `AXIsProcessTrusted()` directly — per AGENTS.md, every AX call path must
/// be gated behind a permission check, and reusing the service keeps that
/// check in one place.
struct AXApplicationWindowReader: AXApplicationWindowReading {
    private let permissionMonitor: AccessibilityPermissionMonitoring
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "AXApplicationWindowReader")

    init(permissionMonitor: AccessibilityPermissionMonitoring) {
        self.permissionMonitor = permissionMonitor
    }

    func windows(forProcessIdentifier pid: pid_t) -> [AXUIElement] {
        guard permissionMonitor.status.permitsAccessibilityCalls else { return [] }

        let appElement = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)
        guard error == .success, let windows = windowsRef as? [AXUIElement] else {
            if error != .success {
                logger.error("Failed to read kAXWindowsAttribute for pid \(pid): \(error.rawValue)")
            }
            return []
        }
        return windows
    }
}
