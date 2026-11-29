import CoreGraphics
import XCTest
@testable import Moorings

@MainActor
final class SetupOverlayControllerActiveTests: XCTestCase {
    private let amber = SetupOverlayTestColors.amber
    private let green = SetupOverlayTestColors.green
    private var border: FakeSetupBorderWindow!
    private var badge: FakeLockBadgeWindow!

    override func setUp() async throws {
        try await super.setUp()
        border = FakeSetupBorderWindow()
        badge = FakeLockBadgeWindow()
    }

    private func makeController(locked: Bool = false) -> SetupOverlayController {
        SetupOverlayController(
            windowFrame: WindowFrame(origin: CGPoint(x: 100, y: 100), size: CGSize(width: 400, height: 300)),
            isLocked: locked,
            palette: SetupOverlayTestColors.palette,
            primaryScreenHeight: { 1000 },
            border: border,
            badge: badge
        )
    }

    func test_init_isActive_usesFullStateColor() {
        _ = makeController()
        XCTAssertEqual(border.colors, [amber])
        XCTAssertEqual(badge.lockedColors, [amber])
    }

    func test_setActiveFalse_dimsBorderAndBadge() {
        let controller = makeController()
        controller.setActive(false)
        XCTAssertEqual(border.colors.last, ColorDimming.dimmed(amber))
        XCTAssertEqual(badge.lockedColors.last, ColorDimming.dimmed(amber))
        XCTAssertEqual(badge.lockedStates.last, false)
    }

    func test_setActiveFalse_changesColorFromFullState() {
        let controller = makeController()
        controller.setActive(false)
        XCTAssertNotEqual(border.colors.last, amber)
        XCTAssertNotEqual(badge.lockedColors.last, amber)
    }

    func test_toggleLock_whileInactive_usesDimmedColorOfNewState() {
        let controller = makeController(locked: false)
        controller.setActive(false)
        controller.toggleLock()
        XCTAssertEqual(border.colors.last, ColorDimming.dimmed(green))
        XCTAssertEqual(badge.lockedColors.last, ColorDimming.dimmed(green))
        XCTAssertEqual(badge.lockedStates.last, true)
    }

    func test_setActiveTrue_afterInactive_restoresFullColor() {
        let controller = makeController()
        controller.setActive(false)
        controller.setActive(true)
        XCTAssertEqual(border.colors.last, amber)
        XCTAssertEqual(badge.lockedColors.last, amber)
    }

    func test_setActive_unchangedValue_makesNoWindowCalls() {
        let controller = makeController()
        controller.setActive(true)
        XCTAssertEqual(border.colors.count, 1)
        XCTAssertEqual(badge.lockedColors.count, 1)
        controller.setActive(false)
        let borderCalls = border.colors.count
        let badgeCalls = badge.lockedColors.count
        controller.setActive(false)
        XCTAssertEqual(border.colors.count, borderCalls)
        XCTAssertEqual(badge.lockedColors.count, badgeCalls)
    }

    func test_setActive_afterClose_isNoOp() {
        let controller = makeController()
        controller.close()
        controller.setActive(false)
        XCTAssertEqual(border.colors.count, 1)
        XCTAssertEqual(badge.lockedColors.count, 1)
    }
}
