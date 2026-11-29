import CoreGraphics

/// A window's on-screen geometry expressed in AX/CoreGraphics global screen
/// space (top-left origin, y increasing downward) — the coordinate space
/// `AXUIElement` position/size attributes use. This is distinct from
/// AppKit's bottom-left-origin `NSWindow`/`NSScreen` space; see
/// `ScreenCoordinateConverter` in the Overlay module for the conversion.
struct WindowFrame: Equatable {
    var origin: CGPoint
    var size: CGSize
}

extension WindowFrame: CustomStringConvertible {
    var description: String {
        "(x: \(origin.x), y: \(origin.y), w: \(size.width), h: \(size.height))"
    }
}
