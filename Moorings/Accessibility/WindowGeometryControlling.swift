import CoreGraphics

/// Abstracts AXUIElement-based window geometry access behind a small,
/// mockable boundary so callers (including `WindowGeometrySequencer` and the
/// Overlay frame-sync logic) can be unit tested without touching the real
/// Accessibility API. A conforming type is always scoped to one specific
/// window; it never exposes `AXUIElement` itself.
protocol WindowGeometryControlling {
    /// The window's current frame, or `nil` if it cannot be read (untrusted
    /// process, stale element, or an AX failure).
    func readFrame() -> WindowFrame?

    /// Sets only the window's size. Returns whether the AX call reported
    /// success. Callers are responsible for sequencing (see
    /// `WindowGeometrySequencer`) — this method does not read back or verify.
    @discardableResult
    func writeSize(_ size: CGSize) -> Bool

    /// Sets only the window's position. Returns whether the AX call reported
    /// success. Callers are responsible for sequencing.
    @discardableResult
    func writePosition(_ origin: CGPoint) -> Bool
}
