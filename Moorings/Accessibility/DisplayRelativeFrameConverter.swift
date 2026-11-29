import CoreGraphics

/// Converts between absolute `WindowFrame` (global AX/CG coordinate space)
/// and `DisplayRelativeFrame` (offset from the owning display's origin) —
/// see `DisplayRelativeFrame`'s doc comment for why this survives display
/// rearrangement. Pure orchestration over `DisplayBoundsDescriptor` values,
/// so it is fully unit-testable with fabricated display lists — no direct
/// CoreGraphics calls happen here.
enum DisplayRelativeFrameConverter {
    /// `nil` only when `displays` is empty (nothing to be relative to) —
    /// every other case, including a window fully off every display,
    /// resolves to *some* owning display via `owningDisplay(for:in:)`.
    static func relativeFrame(for frame: WindowFrame, displays: [DisplayBoundsDescriptor]) -> DisplayRelativeFrame? {
        guard let owningDisplay = owningDisplay(for: frame, in: displays) else { return nil }
        let offset = CGPoint(
            x: frame.origin.x - owningDisplay.bounds.origin.x,
            y: frame.origin.y - owningDisplay.bounds.origin.y
        )
        return DisplayRelativeFrame(
            displayUUID: owningDisplay.uuidString,
            offsetFromDisplayOrigin: offset,
            size: frame.size
        )
    }

    /// Resolves a previously-saved `DisplayRelativeFrame` back to absolute
    /// screen coordinates using the display's *current* bounds — this is
    /// where the "survives rearrangement" guarantee is realized: the same
    /// relative offset is reapplied to wherever that display now sits.
    /// Returns `nil` if the display is not currently connected (its UUID is
    /// not in `displays`); callers should treat that as "profile has no
    /// target for this display right now", not attempt a partial apply.
    static func absoluteFrame(for relativeFrame: DisplayRelativeFrame,
                              displays: [DisplayBoundsDescriptor]) -> WindowFrame? {
        guard let display = displays.first(where: { $0.uuidString == relativeFrame.displayUUID }) else {
            return nil
        }
        let origin = CGPoint(
            x: display.bounds.origin.x + relativeFrame.offsetFromDisplayOrigin.x,
            y: display.bounds.origin.y + relativeFrame.offsetFromDisplayOrigin.y
        )
        return WindowFrame(origin: origin, size: relativeFrame.size)
    }

    /// Picks the display with the largest overlapping area with `frame`
    /// (matches how macOS itself assigns a straddling window to "the
    /// screen it's mostly on"). If `frame` doesn't overlap any display at
    /// all (e.g. dragged fully off-screen before being saved), falls back
    /// to the nearest display by center distance rather than returning
    /// `nil` — a best-effort owning display is still more useful than none.
    private static func owningDisplay(for frame: WindowFrame,
                                      in displays: [DisplayBoundsDescriptor]) -> DisplayBoundsDescriptor? {
        guard !displays.isEmpty else { return nil }
        let windowRect = CGRect(origin: frame.origin, size: frame.size)

        if let bestOverlap = displays.max(by: { intersectionArea(windowRect, $0.bounds) < intersectionArea(
               windowRect,
               $1.bounds
           ) }),
           intersectionArea(windowRect, bestOverlap.bounds) > 0 {
            return bestOverlap
        }

        return displays.min { lhs, rhs in
            distance(from: frame.origin, to: center(of: lhs.bounds))
                < distance(from: frame.origin, to: center(of: rhs.bounds))
        }
    }

    private static func intersectionArea(_ first: CGRect, _ second: CGRect) -> CGFloat {
        let intersection = first.intersection(second)
        return intersection.isNull ? 0 : intersection.width * intersection.height
    }

    private static func center(of rect: CGRect) -> CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }

    private static func distance(from start: CGPoint, to end: CGPoint) -> CGFloat {
        let dx = start.x - end.x
        let dy = start.y - end.y
        return (dx * dx + dy * dy).squareRoot()
    }
}
