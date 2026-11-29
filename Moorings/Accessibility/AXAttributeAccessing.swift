import ApplicationServices

/// Thin seam over the raw `AXUIElement` attribute functions so geometry
/// logic can be tested without a real accessibility element. Calls are
/// synchronous and may block on the target app, so use them off the hot path.
protocol AXAttributeAccessing {
    /// Wraps `AXUIElementCopyAttributeValue`. The value is only meaningful
    /// when the error is `.success`.
    func copyValue(of element: AXUIElement, attribute: CFString) -> (AXError, CFTypeRef?)

    /// Wraps `AXUIElementIsAttributeSettable`. The flag is only meaningful
    /// when the error is `.success`.
    func isSettable(_ element: AXUIElement, attribute: CFString) -> (AXError, Bool)

    /// Wraps `AXUIElementSetAttributeValue`.
    func setValue(_ value: CFTypeRef, of element: AXUIElement, attribute: CFString) -> AXError
}

struct SystemAXAttributeAccessor: AXAttributeAccessing {
    func copyValue(of element: AXUIElement, attribute: CFString) -> (AXError, CFTypeRef?) {
        var ref: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute, &ref)
        return (error, ref)
    }

    func isSettable(_ element: AXUIElement, attribute: CFString) -> (AXError, Bool) {
        var settable: DarwinBoolean = false
        let error = AXUIElementIsAttributeSettable(element, attribute, &settable)
        return (error, settable.boolValue)
    }

    func setValue(_ value: CFTypeRef, of element: AXUIElement, attribute: CFString) -> AXError {
        AXUIElementSetAttributeValue(element, attribute, value)
    }
}
