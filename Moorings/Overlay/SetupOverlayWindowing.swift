import AppKit

@MainActor
protocol SetupBorderWindowing: AnyObject {
    func setFrame(_ frame: CGRect)
    func setBorderColor(_ color: CGColor)
    /// Rects in the window's local Cocoa coordinates. nil = draw in full; [] = hide.
    func setVisibleMask(_ rects: [CGRect]?)
    func show()
    func close()
}

@MainActor
protocol LockBadgeWindowing: AnyObject {
    var onClick: (() -> Void)? { get set }

    func setFrame(_ frame: CGRect)
    func setLocked(_ locked: Bool, color: CGColor)
    func setVisible(_ visible: Bool)
    func show()
    func close()
}
