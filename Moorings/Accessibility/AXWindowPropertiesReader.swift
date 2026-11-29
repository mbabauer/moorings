import ApplicationServices

/// Reads `WindowProperties` through `AXAttributeAccessing`, gated on the
/// permission monitor.
struct AXWindowPropertiesReader: WindowPropertiesReading {
    private let permissionMonitor: AccessibilityPermissionMonitoring
    private let attributes: AXAttributeAccessing

    init(
        permissionMonitor: AccessibilityPermissionMonitoring,
        attributes: AXAttributeAccessing = SystemAXAttributeAccessor()
    ) {
        self.permissionMonitor = permissionMonitor
        self.attributes = attributes
    }

    /// Frame is in the AX global coordinate space (top-left origin).
    func properties(of window: AXUIElement) -> WindowProperties? {
        guard permissionMonitor.status.permitsAccessibilityCalls else { return nil }
        let position = readPoint(of: window)
        let extent = readSize(of: window)
        guard let origin = position, let size = extent else { return nil }
        return WindowProperties(
            subrole: readString(of: window, attribute: kAXSubroleAttribute),
            isMinimized: readMinimized(of: window),
            title: readString(of: window, attribute: kAXTitleAttribute),
            frame: WindowFrame(origin: origin, size: size)
        )
    }

    private func copy(_ window: AXUIElement, _ attribute: String) -> CFTypeRef? {
        let (error, ref) = attributes.copyValue(of: window, attribute: attribute as CFString)
        return error == .success ? ref : nil
    }

    private func readString(of window: AXUIElement, attribute: String) -> String? {
        copy(window, attribute) as? String
    }

    /// A missing or errored value means "not minimised": apps without the
    /// attribute are not minimisable.
    private func readMinimized(of window: AXUIElement) -> Bool {
        guard let ref = copy(window, kAXMinimizedAttribute),
              CFGetTypeID(ref) == CFBooleanGetTypeID() else { return false }
        // Invariant: the CFGetTypeID check above guarantees this cast succeeds.
        // swiftlint:disable:next force_cast
        return CFBooleanGetValue((ref as! CFBoolean))
    }

    /// Concrete types rather than a generic out-parameter: AXValueGetValue
    /// writes raw bytes, which is only sound into a known POD type.
    private func readPoint(of window: AXUIElement) -> CGPoint? {
        guard let axValue = axValue(of: window, attribute: kAXPositionAttribute) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(axValue, .cgPoint, &point) ? point : nil
    }

    private func readSize(of window: AXUIElement) -> CGSize? {
        guard let axValue = axValue(of: window, attribute: kAXSizeAttribute) else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(axValue, .cgSize, &size) ? size : nil
    }

    private func axValue(of window: AXUIElement, attribute: String) -> AXValue? {
        guard let ref = copy(window, attribute), CFGetTypeID(ref) == AXValueGetTypeID() else { return nil }
        // Invariant: the CFGetTypeID check above guarantees this cast succeeds.
        // swiftlint:disable:next force_cast
        return (ref as! AXValue)
    }
}
