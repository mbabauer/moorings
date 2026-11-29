import CoreGraphics

/// Geometry for setup-mode overlays. Inputs and outputs are Cocoa coordinates
/// (bottom-left origin, y up).
enum SetupOverlayLayout {
    static func frames(
        forWindowFrame frame: CGRect,
        badgeSize: CGFloat = 32,
        inset: CGFloat = 6
    ) -> (border: CGRect, badge: CGRect) {
        // Clamp so a tiny window never pushes the badge off its left/bottom edge.
        let x = max(frame.minX, frame.maxX - inset - badgeSize)
        let y = max(frame.minY, frame.maxY - inset - badgeSize)
        return (frame, CGRect(x: x, y: y, width: badgeSize, height: badgeSize))
    }
}
