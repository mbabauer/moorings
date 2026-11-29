import CoreGraphics

/// One tracked window's setup-mode overlay: a border plus a lock badge.
/// `windowFrame` values are AX global coordinates (top-left origin) and are
/// converted to Cocoa coordinates internally. `onLockToggled` receives the
/// new state. There is no deinit cleanup: the owner must call `close()`.
@MainActor
final class SetupOverlayController {
    private(set) var isLocked: Bool
    var onLockToggled: ((Bool) -> Void)?

    private let palette: SetupOverlayPalette
    private let primaryScreenHeight: () -> CGFloat
    private let border: SetupBorderWindowing
    private let badge: LockBadgeWindowing
    private var isClosed = false
    private var isActive = true
    private var borderFrame = CGRect.zero
    private var badgeFrame = CGRect.zero
    /// The mask and badge depend only on the region and our frames, and the manager
    /// re-applies the region on every poll, so repeating identical work is skipped.
    private var lastAppliedRegion: VisibleRegion?

    init(
        windowFrame: WindowFrame,
        isLocked: Bool,
        palette: SetupOverlayPalette,
        primaryScreenHeight: @escaping () -> CGFloat,
        border: SetupBorderWindowing,
        badge: LockBadgeWindowing
    ) {
        self.isLocked = isLocked
        self.palette = palette
        self.primaryScreenHeight = primaryScreenHeight
        self.border = border
        self.badge = badge
        badge.onClick = { [weak self] in self?.toggleLock() }
        layout(windowFrame)
        applyLockState()
    }

    func show() {
        guard !isClosed else { return }
        border.show()
        badge.show()
    }

    func update(windowFrame: WindowFrame) {
        guard !isClosed else { return }
        layout(windowFrame)
    }

    func toggleLock() {
        guard !isClosed else { return }
        isLocked.toggle()
        applyLockState()
        onLockToggled?(isLocked)
    }

    func applyVisibleRegion(_ region: VisibleRegion) {
        guard !isClosed, region != lastAppliedRegion else { return }
        lastAppliedRegion = region
        switch region {
        case .unknown:
            border.setVisibleMask(nil)
            badge.setVisible(true)
        case let .visible(axRects):
            let cocoaRects = axRects.map(cocoaRect(fromAXRect:))
            let origin = borderFrame.origin
            border.setVisibleMask(cocoaRects.map { $0.offsetBy(dx: -origin.x, dy: -origin.y) })
            badge.setVisible(Self.isFullyVisible(badgeFrame, within: cocoaRects))
        }
    }

    /// Exact check: subtract every visible rect from the badge; nothing left means fully covered.
    private static func isFullyVisible(_ rect: CGRect, within rects: [CGRect]) -> Bool {
        rects.reduce([rect]) { RectRegion.subtracting($1, from: $0) }.isEmpty
    }

    private func cocoaRect(fromAXRect rect: CGRect) -> CGRect {
        ScreenCoordinateConverter.cocoaRect(
            fromAXFrame: WindowFrame(origin: rect.origin, size: rect.size),
            primaryScreenHeight: primaryScreenHeight()
        )
    }

    /// Inactive windows get a darker overlay so the active window stands out.
    func setActive(_ active: Bool) {
        guard !isClosed, active != isActive else { return }
        isActive = active
        applyLockState()
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        border.close()
        badge.close()
    }

    private func layout(_ windowFrame: WindowFrame) {
        let cocoa = ScreenCoordinateConverter.cocoaRect(
            fromAXFrame: windowFrame,
            primaryScreenHeight: primaryScreenHeight()
        )
        let frames = SetupOverlayLayout.frames(forWindowFrame: cocoa)
        if frames.border != borderFrame || frames.badge != badgeFrame {
            lastAppliedRegion = nil
        }
        borderFrame = frames.border
        badgeFrame = frames.badge
        border.setFrame(frames.border)
        badge.setFrame(frames.badge)
    }

    private func applyLockState() {
        let base = isLocked ? palette.locked : palette.unlocked
        let color = isActive ? base : ColorDimming.dimmed(base)
        border.setBorderColor(color)
        badge.setLocked(isLocked, color: color)
    }
}
