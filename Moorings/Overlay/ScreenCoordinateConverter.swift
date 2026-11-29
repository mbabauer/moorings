import CoreGraphics

/// AX/CoreGraphics frames (`WindowFrame`) use a top-left-origin coordinate
/// space with y increasing downward. AppKit's `NSWindow`/`NSScreen` frames
/// use a bottom-left origin, flipped relative to the primary screen's
/// height. Overlay windows are positioned via `NSWindow.setFrame`, so every
/// AX-sourced frame must be converted through here first. Pure function —
/// no AppKit/AX calls — so it is trivially unit-testable.
enum ScreenCoordinateConverter {
    static func cocoaRect(fromAXFrame axFrame: WindowFrame, primaryScreenHeight: CGFloat) -> CGRect {
        let flippedY = primaryScreenHeight - axFrame.origin.y - axFrame.size.height
        return CGRect(x: axFrame.origin.x, y: flippedY, width: axFrame.size.width, height: axFrame.size.height)
    }
}
