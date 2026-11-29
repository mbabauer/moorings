import ApplicationServices

/// Real `AXWindowTitleReading` implementation backed by
/// `kAXTitleAttribute`. Gated on the injected
/// `AccessibilityPermissionMonitoring`: when its status does not permit
/// Accessibility calls (including `.trustedButNotFunctional`) no AX call is
/// made and `nil` is returned.
struct AXWindowTitleReader: AXWindowTitleReading {
    private let permissionMonitor: AccessibilityPermissionMonitoring

    init(permissionMonitor: AccessibilityPermissionMonitoring) {
        self.permissionMonitor = permissionMonitor
    }

    func title(for window: AXUIElement) -> String? {
        guard permissionMonitor.status.permitsAccessibilityCalls else { return nil }
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &ref) == .success else {
            return nil
        }
        return ref as? String
    }
}
