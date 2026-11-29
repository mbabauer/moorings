import ApplicationServices

/// Abstracts reading a window's title so callers never need
/// `kCGWindowName`/`CGWindowListCopyWindowInfo`'s name field, which is
/// gated behind Screen Recording permission. `kAXTitleAttribute` requires
/// only Accessibility permission — see AGENTS.md "Permissions".
protocol AXWindowTitleReading {
    func title(for window: AXUIElement) -> String?
}
