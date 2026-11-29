import CoreGraphics

/// Captures the outcome of each step of `WindowGeometrySequencer.apply`, so
/// callers can log or assert on the full before/after trail.
struct GeometryWriteReport {
    let beforeFrame: WindowFrame?
    let afterSizeFrame: WindowFrame?
    let afterPositionFrame: WindowFrame?
    let finalFrame: WindowFrame?
    /// Diagnostic only: the size read back after the position write differed
    /// from the target. The size is re-asserted regardless of this value.
    let sizeDriftedAfterPositionWrite: Bool
    /// `true` only if the size, position, and re-asserted size writes all
    /// reported success.
    let allWritesSucceeded: Bool
}

/// Implements AGENTS.md's documented window-geometry write sequence: set
/// size, set position, then always re-assert size. The re-assert is
/// unconditional because AX reads straight after a write can be stale, so a
/// "did the size drift?" check cannot be trusted to skip it (and some apps
/// clamp size to the current screen when the position changes). This is pure
/// orchestration over `WindowGeometryControlling` so it is fully
/// unit-testable with a mock — no direct AX/CG calls happen here.
enum WindowGeometrySequencer {
    static func apply(_ target: WindowFrame, using controller: WindowGeometryControlling) -> GeometryWriteReport {
        let before = controller.readFrame()

        let sizeOK = controller.writeSize(target.size)
        let afterSize = controller.readFrame()

        let positionOK = controller.writePosition(target.origin)
        let afterPosition = controller.readFrame()

        let reassertOK = controller.writeSize(target.size)
        let final = controller.readFrame()

        return GeometryWriteReport(
            beforeFrame: before,
            afterSizeFrame: afterSize,
            afterPositionFrame: afterPosition,
            finalFrame: final,
            sizeDriftedAfterPositionWrite: afterPosition?.size != target.size,
            allWritesSucceeded: sizeOK && positionOK && reassertOK
        )
    }
}
