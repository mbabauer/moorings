import CoreGraphics
import XCTest
@testable import Moorings

@MainActor
final class SetupOverlayControllerTests: XCTestCase {
    private let screenHeight: CGFloat = 1000
    private let axFrame = WindowFrame(origin: CGPoint(x: 100, y: 100), size: CGSize(width: 400, height: 300))
    // Cocoa: y = 1000 - 100 - 300 = 600
    private let expectedCocoa = CGRect(x: 100, y: 600, width: 400, height: 300)

    private var border: FakeSetupBorderWindow!
    private var badge: FakeLockBadgeWindow!

    override func setUp() async throws {
        try await super.setUp()
        border = FakeSetupBorderWindow()
        badge = FakeLockBadgeWindow()
    }

    private func makeController(locked: Bool = false) -> SetupOverlayController {
        SetupOverlayController(
            windowFrame: axFrame,
            isLocked: locked,
            palette: SetupOverlayTestColors.palette,
            primaryScreenHeight: { [screenHeight] in screenHeight },
            border: border,
            badge: badge
        )
    }

    func test_init_laysOutBorderAndBadgeFromConvertedFrame() {
        _ = makeController()
        let expected = SetupOverlayLayout.frames(forWindowFrame: expectedCocoa)
        XCTAssertEqual(border.frames, [expectedCocoa])
        XCTAssertEqual(badge.frames, [expected.badge])
        XCTAssertEqual(badge.frames.first, CGRect(x: 462, y: 862, width: 32, height: 32))
    }

    func test_init_windowOnDisplayAbovePrimary_convertsNegativeAXYToCocoaAbovePrimary() {
        let above = WindowFrame(origin: CGPoint(x: 50, y: -800), size: CGSize(width: 400, height: 300))
        _ = SetupOverlayController(
            windowFrame: above,
            isLocked: false,
            palette: SetupOverlayTestColors.palette,
            primaryScreenHeight: { [screenHeight] in screenHeight },
            border: border,
            badge: badge
        )
        // Cocoa y = 1000 - (-800) - 300 = 1500, i.e. above the primary display.
        XCTAssertEqual(border.frames, [CGRect(x: 50, y: 1500, width: 400, height: 300)])
    }

    func test_init_unlocked_usesUnlockedColorAndBadgeState() {
        _ = makeController(locked: false)
        XCTAssertEqual(border.colors, [SetupOverlayTestColors.amber])
        XCTAssertEqual(badge.lockedStates, [false])
    }

    func test_init_locked_usesLockedColorAndBadgeState() {
        _ = makeController(locked: true)
        XCTAssertEqual(border.colors, [SetupOverlayTestColors.green])
        XCTAssertEqual(badge.lockedStates, [true])
    }

    func test_badgeClick_togglesLockAndNotifiesWithNewValue() {
        let controller = makeController()
        var received: [Bool] = []
        controller.onLockToggled = { received.append($0) }
        badge.onClick?()
        XCTAssertTrue(controller.isLocked)
        XCTAssertEqual(received, [true])
        XCTAssertEqual(border.colors.last, SetupOverlayTestColors.green)
        XCTAssertEqual(badge.lockedStates.last, true)
    }

    func test_toggleLock_twice_returnsToOriginalState() {
        let controller = makeController()
        var received: [Bool] = []
        controller.onLockToggled = { received.append($0) }
        controller.toggleLock()
        controller.toggleLock()
        XCTAssertFalse(controller.isLocked)
        XCTAssertEqual(received, [true, false])
        XCTAssertEqual(border.colors.last, SetupOverlayTestColors.amber)
        XCTAssertEqual(badge.lockedStates.last, false)
    }

    func test_update_movesBothWindows() {
        let controller = makeController()
        let newAX = WindowFrame(origin: .zero, size: CGSize(width: 200, height: 100))
        controller.update(windowFrame: newAX)
        let cocoa = CGRect(x: 0, y: 900, width: 200, height: 100)
        XCTAssertEqual(border.frames.last, cocoa)
        XCTAssertEqual(badge.frames.last, SetupOverlayLayout.frames(forWindowFrame: cocoa).badge)
        XCTAssertEqual(border.frames.count, 2)
    }

    func test_show_showsBothWindows() {
        let controller = makeController()
        controller.show()
        XCTAssertEqual(border.showCount, 1)
        XCTAssertEqual(badge.showCount, 1)
    }

    func test_close_closesBothWindows() {
        let controller = makeController()
        controller.close()
        XCTAssertEqual(border.closeCount, 1)
        XCTAssertEqual(badge.closeCount, 1)
    }

    func test_afterClose_updateToggleAndShowAreNoOps() {
        let controller = makeController()
        var callbackCount = 0
        controller.onLockToggled = { _ in callbackCount += 1 }
        controller.close()
        let borderFrames = border.frames.count
        let badgeFrames = badge.frames.count
        let borderColors = border.colors.count
        let badgeStates = badge.lockedStates.count

        controller.update(windowFrame: WindowFrame(origin: .zero, size: CGSize(width: 50, height: 50)))
        controller.toggleLock()
        controller.show()

        XCTAssertFalse(controller.isLocked)
        XCTAssertEqual(callbackCount, 0)
        XCTAssertEqual(border.frames.count, borderFrames)
        XCTAssertEqual(badge.frames.count, badgeFrames)
        XCTAssertEqual(border.colors.count, borderColors)
        XCTAssertEqual(badge.lockedStates.count, badgeStates)
        XCTAssertEqual(border.showCount, 0)
        XCTAssertEqual(badge.showCount, 0)
    }

    func test_badgeOnClick_doesNotRetainController() {
        weak var weakController: SetupOverlayController?
        autoreleasepool {
            let controller = makeController()
            weakController = controller
            XCTAssertNotNil(badge.onClick, "badge click must be wired, or this test proves nothing")
        }
        XCTAssertNil(weakController)
    }
}
