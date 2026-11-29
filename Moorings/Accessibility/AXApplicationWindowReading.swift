import ApplicationServices

/// Abstracts reading an app's AX windows by pid so `AppWindowRegistry` can
/// be unit tested without touching real AX APIs.
protocol AXApplicationWindowReading {
    /// The app's current `kAXWindowsAttribute` windows, or `[]` if
    /// Accessibility is not currently functional or the read fails — never
    /// throws, since a missing/temporarily-unreadable window list is an
    /// expected, recoverable state (app quit mid-read, permission revoked,
    /// etc.), not an exceptional one.
    func windows(forProcessIdentifier pid: pid_t) -> [AXUIElement]
}
