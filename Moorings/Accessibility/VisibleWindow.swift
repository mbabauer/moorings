import ApplicationServices

/// A visible standard window of a regular app, for setup-mode overlays.
struct VisibleWindow: Equatable {
    let bundleIdentifier: String
    let processIdentifier: pid_t
    let title: String?
    /// AX global coordinates: origin at the top-left of the main display, y grows downward.
    let frame: WindowFrame
    let element: AXUIElement
}
