import Foundation

/// A window frame's position expressed relative to the origin of the
/// display it belongs to, rather than in global AX/CG screen space. Storing
/// positions this way lets a saved layout survive a display being
/// rearranged in System Settings (e.g. a monitor moving from "to the
/// right" to "above" the main display) — only the offset within the owning
/// display is persisted, so `DisplayRelativeFrameConverter.absoluteFrame`
/// re-derives the correct absolute position from wherever that display
/// currently sits.
///
/// `Codable` so the profile store can persist this directly; `CGPoint`/
/// `CGSize` gain `Codable` conformance from `Foundation`, hence the import
/// above (this file otherwise only needs `CoreGraphics`).
struct DisplayRelativeFrame: Equatable, Codable {
    /// The owning display's stable identity (`CGDisplayCreateUUIDFromDisplayID`),
    /// never a `CGDirectDisplayID` — per AGENTS.md, the latter is transient
    /// and must never be persisted.
    let displayUUID: String

    /// Offset from the display's `CGDisplayBounds` origin, in the same
    /// top-left-origin, y-increasing-downward coordinate space
    /// `AXUIElement` and `WindowFrame` use.
    let offsetFromDisplayOrigin: CGPoint

    let size: CGSize
}
