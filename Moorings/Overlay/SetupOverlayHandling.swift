/// The slice of a setup overlay the tracking manager drives.
@MainActor
protocol SetupOverlayHandling: AnyObject {
    var isLocked: Bool { get }

    var onLockToggled: ((Bool) -> Void)? { get set }

    func show()
    /// `windowFrame` is in AX global coordinates.
    func update(windowFrame: WindowFrame)
    /// Region is in AX global coordinates.
    func applyVisibleRegion(_ region: VisibleRegion)
    /// Inactive overlays are drawn darker; new overlays start active.
    func setActive(_ active: Bool)
    func close()
}

extension SetupOverlayController: SetupOverlayHandling {}
