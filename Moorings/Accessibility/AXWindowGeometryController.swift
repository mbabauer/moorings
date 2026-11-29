import ApplicationServices
import CoreGraphics
import os

/// Real `WindowGeometryControlling` implementation backed by a single
/// `AXUIElement` window. Every call is gated behind a trust check per
/// AGENTS.md — untrusted processes get a no-op (nil/false), never a crash
/// or an attempted AX call. Writes additionally check
/// `AXUIElementIsAttributeSettable` first and log + no-op if the attribute
/// isn't settable, rather than attempting the write and silently ignoring
/// a failure.
struct AXWindowGeometryController: WindowGeometryControlling {
    private let element: AXUIElement
    private let isTrusted: () -> Bool
    private let attributes: AXAttributeAccessing
    private let logger = Logger(subsystem: LoggingSubsystem.bundleIdentifier, category: "AXWindowGeometryController")

    /// Default gate is a direct `AXIsProcessTrusted()` call, for call sites
    /// with no `AccessibilityPermissionMonitoring` instance handy (e.g.
    /// simple unit tests). Production call sites should prefer
    /// `init(element:permissionMonitor:)` below, which reuses the shared
    /// permission service instead of duplicating the trust check.
    init(
        element: AXUIElement,
        isTrusted: @escaping () -> Bool = AXIsProcessTrusted,
        attributes: AXAttributeAccessing = SystemAXAttributeAccessor()
    ) {
        self.element = element
        self.isTrusted = isTrusted
        self.attributes = attributes
    }

    init(
        element: AXUIElement,
        permissionMonitor: AccessibilityPermissionMonitoring,
        attributes: AXAttributeAccessing = SystemAXAttributeAccessor()
    ) {
        self.element = element
        self.attributes = attributes
        isTrusted = { permissionMonitor.status.permitsAccessibilityCalls }
    }

    func readFrame() -> WindowFrame? {
        guard isTrusted(),
              let position = readPoint(attribute: kAXPositionAttribute as CFString),
              let size = readSize(attribute: kAXSizeAttribute as CFString) else {
            return nil
        }
        return WindowFrame(origin: position, size: size)
    }

    @discardableResult
    func writeSize(_ size: CGSize) -> Bool {
        guard isTrusted() else { return false }
        guard isSettable(attribute: kAXSizeAttribute as CFString) else {
            logger.error("kAXSizeAttribute is not settable on this window; skipping size write.")
            return false
        }
        var mutableSize = size
        guard let value = AXValueCreate(.cgSize, &mutableSize) else { return false }
        return attributes.setValue(value, of: element, attribute: kAXSizeAttribute as CFString) == .success
    }

    @discardableResult
    func writePosition(_ origin: CGPoint) -> Bool {
        guard isTrusted() else { return false }
        guard isSettable(attribute: kAXPositionAttribute as CFString) else {
            logger.error("kAXPositionAttribute is not settable on this window; skipping position write.")
            return false
        }
        var mutablePosition = origin
        guard let value = AXValueCreate(.cgPoint, &mutablePosition) else { return false }
        return attributes.setValue(value, of: element, attribute: kAXPositionAttribute as CFString) == .success
    }

    /// `AXUIElementIsAttributeSettable` can itself fail (stale/gone
    /// element, non-AX-compliant app) — treat that the same as "not
    /// settable" rather than optimistically attempting the write anyway.
    private func isSettable(attribute: CFString) -> Bool {
        let (error, settable) = attributes.isSettable(element, attribute: attribute)
        return error == .success && settable
    }

    private func readPoint(attribute: CFString) -> CGPoint? {
        guard let axValue = copyAXValue(attribute: attribute) else { return nil }
        var point = CGPoint.zero
        guard AXValueGetValue(axValue, .cgPoint, &point) else { return nil }
        return point
    }

    private func readSize(attribute: CFString) -> CGSize? {
        guard let axValue = copyAXValue(attribute: attribute) else { return nil }
        var size = CGSize.zero
        guard AXValueGetValue(axValue, .cgSize, &size) else { return nil }
        return size
    }

    private func copyAXValue(attribute: CFString) -> AXValue? {
        let (error, ref) = attributes.copyValue(of: element, attribute: attribute)
        guard error == .success,
              let ref, CFGetTypeID(ref) == AXValueGetTypeID() else {
            return nil
        }
        // Invariant: the CFGetTypeID check above guarantees this cast succeeds.
        // swiftlint:disable:next force_cast
        return (ref as! AXValue)
    }
}
