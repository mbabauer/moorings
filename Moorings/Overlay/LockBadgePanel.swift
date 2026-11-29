import AppKit

/// Content view that handles the click itself instead of NSButton target/action.
private final class LockBadgeView: NSView {
    var onClick: (() -> Void)?
    var isLocked = false {
        didSet { updateSymbol() }
    }

    func setBackground(_ color: CGColor) {
        layer?.backgroundColor = color
    }

    private let imageView = NSImageView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.65).cgColor
        // White ring keeps the badge legible on both dark and light window content.
        layer?.borderWidth = 1.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.9).cgColor
        imageView.contentTintColor = .white
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.autoresizingMask = [.width, .height]
        addSubview(imageView)
        updateSymbol()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// The panel is never key and Moorings is usually inactive, so without this
    /// the first click would only be swallowed to activate the window.
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with _: NSEvent) {
        onClick?()
    }

    override func layout() {
        super.layout()
        layer?.cornerRadius = min(bounds.width, bounds.height) / 2
        let padding = bounds.width * 0.25
        imageView.frame = bounds.insetBy(dx: padding, dy: padding)
    }

    private func updateSymbol() {
        let name = isLocked ? "lock.fill" : "lock.open.fill"
        let label = isLocked ? "Window locked; click to unlock" : "Window unlocked; click to lock"
        imageView.image = NSImage(systemSymbolName: name, accessibilityDescription: label)
        setAccessibilityLabel(label)
    }
}

/// Small clickable lock badge shown next to a tracked window in setup mode.
final class LockBadgePanel: NSPanel, LockBadgeWindowing {
    private let badgeView = LockBadgeView(frame: .zero)

    var onClick: (() -> Void)? {
        get { badgeView.onClick }
        set { badgeView.onClick = newValue }
    }

    init() {
        // Non-activating: a click must not activate Moorings or pull focus from the target app.
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        // Moorings is an LSUIElement app and is normally inactive; the default would hide the badge.
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // One above the border window so the badge stays clickable on top of it.
        level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary]
        isReleasedWhenClosed = false
        contentView = badgeView
    }

    override var canBecomeKey: Bool {
        false
    }

    override var canBecomeMain: Bool {
        false
    }

    func setFrame(_ frame: CGRect) {
        setFrame(frame, display: true)
    }

    func setLocked(_ locked: Bool, color: CGColor) {
        badgeView.setBackground(color.copy(alpha: 0.95) ?? color)
        badgeView.isLocked = locked
        badgeView.needsDisplay = true
    }

    func setVisible(_ visible: Bool) {
        guard visible != isVisible else { return }
        if visible {
            orderFrontRegardless()
        } else {
            orderOut(nil)
        }
    }

    func show() {
        orderFrontRegardless()
    }
}
