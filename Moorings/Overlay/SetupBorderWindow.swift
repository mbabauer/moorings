import AppKit

/// Click-through border drawn around a tracked window during setup mode.
/// Mirrors the overlay constraints in AGENTS.md.
final class SetupBorderWindow: NSWindow, SetupBorderWindowing {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        ignoresMouseEvents = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary]
        isReleasedWhenClosed = false
        configureBorderLayer()
    }

    private func configureBorderLayer() {
        guard let contentView else {
            assertionFailure("SetupBorderWindow content view is unexpectedly nil right after init")
            return
        }
        // Drawn on the content view's own backing layer, which always tracks the
        // window size; a sublayer added while the window is zero-sized would not.
        contentView.wantsLayer = true
        contentView.layer?.borderWidth = 4
    }

    func setFrame(_ frame: CGRect) {
        setFrame(frame, display: true)
        // The mask is a sublayer-style layer that does not autoresize, so a stale
        // frame would clip the border after the window grows.
        guard let mask = contentView?.layer?.mask else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        mask.frame = CGRect(origin: .zero, size: frame.size)
        CATransaction.commit()
    }

    func setBorderColor(_ color: CGColor) {
        // No implicit fade: a lock toggle should change the colour immediately.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        contentView?.layer?.borderColor = color
        CATransaction.commit()
    }

    func setVisibleMask(_ rects: [CGRect]?) {
        guard let layer = contentView?.layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let rects else {
            layer.isHidden = false
            layer.mask = nil
            return
        }
        // Hide via the layer rather than orderOut so the window stays ordered in and does not flicker.
        layer.isHidden = rects.isEmpty
        let path = CGMutablePath()
        for rect in rects {
            path.addRect(rect)
        }
        let mask = CAShapeLayer()
        mask.frame = layer.bounds
        mask.path = path
        mask.fillRule = .nonZero
        layer.mask = mask
    }

    func show() {
        // The app is an LSUIElement and usually inactive, so orderFront would not show it.
        orderFrontRegardless()
    }
}
