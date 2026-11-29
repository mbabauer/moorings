import CoreGraphics
@testable import Moorings

@MainActor
final class FakeSetupBorderWindow: SetupBorderWindowing {
    var frames: [CGRect] = []
    var colors: [CGColor] = []
    var masks: [[CGRect]?] = []
    var showCount = 0
    var closeCount = 0

    func setFrame(_ frame: CGRect) {
        frames.append(frame)
    }

    func setBorderColor(_ color: CGColor) {
        colors.append(color)
    }

    func setVisibleMask(_ rects: [CGRect]?) {
        masks.append(rects)
    }

    func show() {
        showCount += 1
    }

    func close() {
        closeCount += 1
    }
}

@MainActor
final class FakeLockBadgeWindow: LockBadgeWindowing {
    var onClick: (() -> Void)?
    var frames: [CGRect] = []
    var lockedStates: [Bool] = []
    var lockedColors: [CGColor] = []
    var visibleStates: [Bool] = []
    var showCount = 0
    var closeCount = 0

    func setFrame(_ frame: CGRect) {
        frames.append(frame)
    }

    func setLocked(_ locked: Bool, color: CGColor) {
        lockedStates.append(locked)
        lockedColors.append(color)
    }

    func setVisible(_ visible: Bool) {
        visibleStates.append(visible)
    }

    func show() {
        showCount += 1
    }

    func close() {
        closeCount += 1
    }
}

enum SetupOverlayTestColors {
    static let amber = CGColor(red: 1, green: 0.65, blue: 0, alpha: 1)
    static let green = CGColor(red: 0.2, green: 0.78, blue: 0.35, alpha: 1)
    static let palette = SetupOverlayPalette(unlocked: amber, locked: green)
}
